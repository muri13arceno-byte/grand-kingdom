class_name DialogueRunner
extends RefCounted
## Conduz uma conversa: escolhe o nó de entrada, monta as 4 falas (com variação
## pela ficha, cadeados e ícones), aplica os efeitos da escolhida e anda para o
## próximo nó. Sem interface: a caixa de diálogo (DialogueBox) só desenha.

## Ordem dos traços da ficha na hora de escolher a variação do texto.
const TRAIT_FIELDS: Array[StringName] = [&"temperament", &"faith", &"social_class", &"kingdom", &"reason", &"secret", &"sex"]

var data: DialogueData
var node: DialogueNode
## Avisos gerados pelos efeitos (missão nova, promoção...).
var notices: PackedStringArray = []
## Briga pedida por uma fala (id do encontro; "" = nenhuma).
var fight: String = ""
## Tela pedida por uma fala para depois da conversa ("loja:gunilde"; "" = nenhuma).
var action: String = ""
## Resposta final do NPC (mostrada como legenda quando a conversa acaba).
var reply: String = ""
## Resultado do último teste de habilidade (true/false; null = sem teste).
var last_check: Variant = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Começa pela primeira entrada que passa. false = nada a dizer agora.
func start(d: DialogueData) -> bool:
	data = d
	notices.clear()
	fight = ""
	action = ""
	reply = ""
	last_check = null
	for e: Dictionary in d.entries:
		if DialogueCond.all(e.get("if", [])):
			node = d.node(String(e["node"]))
			return node != null
	node = null
	return false


func is_open() -> bool:
	return node != null


func speaker() -> String:
	return node.speaker if not node.speaker.is_empty() else data.speaker


func text() -> String:
	return resolve(node.text, node.alt)


## As 4 falas como a tela mostra: {"text", "locked", "why", "icons"}.
func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: DialogueChoice in node.choices:
		var why: String = lock_reason(c)
		out.append({"text": resolve(c.text, c.alt), "locked": not why.is_empty(), "why": why,
			"icons": DialogueEffects.icons(c)})
	return out


## "" = pode escolher; senão o motivo do cadeado.
static func lock_reason(c: DialogueChoice) -> String:
	for cond: String in c.requires:
		if not DialogueCond.test(cond):
			if not c.why.is_empty():
				return c.why
			var auto: String = DialogueCond.lock_reason(cond)
			return auto if not auto.is_empty() else "Não dá agora"
	return ""


## Escolhe a fala i (0 a 3). Retorna false se estiver trancada.
func choose(i: int) -> bool:
	if node == null or i < 0 or i >= node.choices.size():
		return false
	var c: DialogueChoice = node.choices[i]
	if not lock_reason(c).is_empty():
		return false
	var effects: Array[Dictionary] = c.effects
	var failed: bool = false
	last_check = null
	if not c.check.is_empty():
		var skill: StringName = StringName(c.check.get("skill", "fala"))
		var ok: bool = rng.randf() < check_chance(int(GameState.skills.get(skill, 0)), int(c.check.get("dc", 20)))
		last_check = ok
		# Habilidade sobe pelo uso, mesmo falhando (falhar ensina mais).
		GameState.train_skill(skill, 1.5 if ok else 2.5)
		if not ok:
			effects = c.fail_effects
			failed = true
	for e: Dictionary in effects:
		if e["tipo"] == "briga":
			fight = String(e["alvo"])
			continue
		if e["tipo"] == "abrir":
			action = String(e["alvo"])
			continue
		var note: String = DialogueEffects.apply(e)
		if not note.is_empty():
			notices.append(note)
	# O próximo nó é decidido depois dos efeitos (ex.: o mérito que a fala deu
	# já conta para a promoção).
	var next_id: String = String(c.check.get("fail", "")) if failed else _next_of(c.next)
	reply = resolve(c.reply, {}) if next_id.is_empty() and not failed else ""
	node = data.node(next_id) if not next_id.is_empty() else null
	return true


## Chance de passar no teste: 50% quando a habilidade iguala a dificuldade.
static func check_chance(skill: int, dc: int) -> float:
	return clampf(0.5 + (skill - dc) / 40.0, 0.1, 0.95)


func _next_of(nx: Variant) -> String:
	if nx is Array:
		for opt: Variant in nx:
			if DialogueCond.all((opt as Dictionary).get("if", [])):
				return String(opt["node"])
		return ""
	return String(nx)


## Texto com variação pela ficha e marcas trocadas:
## {nome}, {sobrenome}, {o|a} (masculino|feminino), {patente}.
static func resolve(base: String, alt: Dictionary) -> String:
	var sheet: CharacterSheet = GameState.sheet
	var out: String = base
	if sheet != null and not alt.is_empty():
		for field: StringName in TRAIT_FIELDS:
			var key: String = String(sheet.get(field))
			if alt.has(key):
				out = String(alt[key])
				break
	return fill(out, sheet)


static func fill(text: String, sheet: CharacterSheet) -> String:
	var female: bool = sheet != null and sheet.is_female()
	var out: String = text
	if sheet != null:
		out = out.replace("{nome}", sheet.first_name).replace("{sobrenome}", sheet.family_name)
	out = out.replace("{patente}", Ranks.label(GameState.rank))
	# {masc|fem}
	var rx: RegEx = RegEx.create_from_string("\\{([^{}|]*)\\|([^{}|]*)\\}")
	var m: RegExMatch = rx.search(out)
	while m != null:
		out = out.substr(0, m.get_start()) + m.get_string(2 if female else 1) + out.substr(m.get_end())
		m = rx.search(out)
	return out
