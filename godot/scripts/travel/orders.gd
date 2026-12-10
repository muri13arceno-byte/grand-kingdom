class_name Orders
extends RefCounted
## Ordens geradas (M8): o quadro do Sargento Gamell, no Pátio, tem três ordens
## que mudam a cada dois dias, sorteadas pela semente do mundo. Tipos:
## - despacho: levar uma carta selada a alguém de outro lugar;
## - mantimentos: comprar comida e levar a quem precisa (você paga, eles pagam mais);
## - caça: limpar um trecho de estrada dos homens do Dente-Podre e voltar para contar.
## Cada ordem tem prazo em dias. Cumprir dá cobres, mérito e reputação com a
## Companhia; perder o prazo tira. No máximo duas ao mesmo tempo.
## Ficam em GameState.orders e aparecem no diário como missões "gerada".

const MAX_ACTIVE: int = 2
const PERIOD_DAYS: int = 2

## Quem recebe as ordens em cada lugar.
const CONTACTS: Dictionary[StringName, String] = {
	&"aldermarch": "Sargento Gamell",
	&"vau_cinzento": "Alcaide Brannoc",
	&"marco_velho": "Cabo Ulf, do posto de muda",
	&"acampamento": "Escrivão Lenz",
}

const HUNT_LEGS: Array[Array] = [
	[&"aldermarch", &"vau_cinzento"], [&"vau_cinzento", &"marco_velho"], [&"marco_velho", &"acampamento"],
]
const FOOD: Array[StringName] = [&"pao", &"carne_seca", &"peixe_seco"]


static func period(day: int = -1) -> int:
	return (maxi(day if day > 0 else GameState.day, 1) - 1) / PERIOD_DAYS


## As três ordens do quadro agora (as já aceitas continuam na lista, marcadas).
static func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: int = period()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, p, "ordens"])
	var kinds: Array[String] = ["despacho", "mantimentos", "caca"]
	for i: int in kinds.size():
		var j: int = rng.randi_range(i, kinds.size() - 1)
		var tmp: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	for i: int in kinds.size():
		out.append(make(kinds[i], "o%d_%d" % [p, i], rng))
	return out


static func make(kind: String, id: String, rng: RandomNumberGenerator) -> Dictionary:
	# Prazo contado do começo do período: a mesma oferta não muda de um dia para o outro.
	var day: int = period() * PERIOD_DAYS + 1
	var o: Dictionary = {"id": id, "kind": kind, "state": "ativa", "stage": "", "item": "", "qty": 0, "to": "",
		"a": "", "b": ""}
	match kind:
		"despacho":
			var to: StringName = [&"vau_cinzento", &"marco_velho", &"acampamento"][rng.randi() % 3]
			var km: float = WorldMap.route_km(WorldMap.path(WorldMap.START, to))
			o["to"] = String(to)
			o["item"] = "despacho"
			o["qty"] = 1
			o["reward"] = 4 + roundi(km * 0.25)
			o["deadline"] = day + 1 + ceili(WorldMap.hours(km, false) * 2.0 / 24.0)
			o["title"] = "Despacho para %s" % WorldMap.place_name(to)
			o["desc"] = "Levar um despacho selado a %s, em %s. Não abrir, não perder, não molhar." % [CONTACTS[to], WorldMap.place_name(to)]
		"mantimentos":
			var to2: StringName = [&"marco_velho", &"acampamento"][rng.randi() % 2]
			var food: StringName = FOOD[rng.randi() % FOOD.size()]
			var qty: int = rng.randi_range(3, 6)
			var market: StringName = WorldMap.place(to2)["market"]
			o["to"] = String(to2)
			o["item"] = String(food)
			o["qty"] = qty
			o["reward"] = 4 + roundi(Market.rumor_price(market, food) * qty * 1.5)
			o["deadline"] = day + (4 if to2 == &"acampamento" else 3)
			var name: String = ItemCatalog.get_item(food).display_name.to_lower()
			o["title"] = "Mantimentos para %s" % WorldMap.place_name(to2)
			o["desc"] = "Comprar %d de %s e entregar a %s, em %s. O dinheiro é seu; o pagamento vem na entrega." % [qty, name, CONTACTS[to2], WorldMap.place_name(to2)]
		_:
			var leg: Array = HUNT_LEGS[rng.randi() % HUNT_LEGS.size()]
			o["a"] = String(leg[0])
			o["b"] = String(leg[1])
			o["to"] = "aldermarch"
			o["reward"] = rng.randi_range(15, 25)
			o["deadline"] = day + 4
			o["title"] = "Bandidos entre %s e %s" % [WorldMap.place_name(leg[0]), WorldMap.place_name(leg[1])]
			o["desc"] = "Os homens do Dente-Podre atacam quem passa entre %s e %s. Ande por esse trecho até achá-los, acabe com eles e volte para contar ao sargento." % [WorldMap.place_name(leg[0]), WorldMap.place_name(leg[1])]
	return o


static func find(id: String) -> Dictionary:
	for o: Dictionary in GameState.orders:
		if String(o.get("id", "")) == id:
			return o
	return {}


static func active() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in GameState.orders:
		if o.get("state") == "ativa":
			out.append(o)
	return out


## Por que não dá para aceitar ("" = dá).
static func accept_block(offer: Dictionary) -> String:
	if not GameState.has_flag(&"alistado"):
		return "Ordem é para quem está no livro do frei."
	if not find(String(offer["id"])).is_empty():
		return "Já aceita."
	if active().size() >= MAX_ACTIVE:
		return "Você já tem %d ordens. Cumpra uma antes." % MAX_ACTIVE
	if offer["kind"] == "despacho" and not GameState.inventory.can_carry(&"despacho"):
		return "Não cabe nem uma carta na mochila."
	return ""


static func accept(offer: Dictionary) -> String:
	var why: String = accept_block(offer)
	if not why.is_empty():
		return why
	var o: Dictionary = offer.duplicate(true)
	o["state"] = "ativa"
	GameState.orders.append(o)
	if o["kind"] == "despacho":
		var uid: int = GameState.inventory.add(&"despacho", 1)
		if uid >= 0:
			GameState.inventory.get_entry(uid)["order"] = String(o["id"])
	var q: Dictionary = GameState._new_quest(String(o["id"]), String(o["title"]), String(o["desc"]), "gerada")
	GameState.quests.append(q)
	GameState._log_quest(q, "%s Prazo: dia %d." % [o["desc"], int(o["deadline"])])
	EventBus.quest_changed.emit(String(o["id"]), "ativa")
	return ""


## Ordens que dá para entregar aqui e agora.
static func deliverable_at(place: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in active():
		if StringName(String(o["to"])) != place:
			continue
		match String(o["kind"]):
			"despacho":
				if letter_uid(String(o["id"])) >= 0:
					out.append(o)
			"mantimentos":
				if GameState.inventory.count(StringName(String(o["item"]))) >= int(o["qty"]):
					out.append(o)
			"caca":
				if o.get("stage") == "vencido":
					out.append(o)
	return out


## Falta o quê para entregar (para o aviso do contato).
static func missing_text(o: Dictionary) -> String:
	match String(o["kind"]):
		"despacho":
			return "Cadê o despacho?"
		"mantimentos":
			var have: int = GameState.inventory.count(StringName(String(o["item"])))
			return "Faltam %d de %s." % [int(o["qty"]) - have, ItemCatalog.get_item(StringName(String(o["item"]))).display_name.to_lower()]
		_:
			return "Os bandidos ainda estão na estrada."


## Entrega (ou relata). Retorna o texto para a tela ("" = não deu).
static func deliver(id: String) -> String:
	var o: Dictionary = find(id)
	if o.is_empty() or o["state"] != "ativa":
		return ""
	match String(o["kind"]):
		"despacho":
			var letter: int = letter_uid(id)
			if letter < 0:
				return ""
			GameState.inventory.remove(letter, 1)
		"mantimentos":
			var item: StringName = StringName(String(o["item"]))
			if GameState.inventory.count(item) < int(o["qty"]):
				return ""
			var left: int = int(o["qty"])
			while left > 0:
				var uid: int = GameState.inventory.find_uid(item)
				var e: Dictionary = GameState.inventory.get_entry(uid)
				var n: int = mini(left, int(e["n"]))
				GameState.inventory.remove(uid, n)
				left -= n
		_:
			if o.get("stage") != "vencido":
				return ""
	o["state"] = "feita"
	var reward: int = int(o["reward"])
	GameState.add_coins(reward)
	GameState.add_merit(1)
	Factions.change(&"companhia", 3 if o["kind"] == "caca" else 2)
	if o["kind"] == "caca":
		Factions.change(&"povo", 2)
	elif o["kind"] == "mantimentos" and String(o["to"]) == "acampamento":
		Factions.change(&"valdoria", 2)
	GameState.finish_quest(id, true, "Ordem cumprida. Pagamento: %s." % CharacterOptions.money_text(reward))
	return "Ordem cumprida: %s. +%s." % [o["title"], CharacterOptions.money_text(reward)]


## Ordem de caça que pega esse trecho (qualquer sentido), ainda sem os bandidos vencidos.
static func hunt_on_leg(a: StringName, b: StringName) -> Dictionary:
	for o: Dictionary in active():
		if o["kind"] != "caca" or o.get("stage") == "vencido":
			continue
		var oa: StringName = StringName(String(o["a"]))
		var ob: StringName = StringName(String(o["b"]))
		if (oa == a and ob == b) or (oa == b and ob == a):
			return o
	return {}


## Venceu os bandidos de um trecho: as ordens de caça dele ficam para relatar.
static func on_bandits_beaten(a: StringName, b: StringName) -> bool:
	var any: bool = false
	var o: Dictionary = hunt_on_leg(a, b)
	while not o.is_empty():
		o["stage"] = "vencido"
		var q: Dictionary = GameState.find_quest(String(o["id"]))
		if not q.is_empty():
			GameState._log_quest(q, "Os bandidos ficaram na estrada. Falta contar ao sargento.")
		EventBus.quest_changed.emit(String(o["id"]), "ativa")
		any = true
		o = hunt_on_leg(a, b)
	return any


## Novo dia: ordem com prazo vencido falha (custa mérito e reputação).
## Retorna quantas falharam.
static func on_new_day() -> int:
	var failed: int = 0
	for o: Dictionary in active():
		if GameState.day > int(o.get("deadline", 0)):
			o["state"] = "falhou"
			GameState.add_merit(-1)
			Factions.change(&"companhia", -2)
			# Some só a carta desta ordem (se ainda estiver na mochila).
			if o["kind"] == "despacho" and letter_uid(String(o["id"])) >= 0:
				GameState.inventory.remove(letter_uid(String(o["id"])), 1)
			GameState.finish_quest(String(o["id"]), false, "O prazo passou. O sargento anotou o seu nome, e não foi para elogiar.")
			EventBus.world_notice.emit("Ordem perdida: %s." % o["title"])
			failed += 1
	return failed


## A carta (uid no inventário) de uma ordem de despacho, ou -1.
static func letter_uid(order_id: String) -> int:
	for e: Dictionary in GameState.inventory.entries:
		if e.get("id") == "despacho" and e.get("order") == order_id:
			return int(e["uid"])
	return -1


## Lê as ordens do save (só o que tem tipo e id).
static func read_save(data: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not data is Array:
		return out
	for v: Variant in data:
		if not v is Dictionary or not (v as Dictionary).get("id") is String:
			continue
		var d: Dictionary = v
		if not ["despacho", "mantimentos", "caca"].has(str(d.get("kind", ""))):
			continue
		var o: Dictionary = {}
		for k: String in ["id", "kind", "title", "desc", "to", "item", "a", "b", "stage"]:
			o[k] = str(d.get(k, ""))
		o["state"] = str(d.get("state", "ativa")) if ["ativa", "feita", "falhou"].has(str(d.get("state", ""))) else "ativa"
		for k: String in ["qty", "reward", "deadline"]:
			var n: Variant = d.get(k, 0)
			o[k] = maxi(int(n), 0) if n is int or n is float else 0
		if o["kind"] == "mantimentos" and ItemCatalog.get_item(StringName(String(o["item"]))) == null:
			continue
		out.append(o)
	return out
