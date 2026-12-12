class_name RegionMood
extends RefCounted
## Luz e neblina de cada região (M10). O DayNight calcula o céu pela hora e
## pelo clima; aqui cada lugar puxa para o seu jeito: névoa do rio baixa e
## azulada no Vau Cinzento, mata escura e verde no Marco Velho, fumaça de
## fogueira no acampamento, poeira no campo de batalha e fumaça no cerco.
##
## Cada clima de lugar:
##   tint      cor da neblina (de dia; à noite escurece junto)
##   mix       quanto a cor do lugar vale sobre a do céu (0..1)
##   fog       neblina a mais (densidade)
##   height    neblina rasteira: densidade (0 = sem) e altura em "floor"
##   ambient   luz ambiente (multiplica)
##   sun       força do sol (multiplica) e sun_tint (cor)
##   sat       saturação (multiplica)

const NEUTRAL: Dictionary = {"tint": Color(1, 1, 1), "mix": 0.0, "fog": 0.0, "height": 0.0, "floor": 0.0,
	"ambient": 1.0, "sun": 1.0, "sun_tint": Color(1, 1, 1), "sat": 1.0}

const MOODS: Dictionary[StringName, Dictionary] = {
	&"aldermarch": {},
	&"vau_cinzento": {"tint": Color("#B4C4D6"), "mix": 0.55, "fog": 0.0025, "height": 0.05, "floor": 0.8,
		"ambient": 0.95, "sun": 0.9, "sun_tint": Color(0.95, 0.97, 1.0), "sat": 0.9},
	&"marco_velho": {"tint": Color("#8FA287"), "mix": 0.5, "fog": 0.005, "height": 0.02, "floor": 0.5,
		"ambient": 0.8, "sun": 0.82, "sun_tint": Color(0.96, 1.0, 0.88), "sat": 0.9},
	&"acampamento": {"tint": Color("#C8B396"), "mix": 0.5, "fog": 0.0035, "height": 0.02, "floor": 1.5,
		"ambient": 0.95, "sun": 0.97, "sun_tint": Color(1.0, 0.92, 0.8), "sat": 0.9},
	&"estrada": {"tint": Color("#D9CCB2"), "mix": 0.3, "fog": 0.0015, "sun_tint": Color(1.0, 0.97, 0.9)},
	&"batalha_campo_sorvale": {"tint": Color("#CCBDA4"), "mix": 0.5, "fog": 0.004, "height": 0.02, "floor": 0.8,
		"ambient": 0.92, "sun": 0.95, "sun_tint": Color(1.0, 0.92, 0.8), "sat": 0.82},
	&"batalha_cerco_rocabrava": {"tint": Color("#9A8C84"), "mix": 0.6, "fog": 0.007, "height": 0.04, "floor": 2.0,
		"ambient": 0.85, "sun": 0.85, "sun_tint": Color(1.0, 0.8, 0.64), "sat": 0.74},
}


## Qual clima vale agora: a batalha em andamento, senão a região.
static func key_now() -> StringName:
	if not Campaign.active.is_empty():
		return StringName("batalha_" + Campaign.active)
	return GameState.region


## O clima completo (o que faltar vem do neutro).
static func get_mood(key: StringName) -> Dictionary:
	var out: Dictionary = NEUTRAL.duplicate()
	var m: Dictionary = MOODS.get(key, {})
	for k: String in m:
		out[k] = m[k]
	return out


## Mistura dois climas (t = 0 → a, 1 → b), para a troca não pular.
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {}
	for k: String in NEUTRAL:
		var va: Variant = a.get(k, NEUTRAL[k])
		var vb: Variant = b.get(k, NEUTRAL[k])
		if va is Color:
			out[k] = (va as Color).lerp(vb as Color, t)
		else:
			out[k] = lerpf(float(va), float(vb), t)
	return out
