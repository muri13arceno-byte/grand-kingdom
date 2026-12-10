class_name DialogueCond
extends RefCounted
## Condições das conversas, escritas como texto curto:
##   quest:alistamento=ativa · quest:taxa_de_cama@wim · flag:kit_levas · !flag:x
##   flag:x=valor · mem:wim:prometeu · rel:wim>=2 · merit>=6 · rank>=1 · coins>=2
##   skill:fala>=30 · temp:esquentado · faith:devoto · class:nobre · kingdom:valdoria
##   reason:sonho · sex:feminino · secret:letrado · craft:leitura
##   rep:povo>=10 · noite · season:inverno · weather:chuva · aberto:gunilde ·
##   cabe:pao (cabe na mochila) · estoque:gunilde:pao (a vendedora tem) (M6)
## "!" na frente nega. Estado de missão: "", ativa, feita, falhou ("nenhuma" = "").

const TEMP_PLURAL: Dictionary[String, String] = {
	"esquentado": "esquentados", "calmo": "calmos", "simpatico": "simpáticos", "teimoso": "teimosos",
}
const SHEET_FIELDS: Dictionary[String, StringName] = {
	"temp": &"temperament", "faith": &"faith", "class": &"social_class", "kingdom": &"kingdom",
	"reason": &"reason", "sex": &"sex", "secret": &"secret", "craft": &"craft",
}


static func all(conds: Variant) -> bool:
	for c: Variant in conds:
		if not test(String(c)):
			return false
	return true


static func test(cond: String) -> bool:
	cond = cond.strip_edges()
	if cond.begins_with("!"):
		return not test(cond.substr(1))
	var head: String = cond.get_slice(":", 0)
	var rest: String = cond.substr(head.length() + 1) if cond.contains(":") else ""
	var sheet: CharacterSheet = GameState.sheet
	match head:
		"quest":
			if rest.contains("@"):
				var q: Dictionary = GameState.find_quest(rest.get_slice("@", 0))
				return not q.is_empty() and q["state"] == "ativa" and String(q["stage"]) == rest.get_slice("@", 1)
			var want: String = rest.get_slice("=", 1)
			return GameState.quest_state(rest.get_slice("=", 0)) == ("" if want == "nenhuma" else want)
		"flag":
			if rest.contains("="):
				return str(GameState.get_flag(StringName(rest.get_slice("=", 0)), "")) == rest.get_slice("=", 1)
			return truthy(GameState.get_flag(StringName(rest), false))
		"mem":
			return GameState.remembers(StringName(rest.get_slice(":", 0)), rest.get_slice(":", 1))
		"rel":
			var parts: Array = _compare_parts(rest)
			return _compare(GameState.relation(StringName(parts[0])), parts[1], parts[2])
		"skill":
			var parts: Array = _compare_parts(rest)
			return _compare(int(GameState.skills.get(StringName(parts[0]), 0)), parts[1], parts[2])
		"rep":
			var parts: Array = _compare_parts(rest)
			return _compare(Factions.get_rep(StringName(parts[0])), parts[1], parts[2])
		"season":
			return String(GameState.season()) == rest
		"weather":
			return String(GameState.weather()) == rest
		"aberto":
			return Market.is_open(StringName(rest), GameState.minute)
		"cabe":
			return GameState.inventory.can_carry(StringName(rest))
		"estoque":
			return Market.stock(StringName(rest.get_slice(":", 0)), StringName(rest.get_slice(":", 1))) > 0
		"noite":
			return Calendar.is_night(GameState.minute, GameState.day)
	if SHEET_FIELDS.has(head):
		return sheet != null and String(sheet.get(SHEET_FIELDS[head])) == rest
	var p: Array = _compare_parts(cond)
	match String(p[0]):
		"merit": return _compare(GameState.merit, p[1], p[2])
		"rank": return _compare(GameState.rank, p[1], p[2])
		"coins": return _compare(GameState.coins, p[1], p[2])
	push_warning("Condição desconhecida: %s" % cond)
	return false


static func truthy(v: Variant) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String or v is StringName:
		return not String(v).is_empty()
	return v != null


## Texto do cadeado para uma condição que falhou ("" = sem texto automático).
static func lock_reason(cond: String) -> String:
	var neg: bool = cond.begins_with("!")
	var c: String = cond.trim_prefix("!")
	var head: String = c.get_slice(":", 0)
	var rest: String = c.substr(head.length() + 1) if c.contains(":") else ""
	match head:
		"skill":
			var p: Array = _compare_parts(rest)
			return "Exige %s %d" % [CharacterOptions.SKILL_LABELS.get(StringName(p[0]), String(p[0]).capitalize()), int(p[2])]
		"faith":
			if neg and rest == "descrente":
				return "Só quem crê na Chama"
			return "Só devotos da Chama" if rest == "devoto" and not neg else ("Só descrentes" if rest == "descrente" else "")
		"temp":
			return "" if neg else "Só %s" % TEMP_PLURAL.get(rest, rest)
		"class":
			if neg:
				return ""
			return "Só quem tem sangue nobre" if rest == "nobre" else "Só quem é %s" % _class_label(rest)
		"craft":
			return "Só quem sabe ler" if rest == "leitura" and not neg else ""
		"reason":
			return "Só quem sonha com a cavalaria" if rest == "sonho" and not neg else ""
		"rep":
			var p: Array = _compare_parts(rest)
			if neg or not (String(p[1]) in [">=", ">"]):
				return ""
			return "Exige a confiança de %s" % Factions.short_of(StringName(p[0]))
		"aberto":
			return "" if neg else "A banca está fechada"
		"cabe":
			return "" if neg else "Não cabe na mochila"
		"estoque":
			return "" if neg else "Acabou"
		"flag":
			return "Ela já te deu um hoje" if neg and rest == "pao_fiado" else ""
		"noite":
			return "Só de noite" if not neg else "Só de dia"
	if c.begins_with("coins") and not neg:
		return "Exige %s" % CharacterOptions.money_text(int(_compare_parts(c)[2]))
	return ""


static func _class_label(id: String) -> String:
	for o: Dictionary in CharacterOptions.CLASSES:
		if String(o["id"]) == id:
			return String(o["label"]).to_lower()
	return id


## "nome>=3" → ["nome", ">=", 3]
static func _compare_parts(text: String) -> Array:
	for op: String in [">=", "<=", "!=", ">", "<", "="]:
		var at: int = text.find(op)
		if at > 0:
			return [text.substr(0, at), op, int(text.substr(at + op.length()))]
	return [text, ">=", 1]


static func _compare(value: int, op: String, target: int) -> bool:
	match op:
		">=": return value >= target
		"<=": return value <= target
		">": return value > target
		"<": return value < target
		"!=": return value != target
	return value == target
