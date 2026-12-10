class_name HorseRules
extends RefCounted
## Regras puras do cavalo (M7, escolha 1A): marchas com inércia, curva que
## fecha menos quanto mais rápido, fôlego do cavalo, golpe montado que cresce
## com a velocidade e carga com lança. Tudo estático para os testes headless.
## Montaria (0 a 100) deixa o cavalo mais obediente: acelera, vira e cansa
## menos, e segura melhor o cavaleiro na sela.

enum Gait { HALT, WALK, TROT, CANTER, GALLOP }

const GAIT_NAMES: Dictionary[Gait, String] = {
	Gait.HALT: "parado", Gait.WALK: "passo", Gait.TROT: "trote", Gait.CANTER: "galope", Gait.GALLOP: "disparada",
}
## Velocidade de cada marcha (m/s). A disparada só com Shift a galope.
const GAIT_SPEED: Dictionary[Gait, float] = {
	Gait.HALT: 0.0, Gait.WALK: 1.8, Gait.TROT: 4.2, Gait.CANTER: 8.0, Gait.GALLOP: 11.0,
}
## Marcha mais alta que W alcança (a disparada é com Shift).
const TOP_GAIT: Gait = Gait.CANTER
## Ré (S segurado parado).
const BACK_SPEED: float = 1.1

## Aceleração e freio (m/s²) e curva (graus/s) parada e na disparada.
const ACCEL: float = 3.2
const BRAKE: float = 6.5
const TURN_SLOW_DEG: float = 120.0
const TURN_FAST_DEG: float = 40.0

## Fôlego do cavalo: máximo, gasto e volta por segundo em cada marcha.
const STAMINA_MAX: float = 100.0
const STAMINA_RATE: Dictionary[Gait, float] = {
	Gait.HALT: 12.0, Gait.WALK: 8.0, Gait.TROT: 2.0, Gait.CANTER: -5.0, Gait.GALLOP: -13.0,
}
## Abaixo disto o cavalo não galopa (cai para o trote).
const TIRED: float = 18.0

## Golpe montado: até isto a mais de dano na disparada; alcance extra (m).
const MOUNTED_BONUS_MAX: float = 0.9
const MOUNTED_REACH: float = 0.7
## Golpe em escudo acima deste bônus dá tranco: o braço fica sem atacar um tempo.
const JOLT_BONUS: float = 0.55
const JOLT_TIME: float = 1.6

## Carga com lança: velocidade mínima (galope), dano base, tempo para abaixar.
const CHARGE_MIN_SPEED: float = 6.0
const LANCE_DAMAGE: float = 34.0
const COUCH_TIME: float = 0.55
## Quanto a ponta da lança vai para os lados com o mouse (m, a 2,8 m à frente).
const LANCE_AIM_RANGE: float = 0.45
## Fôlego do cavaleiro gasto por segundo com a lança abaixada.
const COUCH_DRAIN: float = 4.0

## Atropelar: a partir do trote, quem está na frente do cavalo cai.
const TRAMPLE_SPEED: float = 3.6


static func gait_name(g: int) -> String:
	return GAIT_NAMES.get(g, "?")


## Montaria (0..100) -> 0..1.
static func skill01(montaria: int) -> float:
	return clampf(montaria / 100.0, 0.0, 1.0)


## Marcha seguinte ao apertar W (sobe) ou S (desce). Cansado não passa do trote.
static func shift_gait(current: int, up: bool, stamina: float) -> int:
	var g: int = current + (1 if up else -1)
	g = clampi(g, Gait.HALT, TOP_GAIT)
	if stamina < TIRED and g > Gait.TROT:
		g = Gait.TROT
	return g


## Marcha valendo agora: Shift a galope vira disparada; cansado cai para o trote.
static func effective_gait(selected: int, spur: bool, stamina: float) -> int:
	var g: int = selected
	if spur and g == Gait.CANTER:
		g = Gait.GALLOP
	if stamina < TIRED and g > Gait.TROT:
		g = Gait.TROT
	return g


## Velocidade alvo (m/s) da marcha. Montaria dá até +8%.
static func target_speed(gait: int, montaria: int = 0) -> float:
	return GAIT_SPEED.get(gait, 0.0) * (1.0 + 0.08 * skill01(montaria))


## Aproxima a velocidade do alvo com inércia (acelera devagar, freia mais rápido).
static func approach_speed(speed: float, target: float, delta: float, montaria: int = 0) -> float:
	var rate: float = (ACCEL if target > speed else BRAKE) * (1.0 + 0.3 * skill01(montaria))
	return move_toward(speed, target, rate * delta)


## Quanto o cavalo vira por segundo (radianos) nessa velocidade.
static func turn_rate(speed: float, montaria: int = 0) -> float:
	var t: float = clampf(absf(speed) / GAIT_SPEED[Gait.GALLOP], 0.0, 1.0)
	var deg: float = lerpf(TURN_SLOW_DEG, TURN_FAST_DEG, t) * (1.0 + 0.25 * skill01(montaria))
	return deg_to_rad(deg)


## Fôlego depois de delta segundos na marcha. Montaria gasta até 30% menos.
static func tick_stamina(stamina: float, gait: int, delta: float, montaria: int = 0) -> float:
	var rate: float = STAMINA_RATE.get(gait, 0.0)
	if rate < 0.0:
		rate *= 1.0 - 0.3 * skill01(montaria)
	return clampf(stamina + rate * delta, 0.0, STAMINA_MAX)


## Bônus do golpe montado pela velocidade (0 parado, até MOUNTED_BONUS_MAX).
## closing: quanto o cavalo vem na direção do alvo (m/s; de lado conta 70%).
static func mounted_bonus(closing: float) -> float:
	var t: float = clampf(closing / GAIT_SPEED[Gait.GALLOP], 0.0, 1.0)
	return MOUNTED_BONUS_MAX * t * t * 0.5 + MOUNTED_BONUS_MAX * t * 0.5


## Velocidade que conta no golpe: a da frente inteira, a de lado pela metade
## (o golpe de lado acompanha o cavalo passando).
static func closing_speed(velocity: Vector3, to_target: Vector3) -> float:
	var flat_v: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var flat_t: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
	if flat_t.length() < 0.01:
		return flat_v.length()
	var along: float = flat_v.dot(flat_t.normalized())
	var side: float = sqrt(maxf(flat_v.length_squared() - along * along, 0.0))
	return maxf(along, 0.0) + side * 0.7


## Montado o golpe de baixo vira golpe de cima (não dá para golpear o chão).
static func mounted_dir(dir: int) -> int:
	return CombatRules.Dir.UP if dir == CombatRules.Dir.DOWN else dir


## Dano da carga: cresce com a velocidade e com a pontaria.
## speed (m/s); accuracy 0..1 (1 = no meio do alvo).
static func charge_damage(speed: float, accuracy: float, forca: int = 5, montaria: int = 0) -> float:
	if speed < 0.5:
		return 0.0
	var s: float = pow(clampf(speed / GAIT_SPEED[Gait.CANTER], 0.0, 1.6), 1.3)
	var a: float = lerpf(0.45, 1.0, clampf(accuracy, 0.0, 1.0))
	var body: float = 1.0 + (clampi(forca, 1, 10) - 5) * 0.03 + 0.15 * skill01(montaria)
	return LANCE_DAMAGE * s * a * body


## É carga de verdade (rápido o bastante para derrubar)?
static func is_charge(speed: float) -> bool:
	return speed >= CHARGE_MIN_SPEED


## Chance (0..1) da lança quebrar num acerto. Mais rápido e mais no meio
## (mais força passando pela haste) quebra mais.
static func break_chance(speed: float, accuracy: float) -> float:
	if speed < CHARGE_MIN_SPEED:
		return 0.0
	var s: float = clampf((speed - CHARGE_MIN_SPEED) / (GAIT_SPEED[Gait.GALLOP] - CHARGE_MIN_SPEED), 0.0, 1.0)
	return clampf(0.12 + 0.3 * s + 0.15 * clampf(accuracy, 0.0, 1.0), 0.0, 0.6)


## Folga (m) para a ponta da lança pegar uma argola. Montaria alarga um pouco.
static func ring_tolerance(montaria: int = 0) -> float:
	return 0.16 + 0.08 * skill01(montaria)


## Quintana: acerto no escudo a esta distância do meio (m) = em cheio.
const QUINTAIN_CLEAN: float = 0.14
## Velocidade de giro do braço (rad/s): em cheio gira pouco, torto gira muito.
static func quintain_spin(offset: float, speed: float) -> float:
	var off: float = clampf(absf(offset) / 0.32, 0.0, 1.0)
	var push: float = clampf(speed / GAIT_SPEED[Gait.CANTER], 0.3, 1.4)
	return lerpf(2.2, 9.5, off) * push


## Chance de cair da sela ao levar um tranco (saco da quintana, golpe forte).
## force 0..1. Montaria segura.
static func fall_chance(force: float, montaria: int = 0) -> float:
	return clampf(0.75 * clampf(force, 0.0, 1.0) - 0.55 * skill01(montaria), 0.03, 0.9)
