class_name Market
extends RefCounted
## Economia (M6): escassa e realista. Preço em cobres (100 cobres = 1 prata,
## 100 pratas = 1 ouro) a partir do valor do item, mudado por:
## - região (Tornemor cercada paga caro por comida, o porto de Miranza vende pano barato);
## - estação (comida cara no inverno e na primavera, barata na colheita do outono);
## - oferta e procura (estoque baixo encarece, estoque cheio barateia);
## - reputação com a facção de quem vende e a habilidade Comércio.
## O estoque e a bolsa de cada vendedor ficam em GameState.market e se refazem
## um pouco a cada dia. Vendedor sem dinheiro não compra.

## Ajuste por região e grupo de item. Aldermarch, o Vau Cinzento, o Marco Velho
## e a Marca do Leste têm vendedor (M8); as outras só servem para os boatos.
const REGIONS: Dictionary[StringName, Dictionary] = {
	&"aldermarch": {"name": "Aldermarch", "comida": 1.0, "bebida": 1.0, "ferro": 1.2, "pano": 1.0, "remedio": 1.0},
	&"tornemor": {"name": "Tornemor (cercada)", "comida": 2.6, "bebida": 2.0, "ferro": 1.7, "pano": 1.3, "remedio": 2.2},
	&"marca_leste": {"name": "Marca do Leste", "comida": 1.8, "bebida": 1.5, "ferro": 1.4, "pano": 1.1, "remedio": 1.6},
	&"porto_miranza": {"name": "Porto de Miranza", "comida": 1.1, "bebida": 0.9, "ferro": 1.0, "pano": 0.8, "remedio": 0.9},
	&"vau_cinzento": {"name": "Vau Cinzento", "comida": 0.85, "bebida": 1.0, "ferro": 1.25, "pano": 1.0, "remedio": 1.1},
	&"marco_velho": {"name": "Pouso do Marco Velho", "comida": 1.3, "bebida": 1.2, "ferro": 1.3, "pano": 1.1, "remedio": 1.3},
	&"varn": {"name": "Floresta de Varn", "comida": 1.3, "bebida": 1.2, "ferro": 1.1, "pano": 1.4, "remedio": 1.3},
}

## Comida e bebida pela estação (colheita no outono, fome no fim do inverno).
const SEASON_FOOD: Dictionary[StringName, float] = {
	&"primavera": 1.2, &"verao": 1.0, &"outono": 0.85, &"inverno": 1.4,
}

## Vendedores. goods: id do item → estoque normal. cash: bolsa normal (cobres).
## open: horário (minuto do dia) em que a banca abre e fecha.
const MERCHANTS: Dictionary[StringName, Dictionary] = {
	&"gunilde": {
		"name": "Gunilde", "faction": &"povo", "region": &"aldermarch", "cash": 120,
		"open": Vector2(6.0 * 60.0, 21.0 * 60.0),
		"goods": {&"pao": 14, &"carne_seca": 6, &"cerveja": 10, &"ataduras": 8, &"capa_la": 2, &"escudo_redondo": 1},
	},
	# M8: a peixeira do Vau, o estalajadeiro do Marco Velho e o intendente do acampamento.
	&"hanne": {
		"name": "Hanne", "faction": &"povo", "region": &"vau_cinzento", "cash": 90,
		"open": Vector2(5.0 * 60.0, 20.0 * 60.0),
		"goods": {&"peixe_seco": 24, &"pao": 8, &"cerveja": 6, &"capa_la": 1},
	},
	&"corvin": {
		"name": "Corvin", "faction": &"povo", "region": &"marco_velho", "cash": 140,
		"open": Vector2(0.0, 24.0 * 60.0),
		"goods": {&"pao": 10, &"carne_seca": 6, &"cerveja": 16, &"ataduras": 4, &"espada_curta": 1},
	},
	&"haskel": {
		"name": "Intendente Haskel", "faction": &"valdoria", "region": &"marca_leste", "cash": 400,
		"open": Vector2(6.0 * 60.0, 20.0 * 60.0),
		"goods": {&"pao": 2, &"carne_seca": 2, &"ataduras": 6, &"escudo_redondo": 2, &"elmo_amassado": 1, &"gambeson_velho": 1},
	},
}

## Quanto do valor o vendedor paga pelo que você vende (sobe com Comércio).
const SELL_BASE: float = 0.4
const SELL_PER_SKILL: float = 0.002
## Desconto máximo na compra por Comércio (100 de Comércio = −25%).
const BUY_SKILL_DISCOUNT: float = 0.0025
## Desconto de quem pechinchou bem (memória "pechinchou" da vendedora).
const BARGAIN_DISCOUNT: float = 0.1
## Fração do que falta que volta ao estoque e à bolsa a cada dia.
const RESTOCK_RATE: float = 0.34


static func merchant(id: StringName) -> Dictionary:
	return MERCHANTS.get(id, {})


## Estado do vendedor no GameState (cria com o estoque normal na primeira vez).
static func state(id: StringName) -> Dictionary:
	var spec: Dictionary = merchant(id)
	if spec.is_empty():
		return {}
	var key: String = String(id)
	if not GameState.market.has(key) or not GameState.market[key] is Dictionary:
		var stock: Dictionary = {}
		for item: Variant in spec["goods"]:
			stock[String(item)] = int(spec["goods"][item])
		GameState.market[key] = {"stock": stock, "cash": int(spec["cash"])}
	return GameState.market[key]


static func stock(id: StringName, item: StringName) -> int:
	var st: Dictionary = state(id)
	return int((st.get("stock", {}) as Dictionary).get(String(item), 0))


static func cash(id: StringName) -> int:
	return int(state(id).get("cash", 0))


static func is_open(id: StringName, minute: float) -> bool:
	var spec: Dictionary = merchant(id)
	if spec.is_empty():
		return false
	var hours: Vector2 = spec["open"]
	return minute >= hours.x and minute < hours.y


## Ajuste da região e da estação para um grupo de item.
static func region_mult(region: StringName, category: StringName, season: StringName) -> float:
	var r: Dictionary = REGIONS.get(region, {})
	var m: float = float(r.get(String(category), 1.0)) if category != &"" else 1.0
	if category == &"comida" or category == &"bebida":
		m *= SEASON_FOOD.get(season, 1.0)
	return m


## Oferta e procura: estoque abaixo do normal encarece, acima barateia.
static func scarcity(normal: int, current: int) -> float:
	return clampf(sqrt(float(normal + 1) / float(maxi(current, 0) + 1)), 0.7, 2.5)


## Preço de compra (o que você paga por uma unidade).
static func buy_price(id: StringName, item_id: StringName) -> int:
	var spec: Dictionary = merchant(id)
	var item: ItemData = ItemCatalog.get_item(item_id)
	if spec.is_empty() or item == null:
		return 0
	var normal: int = int((spec["goods"] as Dictionary).get(item_id, 1))
	var p: float = item.value
	p *= region_mult(spec["region"], item.price_category(), Calendar.season(GameState.day))
	p *= scarcity(normal, stock(id, item_id))
	p *= Factions.price_mult(spec["faction"])
	p *= 1.0 - BUY_SKILL_DISCOUNT * int(GameState.skills.get(&"comercio", 0))
	# Pechincha que deu certo: preço de amigo para sempre com essa vendedora.
	if GameState.remembers(StringName(id), "pechinchou"):
		p *= 1.0 - BARGAIN_DISCOUNT
	return maxi(1, roundi(p))


## Quanto o vendedor paga por uma entrada do inventário (0 = não compra).
static func sell_price(id: StringName, entry: Dictionary) -> int:
	var spec: Dictionary = merchant(id)
	var item: ItemData = Inventory.item_of(entry)
	if spec.is_empty() or item == null or item.value <= 0:
		return 0
	var goods: Dictionary = spec["goods"]
	var p: float = item.value
	p *= region_mult(spec["region"], item.price_category(), Calendar.season(GameState.day))
	# O que ela já vende: quanto mais tem, menos paga. O resto ela paga como coisa de segunda mão.
	if goods.has(item.id):
		p *= scarcity(int(goods[item.id]), stock(id, item.id))
	else:
		p *= 0.8
	p *= minf(SELL_BASE + SELL_PER_SKILL * int(GameState.skills.get(&"comercio", 0)), 0.65)
	p /= Factions.price_mult(spec["faction"])
	p *= Inventory.entry_condition(entry) if item.has_durability() else 1.0
	var offer: int = maxi(0, floori(p))
	# Nunca paga mais do que cobra: comprar e revender na hora não dá lucro.
	if goods.has(item.id):
		offer = mini(offer, maxi(buy_price(id, item.id) - 1, 0))
	return offer


## Compra uma unidade. "" = deu certo; senão o motivo.
static func buy(id: StringName, item_id: StringName, inv: Inventory) -> String:
	if stock(id, item_id) <= 0:
		return "Acabou."
	var price: int = buy_price(id, item_id)
	if GameState.coins < price:
		return "Falta dinheiro."
	if not inv.can_carry(item_id):
		return "Não cabe na mochila."
	if inv.add(item_id) < 0:
		return "Não cabe na mochila."
	GameState.add_coins(-price)
	var st: Dictionary = state(id)
	st["stock"][String(item_id)] = stock(id, item_id) - 1
	st["cash"] = cash(id) + price
	GameState.train_skill(&"comercio", 0.4)
	return ""


## Vende uma unidade da entrada (uid). "" = deu certo; senão o motivo.
static func sell(id: StringName, uid: int, inv: Inventory) -> String:
	var entry: Dictionary = inv.get_entry(uid)
	if entry.is_empty():
		return "Não tem isso."
	if inv.is_equipped(uid):
		return "Tire antes de vender."
	var price: int = sell_price(id, entry)
	if price <= 0:
		return "Ela não quer isso."
	if cash(id) < price:
		return "Ela não tem dinheiro para isso."
	var item_id: String = String(entry["id"])
	if not inv.remove(uid, 1):
		return "Não tem isso."
	GameState.add_coins(price)
	var st: Dictionary = state(id)
	st["cash"] = cash(id) - price
	var stock_d: Dictionary = st["stock"]
	stock_d[item_id] = int(stock_d.get(item_id, 0)) + 1
	GameState.train_skill(&"comercio", 0.4)
	return ""


## Novo dia: estoque e bolsa voltam um pouco para o normal; o que sobrou de
## mercadoria comprada de você vai sendo vendido a outros.
static func restock_all() -> void:
	for id: StringName in MERCHANTS:
		var spec: Dictionary = MERCHANTS[id]
		var st: Dictionary = state(id)
		var stock_d: Dictionary = st["stock"]
		var goods: Dictionary = spec["goods"]
		for key: Variant in stock_d.keys():
			var normal: int = int(goods.get(StringName(str(key)), 0))
			stock_d[key] = _toward(int(stock_d[key]), normal)
		for item: Variant in goods:
			if not stock_d.has(String(item)):
				stock_d[String(item)] = int(goods[item])
		st["cash"] = _toward(int(st["cash"]), int(spec["cash"]))


static func _toward(current: int, normal: int) -> int:
	if current == normal:
		return current
	var step: int = maxi(1, ceili(absi(normal - current) * RESTOCK_RATE))
	return current + step if current < normal else maxi(normal, current - step)


## Boato de preço: quanto vale um item numa região (para as conversas).
static func rumor_price(region: StringName, item_id: StringName) -> int:
	var item: ItemData = ItemCatalog.get_item(item_id)
	if item == null:
		return 0
	return maxi(1, roundi(item.value * region_mult(region, item.price_category(), Calendar.season(GameState.day))))


## Lê o mercado do save: só números válidos.
static func read_save(data: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not data is Dictionary:
		return out
	for m: Variant in data:
		var v: Variant = data[m]
		if not v is Dictionary or not MERCHANTS.has(StringName(str(m))):
			continue
		var stock_d: Dictionary = {}
		var raw: Variant = (v as Dictionary).get("stock", {})
		if raw is Dictionary:
			for k: Variant in raw:
				if (raw[k] is int or raw[k] is float) and ItemCatalog.has(StringName(str(k))):
					stock_d[str(k)] = clampi(int(raw[k]), 0, 999)
		var c: Variant = (v as Dictionary).get("cash", 0)
		out[str(m)] = {"stock": stock_d, "cash": clampi(int(c), 0, 1000000) if c is int or c is float else 0}
	return out
