class_name Weather
extends RefCounted
## Clima do dia (M6). Muda de 4 em 4 horas, puxado pela estação: outono de
## chuva, inverno de neve, verão seco. É sorteado de forma fixa pela semente do
## jogo, pelo dia e pelo bloco de horas: o mesmo save sempre tem o mesmo tempo,
## sem precisar guardar nada além da semente.

const BLOCK_MINUTES: float = 240.0
const IDS: Array[StringName] = [&"limpo", &"nublado", &"chuva", &"neblina", &"neve"]

## Como cada clima pesa no mundo:
## rain/snow: força da chuva e da neve (partículas), fog: névoa,
## clouds: céu fechado (0..1), sight: quanto se enxerga (testemunhas), wet: chão molhado.
const INFO: Dictionary[StringName, Dictionary] = {
	&"limpo": {"label": "Céu limpo", "rain": 0.0, "snow": 0.0, "fog": 0.0, "clouds": 0.0, "sight": 1.0, "wet": 0.0},
	&"nublado": {"label": "Nublado", "rain": 0.0, "snow": 0.0, "fog": 0.15, "clouds": 0.55, "sight": 0.95, "wet": 0.0},
	&"chuva": {"label": "Chuva", "rain": 1.0, "snow": 0.0, "fog": 0.35, "clouds": 0.85, "sight": 0.7, "wet": 1.0},
	&"neblina": {"label": "Neblina", "rain": 0.0, "snow": 0.0, "fog": 1.0, "clouds": 0.4, "sight": 0.5, "wet": 0.3},
	&"neve": {"label": "Neve", "rain": 0.0, "snow": 1.0, "fog": 0.4, "clouds": 0.7, "sight": 0.75, "wet": 0.0},
}

## Chance de cada clima por estação (pesos).
const SEASON_WEIGHTS: Dictionary[StringName, Dictionary] = {
	&"primavera": {&"limpo": 4, &"nublado": 3, &"chuva": 3, &"neblina": 1},
	&"verao": {&"limpo": 7, &"nublado": 2, &"chuva": 1},
	&"outono": {&"limpo": 3, &"nublado": 3, &"chuva": 4, &"neblina": 2},
	&"inverno": {&"limpo": 2, &"nublado": 3, &"chuva": 1, &"neblina": 2, &"neve": 4},
}
## Chance de o bloco repetir o clima do bloco anterior (o tempo não pula toda hora).
const KEEP_CHANCE: float = 0.5
const MAX_DEPTH: int = 6


static func label(id: StringName) -> String:
	return String(INFO.get(id, INFO[&"limpo"])["label"])


static func info(id: StringName) -> Dictionary:
	return INFO.get(id, INFO[&"limpo"])


## Clima no dia e minuto dados.
static func at(seed: int, day: int, minute: float) -> StringName:
	var block: int = clampi(int(minute / BLOCK_MINUTES), 0, 5)
	return _block(seed, maxi(day, 1), block, MAX_DEPTH)


## Clima do próximo bloco (para o céu ir mudando antes da troca).
static func next(seed: int, day: int, minute: float) -> StringName:
	var block: int = clampi(int(minute / BLOCK_MINUTES), 0, 5) + 1
	var d: int = maxi(day, 1)
	if block > 5:
		block = 0
		d += 1
	return _block(seed, d, block, MAX_DEPTH)


static func _block(seed: int, day: int, block: int, depth: int) -> StringName:
	# Primeiro dia até a tarde: sol, para a chegada ao Pátio.
	if day == 1 and block <= 3:
		return &"limpo"
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, day, block])
	if depth > 0 and rng.randf() < KEEP_CHANCE:
		var pd: int = day
		var pb: int = block - 1
		if pb < 0:
			pb = 5
			pd -= 1
		if pd >= 1:
			var prev: StringName = _block(seed, pd, pb, depth - 1)
			return _fit(prev, Calendar.season(day), block)
	return _fit(_pick(rng, Calendar.season(day)), Calendar.season(day), block)


static func _pick(rng: RandomNumberGenerator, season: StringName) -> StringName:
	var weights: Dictionary = SEASON_WEIGHTS[season]
	var total: int = 0
	for w: Variant in weights.values():
		total += int(w)
	var roll: int = rng.randi_range(1, total)
	for id: Variant in weights:
		roll -= int(weights[id])
		if roll <= 0:
			return StringName(id)
	return &"limpo"


## Ajusta à estação e à hora: neve só no inverno (fora dele vira chuva), chuva
## no inverno de neve vira neve às vezes, neblina só de madrugada e de manhã.
static func _fit(id: StringName, season: StringName, block: int) -> StringName:
	if id == &"neve" and season != &"inverno":
		return &"chuva"
	if id == &"neblina" and block >= 3:
		return &"nublado"
	return id


## Quanto se enxerga agora (0..1): de noite bem menos; com chuva e neblina também.
static func sight(id: StringName, daylight: float) -> float:
	return float(info(id)["sight"]) * lerpf(0.35, 1.0, clampf(daylight, 0.0, 1.0))


## Frio de verdade: inverno, ou neve/chuva no fim do outono.
static func is_cold(id: StringName, season: StringName) -> bool:
	return season == &"inverno" or id == &"neve"


static func is_wet(id: StringName) -> bool:
	return float(info(id)["rain"]) > 0.0 or float(info(id)["snow"]) > 0.0
