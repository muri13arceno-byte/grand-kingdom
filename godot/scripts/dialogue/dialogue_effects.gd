class_name DialogueEffects
extends RefCounted
## Efeitos das falas: aplica no GameState e gera os ícones de impacto (GDD,
## "Diálogo"). Os ícones saem dos efeitos de verdade, então nunca mentem:
## mostram o que muda e para que lado (1 a 3 setas), sem número.
##
## Tipos ({"tipo", "alvo", "valor"}):
##   rep (facção, ±n) · mem (npc, chave) · rel (npc, ±n) · briga (encontro) ·
##   moedas (±cobres) · missao (id, "comeca"/"etapa:x"/"feita"/"falhou") ·
##   fe (±n) · crime (testemunha, ±n reputação) · depois (flag) ·
##   marca (id) · merito (±n) · patente (+1) · flag (nome, valor; sem ícone) ·
##   abrir (tela que abre depois da conversa: "loja:<vendedor>"; sem ícone) ·
##   item (id do item, quantidade; sem ícone: a moeda da mesma fala já mostra a troca)

const TYPES: Array[String] = ["rep", "mem", "rel", "briga", "moedas", "missao", "fe", "crime",
	"depois", "marca", "merito", "patente", "flag", "abrir", "item"]

const NPC_NAMES: Dictionary[String, String] = {
	"frei_odo": "Frei Odo", "gamell": "Sargento Gamell", "tibald": "Cabo Tibald",
	"wim": "Wim", "ansel": "Ansel", "edric": "Sir Edric", "dagan": "Mestre Dagan",
	"pell": "os irmãos Pell", "curandeira": "a curandeira", "gunilde": "Gunilde", "orrin": "o Guarda Orrin",
	"bertram": "Bertram", "yesun": "Mestre Yesun", "hanne": "Hanne", "corvin": "Corvin",
	"haskel": "o Intendente Haskel",
}


static func npc_name(id: String) -> String:
	return NPC_NAMES.get(id, id.capitalize())


## Tamanho em setas (1 a 3) pelo valor, sem mostrar o número.
static func arrows(value: int, kind: String = "") -> int:
	var a: int = absi(value)
	if kind == "moedas":
		return 1 if a < 5 else (2 if a < 20 else 3)
	return 1 if a <= 2 else (2 if a <= 5 else 3)


## Ícones de uma fala: [{"kind", "dir" (-1, 0, 1), "size" (0 a 3), "tip", "color"}].
static func icons(choice: DialogueChoice) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in choice.effects:
		var icon: Dictionary = icon_for(e)
		if not icon.is_empty():
			out.append(icon)
	if not choice.check.is_empty():
		var skill: StringName = StringName(choice.check.get("skill", "fala"))
		var label: String = CharacterOptions.SKILL_LABELS.get(skill, String(skill).capitalize())
		out.append({"kind": "livro", "dir": 0, "size": 0, "label": label,
			"tip": "Usa %s e pode falhar" % label})
	# Um ícone por tipo e alvo: dois efeitos iguais viram um só.
	var seen: Dictionary = {}
	var unique: Array[Dictionary] = []
	for i: Dictionary in out:
		var key: String = "%s|%s" % [i["kind"], i.get("tip", "")]
		if not seen.has(key):
			seen[key] = true
			unique.append(i)
	return unique


static func icon_for(e: Dictionary) -> Dictionary:
	var t: String = e["tipo"]
	var target: String = e["alvo"]
	var v: Variant = e["valor"]
	var n: int = int(v) if v is int or v is float else 0
	var dir: int = signi(n)
	match t:
		"rep":
			return {"kind": "brasao", "dir": dir, "size": arrows(n), "color": Factions.color_of(StringName(target)),
				"tip": "Reputação com %s %s" % [Factions.short_of(StringName(target)), "sobe" if n > 0 else "desce"]}
		"mem":
			return {"kind": "olho", "dir": 0, "size": 0, "tip": "%s vai lembrar disso" % npc_name(target)}
		"rel":
			return {"kind": "rosto", "dir": dir, "size": arrows(n),
				"tip": "%s vai gostar %s de você" % [npc_name(target), "mais" if n > 0 else "menos"]}
		"briga":
			return {"kind": "espadas", "dir": 0, "size": 0, "tip": "Pode virar briga"}
		"moedas":
			return {"kind": "moeda", "dir": dir, "size": arrows(n, "moedas"),
				"tip": "Ganha dinheiro" if n > 0 else "Perde dinheiro"}
		"missao":
			var what: String = str(v)
			var title: String = QuestBook.title(target)
			var tip: String = "Muda a missão \"%s\"" % title
			if what == "comeca":
				tip = "Começa a missão \"%s\"" % title
			elif what == "feita" or what == "falhou":
				tip = "Encerra a missão \"%s\"" % title
			return {"kind": "pergaminho", "dir": 0, "size": 0, "tip": tip}
		"fe":
			return {"kind": "chama", "dir": dir, "size": arrows(n), "tip": "Pesa na fé"}
		"crime":
			return {"kind": "testemunha", "dir": 0, "size": 0,
				"tip": "É crime, e %s está vendo" % npc_name(target)}
		"depois":
			return {"kind": "ampulheta", "dir": 0, "size": 0, "tip": "Consequência que só aparece mais tarde"}
		"marca":
			return {"kind": "coroa", "dir": 0, "size": 0, "tip": "Marca permanente: pesa nos finais"}
		"merito":
			return {"kind": "divisa", "dir": dir, "size": arrows(n),
				"tip": "Os superiores vão notar" if n > 0 else "Pesa contra você aos olhos dos superiores"}
		"patente":
			return {"kind": "divisa", "dir": 1, "size": 3, "tip": "Sobe de patente"}
	return {}


## Aplica um efeito. "briga" não acontece aqui: quem conduz a conversa recebe
## o id do encontro e começa a luta depois que a conversa fecha.
## Retorna um aviso para a tela ("" = nada a dizer).
static func apply(e: Dictionary) -> String:
	var t: String = e["tipo"]
	var target: String = e["alvo"]
	var v: Variant = e["valor"]
	var n: int = int(v) if v is int or v is float else 0
	match t:
		"rep":
			Factions.change(StringName(target), n)
		"mem":
			GameState.remember(StringName(target), str(v))
		"rel":
			GameState.change_relation(StringName(target), n)
		"moedas":
			if not GameState.add_coins(n):
				GameState.add_coins(-GameState.coins)
		"missao":
			var what: String = str(v)
			if what == "comeca":
				if GameState.start_quest(target):
					return "Nova missão: %s" % QuestBook.title(target)
			elif what == "feita":
				if GameState.finish_quest(target, true):
					return "Missão concluída: %s" % QuestBook.title(target)
			elif what == "falhou":
				if GameState.finish_quest(target, false):
					return "Missão fracassada: %s" % QuestBook.title(target)
			elif what.begins_with("etapa:"):
				if GameState.set_quest_stage(target, what.trim_prefix("etapa:")):
					return "Diário atualizado: %s" % QuestBook.title(target)
		"fe":
			GameState.set_flag(&"fe", int(GameState.get_flag(&"fe", 0)) + n)
			Factions.change(&"clero", n)
		"crime":
			GameState.remember(StringName(target), "crime")
			Factions.change(&"valdoria", -maxi(n, 1))
			GameState.add_honor(-5)
		"depois":
			GameState.set_flag(StringName("depois_%s" % target), true if n == 0 else v)
		"marca":
			GameState.set_flag(StringName("marca_%s" % target), true)
		"merito":
			GameState.add_merit(n)
		"patente":
			if GameState.promote():
				return "Promovido a %s." % Ranks.label(GameState.rank)
		"flag":
			# "hoje" grava o dia de agora (ex.: quando a taxa de cama foi paga).
			GameState.set_flag(StringName(target), GameState.day if str(v) == "hoje" else v)
		"item":
			# "pao@gunilde": sai do estoque da vendedora.
			var item: ItemData = ItemCatalog.get_item(StringName(target.get_slice("@", 0)))
			if item != null and GameState.inventory.add(item.id, maxi(n, 1)) >= 0:
				if target.contains("@"):
					var who: StringName = StringName(target.get_slice("@", 1))
					var st: Dictionary = Market.state(who)
					if not st.is_empty():
						st["stock"][String(item.id)] = maxi(Market.stock(who, item.id) - maxi(n, 1), 0)
				return "Recebeu: %s" % item.display_name
	return ""
