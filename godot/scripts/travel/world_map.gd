class_name WorldMap
extends RefCounted
## Mapa de viagem (M8): os lugares da estrada para o leste, as estradas entre
## eles (com a distância em quilômetros e o perigo) e os exércitos que marcham
## pelo mapa. Tudo aqui é só dado e conta; a tela fica em TravelMapScreen e a
## viagem em si em Journey.
##
## Coordenadas do mapa: 0..1000 em x (oeste → leste) e 0..600 em y (norte → sul).
## Cada lugar que dá para entrar tem uma "origem" no mundo 3D: as regiões ficam
## longe umas das outras na mesma cena (Aldermarch na origem).

## Velocidade de viagem (km por hora), já contando paradas e lama.
const FOOT_KMH: float = 4.0
const HORSE_KMH: float = 7.0

## Lugar especial: o trecho de estrada onde um encontro aconteceu.
const ROAD: StringName = &"estrada"
const START: StringName = &"aldermarch"

const PLACES: Dictionary[StringName, Dictionary] = {
	&"aldermarch": {"name": "Aldermarch", "sub": "Pátio das Levas, Portão dos Bois", "pos": Vector2(120, 330),
		"enter": true, "origin": Vector3.ZERO, "market": &"aldermarch",
		"desc": "A capital. A Companhia do Vau acampa encostada à muralha leste, onde ficam o sargento e o quadro de ordens."},
	&"vau_cinzento": {"name": "Vau Cinzento", "sub": "vila da balsa no rio", "pos": Vector2(330, 290),
		"enter": true, "origin": Vector3(1000, 0, 0), "market": &"vau_cinzento",
		"desc": "Vila de pescadores onde a estrada romana atravessa o rio Vau Cinzento. Peixe seco barato e notícias de quem desce o rio."},
	&"marco_velho": {"name": "Pouso do Marco Velho", "sub": "estalagem na estrada romana", "pos": Vector2(540, 340),
		"enter": true, "origin": Vector3(2000, 0, 0), "market": &"marco_velho",
		"desc": "Estalagem e posto de muda ao lado de um marco de pedra mais velho que o reino. A mata em volta esconde os homens do Dente-Podre."},
	&"acampamento": {"name": "Acampamento de Sorvale", "sub": "exército de Valdória na Marca do Leste", "pos": Vector2(740, 300),
		"enter": true, "origin": Vector3(3000, 0, 0), "market": &"marca_leste",
		"desc": "Tendas, lama e paliçada. Daqui sai a comida para Tornemor, quando passa. Tudo custa o dobro."},
	&"tornemor": {"name": "Tornemor", "sub": "cercada por Graumark", "pos": Vector2(860, 250),
		"enter": false, "why": "Tornemor está cercada. Ninguém entra nem sai sem um exército.",
		"desc": "A cidade resiste ao cerco de Konrad, o Esfolador, desde o verão."},
	&"rocabrava": {"name": "Rocabrava", "sub": "fortaleza tomada por Graumark", "pos": Vector2(900, 400),
		"enter": false, "why": "Rocabrava é de Graumark agora. Ir até lá é pedir a forca.",
		"desc": "Caiu no começo do verão. A bandeira do lobo negro tremula nas muralhas."},
	&"estrada": {"name": "Na estrada", "sub": "", "pos": Vector2.ZERO, "enter": true,
		"origin": Vector3(4000, 0, 0), "market": &"", "hidden": true, "desc": ""},
}

## Estradas: [a, b, km, perigo (0..1), "tipo do perigo" (quem costuma aparecer)].
const ROADS: Array[Dictionary] = [
	{"a": &"aldermarch", "b": &"vau_cinzento", "km": 24.0, "danger": 0.12, "who": "estrada"},
	{"a": &"vau_cinzento", "b": &"marco_velho", "km": 30.0, "danger": 0.34, "who": "mata"},
	{"a": &"marco_velho", "b": &"acampamento", "km": 32.0, "danger": 0.3, "who": "fronteira"},
	{"a": &"acampamento", "b": &"tornemor", "km": 18.0, "danger": 0.9, "who": "cerco", "closed": true},
	{"a": &"acampamento", "b": &"rocabrava", "km": 26.0, "danger": 0.9, "who": "cerco", "closed": true},
]

## Exércitos que marcham pelo mapa. Rota em lugares; período em dias para ir e
## voltar. "static": parado (cerco). Só aparecem no mapa e mudam o perigo.
const ARMIES: Array[Dictionary] = [
	{"id": &"cerco", "name": "Cerco de Konrad", "faction": &"graumark", "static": Vector2(880, 270), "radius": 0.0},
	{"id": &"batedores", "name": "Batedores", "faction": &"graumark",
		"route": [&"acampamento", &"marco_velho", &"vau_cinzento"], "period": 5.0, "offset": 0.3, "radius": 70.0},
	{"id": &"coluna", "name": "Coluna de Valdória", "faction": &"valdoria",
		"route": [&"aldermarch", &"vau_cinzento", &"marco_velho", &"acampamento"], "period": 8.0, "offset": 0.0, "radius": 60.0},
]


static func place(id: StringName) -> Dictionary:
	return PLACES.get(id, {})


static func place_name(id: StringName) -> String:
	return String(place(id).get("name", String(id)))


static func can_enter(id: StringName) -> bool:
	return bool(place(id).get("enter", false))


static func origin(id: StringName) -> Vector3:
	return place(id).get("origin", Vector3.ZERO)


## Lugares que aparecem no mapa (sem o trecho de estrada).
static func visible_places() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in PLACES:
		if not PLACES[id].get("hidden", false):
			out.append(id)
	return out


static func road_between(a: StringName, b: StringName) -> Dictionary:
	for r: Dictionary in ROADS:
		if (r["a"] == a and r["b"] == b) or (r["a"] == b and r["b"] == a):
			return r
	return {}


static func neighbors(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for r: Dictionary in ROADS:
		if r.get("closed", false):
			continue
		if r["a"] == id:
			out.append(r["b"])
		elif r["b"] == id:
			out.append(r["a"])
	return out


## Caminho mais curto (lista de lugares, do começo ao fim). Vazio = não tem.
static func path(from: StringName, to: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not PLACES.has(from) or not PLACES.has(to):
		return out
	if from == to:
		out.append(from)
		return out
	var dist: Dictionary = {from: 0.0}
	var prev: Dictionary = {}
	var open: Array[StringName] = [from]
	while not open.is_empty():
		var best: int = 0
		for i: int in open.size():
			if float(dist[open[i]]) < float(dist[open[best]]):
				best = i
		var cur: StringName = open[best]
		open.remove_at(best)
		if cur == to:
			break
		for n: StringName in neighbors(cur):
			var d: float = float(dist[cur]) + float(road_between(cur, n)["km"])
			if not dist.has(n) or d < float(dist[n]):
				dist[n] = d
				prev[n] = cur
				if not open.has(n):
					open.append(n)
	if not dist.has(to):
		return out
	var cur2: StringName = to
	while cur2 != from:
		out.push_front(cur2)
		cur2 = prev[cur2]
	out.push_front(from)
	return out


## Trechos de um caminho: [{"a", "b", "km", "danger", "who"}].
static func legs(p: Array[StringName]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(1, p.size()):
		var r: Dictionary = road_between(p[i - 1], p[i])
		out.append({"a": p[i - 1], "b": p[i], "km": float(r["km"]), "danger": float(r["danger"]),
			"who": String(r["who"])})
	return out


static func route_km(p: Array[StringName]) -> float:
	var km: float = 0.0
	for leg: Dictionary in legs(p):
		km += float(leg["km"])
	return km


## Horas de viagem. A cavalo depende do cavalo (speed_mult).
static func hours(km: float, mounted: bool, speed_mult: float = 1.0) -> float:
	var kmh: float = HORSE_KMH * speed_mult if mounted else FOOT_KMH
	return km / maxf(kmh, 0.5)


## Texto curto das horas ("5 h", "1 dia e 3 h").
static func hours_text(h: float) -> String:
	var total: int = maxi(1, roundi(h))
	if total < 24:
		return "%d h" % total
	var days: int = total / 24
	var rest: int = total % 24
	var d: String = "1 dia" if days == 1 else "%d dias" % days
	return d if rest == 0 else "%s e %d h" % [d, rest]


# ---------------------------------------------------------------- exércitos

## Onde o exército está no mapa no momento t (em dias, com fração).
static func army_pos(army: Dictionary, t_days: float) -> Vector2:
	if army.has("static"):
		return army["static"]
	var route: Array = army["route"]
	var pts: Array[Vector2] = []
	for id: Variant in route:
		pts.append(place(StringName(id))["pos"])
	# Vai e volta: a rota inteira de ida e volta leva "period" dias.
	var k: float = fposmod(t_days / float(army["period"]) + float(army["offset"]), 1.0)
	var u: float = k * 2.0 if k < 0.5 else (1.0 - k) * 2.0
	var segs: int = pts.size() - 1
	var x: float = u * segs
	var i: int = mini(int(x), segs - 1)
	return pts[i].lerp(pts[i + 1], x - i)


static func now_days() -> float:
	return float(GameState.day) + GameState.minute / Calendar.MINUTES_PER_DAY


## Distância de um ponto a um segmento (no mapa).
static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Exércitos de Graumark perto do trecho a–b agora (aumentam o perigo).
static func hostile_near(a: StringName, b: StringName, t_days: float) -> Array[StringName]:
	var out: Array[StringName] = []
	var pa: Vector2 = place(a)["pos"]
	var pb: Vector2 = place(b)["pos"]
	for army: Dictionary in ARMIES:
		if army["faction"] != &"graumark" or float(army["radius"]) <= 0.0:
			continue
		if seg_dist(army_pos(army, t_days), pa, pb) <= float(army["radius"]):
			out.append(army["id"])
	return out


## Perigo do trecho agora (0..1): o da estrada, mais batedores por perto e a noite.
static func leg_danger(a: StringName, b: StringName, t_days: float, night: bool) -> float:
	var r: Dictionary = road_between(a, b)
	if r.is_empty():
		return 0.0
	var d: float = float(r["danger"])
	if not hostile_near(a, b, t_days).is_empty():
		d += 0.25
	if night:
		d *= 1.3
	return clampf(d, 0.0, 0.95)


## Palavra para o perigo (o mapa não mostra número).
static func danger_word(d: float) -> String:
	if d < 0.15:
		return "tranquila"
	if d < 0.3:
		return "arriscada"
	if d < 0.45:
		return "perigosa"
	return "muito perigosa"
