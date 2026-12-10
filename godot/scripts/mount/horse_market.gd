class_name HorseMarket
extends RefCounted
## Cavalo próprio (M8). O Mestre Yesun, mercador de cavalos das estepes, tem um
## curral em Aldermarch, perto do Portão dos Bois. Cada semana ele tem quatro
## cavalos: um pangaré, um rocim, um palafrém e um corcel de guerra (que quase
## ninguém pode pagar). Raça, pelagem e nome sorteados pela semente do mundo.
## O preço cai com Comércio; quem já tem cavalo dá o seu na troca.
## O cavalo comprado fica em GameState.own_horse e vai junto nas viagens.

## velocidade (multiplica a do cavalo e a da viagem) e fôlego (quanto aguenta).
const BREEDS: Dictionary[StringName, Dictionary] = {
	&"pangare": {"label": "Pangaré", "price": 95, "speed": 0.85, "stamina": 0.8,
		"desc": "Velho, ossudo e teimoso. Anda. Às vezes."},
	&"rocim": {"label": "Rocim", "price": 200, "speed": 1.0, "stamina": 1.0,
		"desc": "Cavalo de trabalho, firme e sem frescura. O que o soldo compra, se juntar."},
	&"palafrem": {"label": "Palafrém", "price": 420, "speed": 1.08, "stamina": 1.2,
		"desc": "Passo macio e fôlego longo. Cavalo de mensageiro."},
	&"corcel": {"label": "Corcel de guerra", "price": 4200, "speed": 1.15, "stamina": 1.3,
		"desc": "Treinado para a carga, peito largo, não se assusta com aço. Preço de cavaleiro."},
}
const ORDER: Array[StringName] = [&"pangare", &"rocim", &"palafrem", &"corcel"]

## Pelagens: corpo, crina e rabo, focinho.
const COATS: Array[Dictionary] = [
	{"name": "alazão", "coat": Color("#B3632F"), "mane": Color("#8A4422"), "muzzle": Color("#7A4A33")},
	{"name": "baio", "coat": Color("#C79A5B"), "mane": Color("#2B211C"), "muzzle": Color("#5C4434")},
	{"name": "tordilho", "coat": Color("#C9C6C2"), "mane": Color("#7E7A78"), "muzzle": Color("#6D6866")},
	{"name": "preto", "coat": Color("#3A3333"), "mane": Color("#1E1A1A"), "muzzle": Color("#2A2424")},
	{"name": "castanho escuro", "coat": Color("#5E3A26"), "mane": Color("#231915"), "muzzle": Color("#3E2A20")},
	{"name": "lobuno", "coat": Color("#8E8470"), "mane": Color("#2E2A26"), "muzzle": Color("#4A443C")},
	{"name": "ruão", "coat": Color("#A8736A"), "mane": Color("#4A302A"), "muzzle": Color("#6A4A44")},
]
const NAMES: Array[String] = ["Brasa", "Fumaça", "Faísca", "Ferrugem", "Corisco", "Bolota", "Tição", "Aveia",
	"Rabicho", "Ventania", "Nabo", "Cinza", "Pimenta", "Graveto", "Lua", "Barro"]

## Quanto ele paga pelo seu cavalo na troca (fração do preço).
const TRADE_IN: float = 0.45
## Desconto máximo por Comércio (100 = −20%).
const SKILL_DISCOUNT: float = 0.002


static func week() -> int:
	return (maxi(GameState.day, 1) - 1) / 7


## Os quatro cavalos da semana: {"breed", "name", "coat" (índice), "socks", "blaze", "price", "speed", "stamina"}.
static func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, week(), "cavalos"])
	var used: Array[String] = []
	# Pelagens diferentes entre si (o curral não fica todo da mesma cor).
	var coat0: int = rng.randi() % COATS.size()
	var k: int = 0
	for breed: StringName in ORDER:
		var b: Dictionary = BREEDS[breed]
		var name: String = NAMES[rng.randi() % NAMES.size()]
		while used.has(name):
			name = NAMES[rng.randi() % NAMES.size()]
		used.append(name)
		var socks: Array[int] = []
		for leg: int in 4:
			if rng.randf() < 0.25:
				socks.append(leg)
		var base: float = float(b["price"]) * rng.randf_range(0.9, 1.15)
		out.append({"breed": String(breed), "name": name, "coat": (coat0 + k * 2) % COATS.size(), "socks": socks,
			"blaze": rng.randf() < 0.4, "base": roundi(base),
			"speed": float(b["speed"]) * rng.randf_range(0.97, 1.03), "stamina": float(b["stamina"]) * rng.randf_range(0.95, 1.05)})
		k += 1
	return out


## Preço para você (com Comércio).
static func price(offer: Dictionary) -> int:
	var p: float = float(offer.get("base", 0))
	p *= 1.0 - SKILL_DISCOUNT * int(GameState.skills.get(&"comercio", 0))
	return maxi(1, roundi(p))


static func trade_in_value() -> int:
	if GameState.own_horse.is_empty():
		return 0
	return roundi(float(GameState.own_horse.get("base", 0)) * TRADE_IN)


## Já comprado nesta semana (o curral mostra os outros).
static func is_sold(offer: Dictionary) -> bool:
	return GameState.has_flag(StringName("cavalo_vendido_%d_%s" % [week(), offer["breed"]]))


## "" = dá para comprar; senão o motivo.
static func buy_block(offer: Dictionary) -> String:
	if is_sold(offer):
		return "Já foi vendido."
	if GameState.coins + trade_in_value() < price(offer):
		return "Falta dinheiro."
	return ""


## Compra (dando o cavalo antigo na troca, se houver). "" = deu certo.
static func buy(offer: Dictionary) -> String:
	var why: String = buy_block(offer)
	if not why.is_empty():
		return why
	var cost: int = price(offer) - trade_in_value()
	if cost > 0:
		GameState.add_coins(-cost)
	elif cost < 0:
		GameState.add_coins(-cost)
	GameState.set_flag(StringName("cavalo_vendido_%d_%s" % [week(), offer["breed"]]), true)
	var h: Dictionary = offer.duplicate(true)
	GameState.own_horse = h
	GameState.train_skill(&"comercio", 2.0)
	EventBus.world_notice.emit("%s agora é seu." % h["name"])
	return ""


## Vende o seu cavalo ao Yesun sem levar outro.
static func sell() -> int:
	var v: int = trade_in_value()
	if GameState.own_horse.is_empty():
		return 0
	GameState.own_horse = {}
	GameState.add_coins(v)
	return v


static func breed_label(h: Dictionary) -> String:
	return String(BREEDS.get(StringName(String(h.get("breed", ""))), {}).get("label", "Cavalo"))


static func coat_of(h: Dictionary) -> Dictionary:
	return COATS[clampi(int(h.get("coat", 0)), 0, COATS.size() - 1)]


## "Brasa, rocim alazão".
static func describe(h: Dictionary) -> String:
	return "%s, %s %s" % [h.get("name", "?"), breed_label(h).to_lower(), coat_of(h)["name"]]


## Palavras para velocidade e fôlego (sem número).
static func speed_word(s: float) -> String:
	return "lento" if s < 0.92 else ("ligeiro" if s > 1.05 else "regular")


static func stamina_word(s: float) -> String:
	return "pouco fôlego" if s < 0.9 else ("fôlego longo" if s > 1.1 else "fôlego bom")


static func journal_line() -> String:
	if GameState.own_horse.is_empty():
		return "Cavalo: nenhum (o Castanho é da companhia)."
	return "Cavalo: %s." % describe(GameState.own_horse)


## Põe a pelagem do cavalo no modelo (antes de entrar na árvore).
static func dress(horse: Horse, h: Dictionary) -> void:
	var c: Dictionary = coat_of(h)
	horse.horse_name = String(h.get("name", "Cavalo"))
	horse.speed_mult = float(h.get("speed", 1.0))
	horse.stamina_mult = float(h.get("stamina", 1.0))
	horse.model.coat = c["coat"]
	horse.model.mane_color = c["mane"]
	horse.model.muzzle_color = c["muzzle"]
	horse.model.blaze = bool(h.get("blaze", false))
	var socks: Array[int] = []
	for v: Variant in h.get("socks", []):
		socks.append(int(v))
	horse.model.socks = socks
	# Arreio de couro simples: o azul de Valdória é só da companhia.
	horse.model.blanket_color = Color("#7A5A3A")
	horse.model.trim_color = Color("#C9A24A")


## Lê o cavalo do save.
static func read_save(v: Variant) -> Dictionary:
	if not v is Dictionary or (v as Dictionary).is_empty():
		return {}
	var d: Dictionary = v
	var breed: StringName = StringName(str(d.get("breed", "")))
	if not BREEDS.has(breed):
		return {}
	var socks: Array[int] = []
	for s: Variant in (d.get("socks", []) if d.get("socks") is Array else []):
		if (s is int or s is float) and int(s) >= 0 and int(s) < 4:
			socks.append(int(s))
	var num: Callable = func(k: String, def: float) -> float:
		var x: Variant = d.get(k, def)
		return float(x) if x is int or x is float else def
	return {"breed": String(breed), "name": str(d.get("name", "Cavalo")).left(24),
		"coat": clampi(int(num.call("coat", 0.0)), 0, COATS.size() - 1), "socks": socks,
		"blaze": d.get("blaze") == true, "base": maxi(int(num.call("base", BREEDS[breed]["price"])), 0),
		"speed": clampf(num.call("speed", 1.0), 0.5, 1.5), "stamina": clampf(num.call("stamina", 1.0), 0.5, 1.5)}
