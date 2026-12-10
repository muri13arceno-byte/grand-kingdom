class_name Calendar
extends RefCounted
## Relógio e calendário do mundo (M6). O tempo fica no GameState (dia e minuto
## do dia); aqui só as contas: estação, hora, parte do dia e luz do sol.
## O jogo começa no Ano 1187 da Chama, começo do Outono, às 8 da manhã.

const MINUTES_PER_DAY: float = 1440.0
const START_MINUTE: float = 8.0 * 60.0
## Minutos de jogo por segundo real. 0,5 = 1 dia em 48 minutos (escolha 1A).
const TIME_SCALE: float = 0.5
## Dias de cada estação (curto, para o jogo mostrar as quatro).
const DAYS_PER_SEASON: int = 12
## Ordem das estações; o jogo começa no Outono (índice 2).
const SEASONS: Array[StringName] = [&"primavera", &"verao", &"outono", &"inverno"]
const SEASON_LABELS: Dictionary[StringName, String] = {
	&"primavera": "Primavera", &"verao": "Verão", &"outono": "Outono", &"inverno": "Inverno",
}
const START_SEASON: int = 2
## Nascer e pôr do sol (minuto do dia) por estação: inverno tem dia curto.
const SUN_TIMES: Dictionary[StringName, Vector2] = {
	&"primavera": Vector2(6.0 * 60.0, 19.5 * 60.0),
	&"verao": Vector2(5.0 * 60.0, 21.0 * 60.0),
	&"outono": Vector2(6.5 * 60.0, 18.5 * 60.0),
	&"inverno": Vector2(7.5 * 60.0, 17.0 * 60.0),
}
## Quanto dura o amanhecer e o entardecer (minutos).
const TWILIGHT: float = 50.0


## Índice da estação (0 primavera .. 3 inverno) de um dia (1 = primeiro dia do jogo).
static func season_index(day: int) -> int:
	return (START_SEASON + (maxi(day, 1) - 1) / DAYS_PER_SEASON) % SEASONS.size()


static func season(day: int) -> StringName:
	return SEASONS[season_index(day)]


static func season_label(day: int) -> String:
	return SEASON_LABELS[season(day)]


## Dia dentro da estação (1 .. DAYS_PER_SEASON).
static func day_of_season(day: int) -> int:
	return (maxi(day, 1) - 1) % DAYS_PER_SEASON + 1


## Anos que passaram desde o começo: o ano vira quando começa a primavera.
static func years_passed(day: int) -> int:
	var seasons: int = START_SEASON + (maxi(day, 1) - 1) / DAYS_PER_SEASON
	return seasons / SEASONS.size()


## "começo", "meio" ou "fim" da estação.
static func season_phase(day: int) -> String:
	var d: int = day_of_season(day)
	if d <= DAYS_PER_SEASON / 3:
		return "começo"
	if d <= DAYS_PER_SEASON * 2 / 3:
		return "meio"
	return "fim"


## "14h05"
static func clock_text(minute: float) -> String:
	var m: int = int(minute) % int(MINUTES_PER_DAY)
	return "%dh%02d" % [m / 60, m % 60]


static func hour(minute: float) -> int:
	return (int(minute) % int(MINUTES_PER_DAY)) / 60


## Madrugada, manhã, tarde ou noite (pelo sol da estação).
static func part_of_day(minute: float, day: int) -> String:
	var sun: Vector2 = SUN_TIMES[season(day)]
	if minute < sun.x - TWILIGHT * 0.5:
		return "madrugada"
	if minute < 12.0 * 60.0:
		return "manhã"
	if minute < sun.y + TWILIGHT * 0.5:
		return "tarde"
	return "noite"


## Luz do dia de 0 (noite fechada) a 1 (sol alto), com amanhecer e entardecer suaves.
static func daylight(minute: float, day: int) -> float:
	var sun: Vector2 = SUN_TIMES[season(day)]
	var rise: float = smoothstep(sun.x - TWILIGHT * 0.5, sun.x + TWILIGHT * 0.5, minute)
	var set_: float = 1.0 - smoothstep(sun.y - TWILIGHT * 0.5, sun.y + TWILIGHT * 0.5, minute)
	return clampf(minf(rise, set_), 0.0, 1.0)


static func is_night(minute: float, day: int) -> bool:
	return daylight(minute, day) < 0.2


## Quão perto do nascer ou do pôr do sol (0 = longe, 1 = no horizonte): tinge o céu de laranja.
static func dusk(minute: float, day: int) -> float:
	var sun: Vector2 = SUN_TIMES[season(day)]
	var d: float = minf(absf(minute - sun.x), absf(minute - sun.y))
	return clampf(1.0 - d / (TWILIGHT * 1.6), 0.0, 1.0)


## Altura do sol (0 no horizonte, 1 no ponto mais alto; negativo de noite).
static func sun_height(minute: float, day: int) -> float:
	var sun: Vector2 = SUN_TIMES[season(day)]
	var noon: float = (sun.x + sun.y) * 0.5
	var half: float = (sun.y - sun.x) * 0.5
	return clampf(1.0 - absf(minute - noon) / half, -1.0, 1.0)


## Lado do céu do sol: -1 nascente (leste) .. +1 poente (oeste).
static func sun_side(minute: float, day: int) -> float:
	var sun: Vector2 = SUN_TIMES[season(day)]
	return clampf(inverse_lerp(sun.x, sun.y, minute) * 2.0 - 1.0, -1.2, 1.2)


## Minutos até o próximo horário (0..1439) a partir de agora (sempre para frente; 0 vira um dia).
static func minutes_until(now: float, target: float) -> float:
	var d: float = fposmod(target - now, MINUTES_PER_DAY)
	return d if d > 0.0001 else MINUTES_PER_DAY


## Minutos até o próximo nascer do sol mais `after` minutos. Se o nascer de hoje
## já passou, vale o de amanhã, com o sol da estação de amanhã.
static func minutes_until_sunrise(now: float, day: int, after: float = 30.0) -> float:
	var today: float = SUN_TIMES[season(day)].x + after
	if now < today - 0.0001:
		return today - now
	return MINUTES_PER_DAY - now + SUN_TIMES[season(day + 1)].x + after


## Texto do diário/HUD: "Dia 3 do Outono, ano 1187".
static func date_text(day: int, year: int) -> String:
	return "%dº dia do %s, ano %d da Chama" % [day_of_season(day), season_label(day), year]
