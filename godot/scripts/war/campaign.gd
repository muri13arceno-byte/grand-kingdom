class_name Campaign
extends RefCounted
## A guerra anda sozinha, no ritmo do jogo: as batalhas só acontecem quando há
## invasão (Graumark entra em Sorvale) ou guerra (o contra-ataque a Rocabrava).
## Não há hora marcada: quando o exército chega, o Marechal chama, a qualquer
## hora, e a batalha espera um tempo. Quem não aparece, o exército luta sem.
##
## Estado em GameState.war:
##   invasion_at  minuto absoluto em que a próxima coluna de Graumark chega
##   siege_at     minuto absoluto em que o Marechal marcha para Rocabrava (-1 = não)
##   rocabrava    true quando Rocabrava foi retomada
##   called       ids das chamadas já avisadas (para avisar uma vez só)

const INVASION: String = "campo_sorvale"
const SIEGE: String = "cerco_rocabrava"
## Primeira invasão: entre 2 e 4 dias depois do começo da guerra.
const FIRST_INVASION_DAYS: Vector2i = Vector2i(2, 4)
## Depois de cada invasão, a próxima vem entre 5 e 8 dias.
const NEXT_INVASION_DAYS: Vector2i = Vector2i(5, 8)
## Depois de vencer em Sorvale, o contra-ataque sai 2 dias depois.
const SIEGE_AFTER_DAYS: int = 2
## Quanto tempo o exército espera por você depois de chamar (horas).
const WINDOW_HOURS: Dictionary[String, float] = {INVASION: 18.0, SIEGE: 30.0}

## A batalha que o jogador está lutando agora ("" = nenhuma). O relógio anda
## durante a luta, e tick() não pode resolver essa "sem você" ao mesmo tempo.
static var active: String = ""
## Chance de Valdória vencer sem você.
const WIN_WITHOUT_YOU: Dictionary[String, float] = {INVASION: 0.55, SIEGE: 0.35}


static func now_abs() -> float:
	return float(GameState.day) * Calendar.MINUTES_PER_DAY + GameState.minute


## Começa a guerra no save (ou num save antigo) com a primeira invasão marcada.
static func ensure() -> void:
	if GameState.war.has("invasion_at"):
		return
	var rng: RandomNumberGenerator = _rng("inicio", GameState.day)
	var days: int = rng.randi_range(FIRST_INVASION_DAYS.x, FIRST_INVASION_DAYS.y)
	GameState.war = {"invasion_at": _at(GameState.day + days, rng), "siege_at": -1.0,
		"rocabrava": false, "called": []}


## Quando a batalha abre (minuto absoluto; -1 = não marcada).
static func opens_at(id: String) -> float:
	ensure()
	if id == INVASION:
		return float(GameState.war.get("invasion_at", -1.0))
	if id == SIEGE and not bool(GameState.war.get("rocabrava", false)):
		return float(GameState.war.get("siege_at", -1.0))
	return -1.0


static func is_open(id: String) -> bool:
	var at: float = opens_at(id)
	if at < 0.0:
		return false
	var t: float = now_abs()
	return t >= at and t < at + WINDOW_HOURS.get(id, 12.0) * 60.0


## Ids das batalhas abertas agora.
static func open_battles() -> Array[String]:
	var out: Array[String] = []
	for id: String in [INVASION, SIEGE]:
		if is_open(id):
			out.append(id)
	return out


## O que o Marechal diz da batalha quando ela não está aberta.
static func status(id: String) -> String:
	var at: float = opens_at(id)
	if id == SIEGE and bool(GameState.war.get("rocabrava", false)):
		return "Rocabrava já é de Valdória de novo."
	if at < 0.0:
		return "Antes de marchar sobre Rocabrava, Sorvale precisa estar limpo de Graumark."
	if is_open(id):
		var left: float = at + WINDOW_HOURS.get(id, 12.0) * 60.0 - now_abs()
		return "O exército está em armas. Espera por você mais %d h." % maxi(ceili(left / 60.0), 1)
	var days: float = (at - now_abs()) / Calendar.MINUTES_PER_DAY
	if id == INVASION:
		if days < 1.5:
			return "Os batedores viram a coluna de Graumark perto do rio. Chega a qualquer hora."
		return "Os batedores dizem que Graumark junta gente do outro lado do rio (uns %d dias)." % roundi(days)
	return "O Marechal junta o aríete e as escadas. Marcha em %d dia(s)." % maxi(ceili(days), 1)


## Hora a hora: avisa quando o Marechal chama e resolve quem não apareceu.
## Devolve os avisos para a tela.
static func tick() -> PackedStringArray:
	var notes: PackedStringArray = []
	ensure()
	var called: Array = GameState.war.get("called", [])
	for id: String in [INVASION, SIEGE]:
		if id == active:
			continue
		var at: float = opens_at(id)
		if at < 0.0:
			continue
		var key: String = "%s@%d" % [id, int(at)]
		if is_open(id) and not called.has(key):
			called.append(key)
			if GameState.has_flag(&"alistado"):
				notes.append("Toque de reunir! %s: o Marechal Strand chama a tropa no acampamento de Sorvale." % Battle.BATTLES[id]["title"])
		elif now_abs() >= at + WINDOW_HOURS.get(id, 12.0) * 60.0:
			notes.append(_fought_without_you(id))
	GameState.war["called"] = called.slice(maxi(called.size() - 8, 0))
	return notes


## Depois de uma batalha (com você ou sem): marca o que vem a seguir.
static func after_battle(id: String, result: String) -> void:
	ensure()
	var rng: RandomNumberGenerator = _rng(id, GameState.day)
	if id == INVASION:
		var days: int = rng.randi_range(NEXT_INVASION_DAYS.x, NEXT_INVASION_DAYS.y)
		GameState.war["invasion_at"] = _at(GameState.day + days, rng)
		if result == "venceu" and not bool(GameState.war.get("rocabrava", false)) \
				and float(GameState.war.get("siege_at", -1.0)) < now_abs():
			GameState.war["siege_at"] = _at(GameState.day + SIEGE_AFTER_DAYS, rng)
	elif id == SIEGE:
		GameState.war["siege_at"] = -1.0
		if result == "venceu":
			GameState.war["rocabrava"] = true


static func _fought_without_you(id: String) -> String:
	var rng: RandomNumberGenerator = _rng(id + "_sem", GameState.day)
	var won: bool = rng.randf() < WIN_WITHOUT_YOU.get(id, 0.5)
	var result: String = "venceu" if won else "perdeu"
	after_battle(id, result)
	var title: String = String(Battle.BATTLES[id]["title"])
	if GameState.has_flag(&"alistado"):
		GameState.add_merit(-1)
		GameState.add_honor(-5)
		return "%s aconteceu sem você (%s). O Marechal deu pela sua falta." % [title, "vitória" if won else "derrota"]
	return "Notícia da fronteira: %s terminou em %s para Valdória." % [title, "vitória" if won else "derrota"]


## Hora de chegada: qualquer hora do dia (o exército não espera o sol).
static func _at(day: int, rng: RandomNumberGenerator) -> float:
	return float(day) * Calendar.MINUTES_PER_DAY + float(rng.randi_range(0, 23)) * 60.0


static func _rng(tag: String, day: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, day, tag, "guerra"])
	return rng


static func read_save(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d: Dictionary = data
	if not d.has("invasion_at"):
		return {}
	var called: Array = []
	if d.get("called") is Array:
		for c: Variant in d["called"]:
			if c is String:
				called.append(c)
	return {"invasion_at": _num(d.get("invasion_at"), -1.0), "siege_at": _num(d.get("siege_at"), -1.0),
		"rocabrava": d.get("rocabrava") == true, "called": called, "a_cavalo": d.get("a_cavalo") == true}


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if v is int or v is float else fallback


# ---------------------------------------------------------------- a cavalo

## No começo se luta a pé. Cabo de Lança (ou Veterano com muito mérito) pode
## escolher ir a cavalo: o seu, ou um da Companhia emprestado.
const RIDE_RANK: int = 3
const RIDE_VETERAN_MERIT: int = 18


static func can_ride() -> bool:
	return GameState.rank >= RIDE_RANK or (GameState.rank == RIDE_RANK - 1 and GameState.merit >= RIDE_VETERAN_MERIT)


static func rides() -> bool:
	return can_ride() and GameState.war.get("a_cavalo", false) == true


static func set_ride(on: bool) -> void:
	ensure()
	GameState.war["a_cavalo"] = on and can_ride()
