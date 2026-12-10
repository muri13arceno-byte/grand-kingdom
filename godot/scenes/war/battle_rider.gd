class_name BattleRider
extends BattleSoldier
## Cavaleiro da batalha (M9): o mesmo soldado, montado num cavalo feito por
## código (HorseModel), com lança. Não troca golpes parado: carrega a galope
## pelo meio do esquadrão alvo (quem fica na frente da lança leva a ponta;
## quem fica na frente do cavalo é atropelado), passa, dá a volta e carrega de
## novo. Caído, o cavalo fica parado no campo.

const TURN_RATE: float = 1.6
const ACCEL: float = 3.0
const RIDE_THROUGH: float = 14.0
const WHEEL_OUT: float = 26.0
const HIT_REACH: float = 2.2
const HIT_HALF_WIDTH: float = 0.9

var horse: HorseModel
var speed: float = 0.0
var heading: Vector3 = Vector3.FORWARD
## Carga: "chegando", "passando" (atravessa) ou "voltando" (dá a volta).
var charge_state: StringName = &"chegando"
var _charge_point: Vector3 = Vector3.ZERO
var _hit_recently: Dictionary = {}
var _charge_target: Squad = null
var _dismounted: bool = false


func _ready() -> void:
	horse = HorseModel.new()
	horse.name = "Horse"
	add_child(horse)
	super._ready()
	model.set_riding(true)
	poser.stance_target = 1.0
	heading = Vector3(model.global_basis.z.x, 0.0, model.global_basis.z.z).normalized()
	fighter.downed.connect(_fall)


func _fall() -> void:
	if _dismounted:
		return
	_dismounted = true
	model.set_riding(false)
	model.position = Vector3(0.8, 0, 0.0)
	speed = 0.0


## Para onde o cavalo vai (desejado), e a velocidade: o passo é dele.
func step(delta: float, frame: int) -> void:
	if fled or _dismounted:
		_vel = Vector3.ZERO
		if horse != null:
			horse.animate(delta, 0.0, HorseRules.Gait.HALT)
		super.step(delta, frame)
		return
	var want: Vector3 = Vector3.ZERO
	var want_speed: float = 0.0
	if squad != null and squad.is_routed:
		want = battle.flee_dir(self) if battle != null else Vector3.BACK
		want_speed = WarRules.CAVALRY_CHARGE
		if battle != null and battle.left_field(self):
			leave_field()
			return
	elif squad != null and squad.order == WarRules.Order.CARREGAR and squad.target != null and not squad.target.is_out():
		if squad.target != _charge_target:
			_reset_charge()
			_charge_target = squad.target
		var res: Array = _charge_goal()
		want = res[0]
		want_speed = res[1]
	else:
		if _charge_target != null:
			_reset_charge()
		var slot: Vector3 = battle.slot_of(self) if battle != null else global_position
		var to: Vector3 = Vector3(slot.x - global_position.x, 0.0, slot.z - global_position.z)
		var d: float = to.length()
		if d > 0.6:
			want = to / d
			want_speed = clampf(d * 0.8, 1.2, WarRules.CAVALRY_TROT * 1.3)
		elif squad != null:
			want = squad.facing
			want_speed = 0.0
	# Curva limitada (cavalo não gira no lugar) e inércia na velocidade.
	if want.length_squared() > 0.001:
		var ang: float = heading.signed_angle_to(want, Vector3.UP)
		var max_turn: float = TURN_RATE * delta * (1.0 if speed > 2.0 else 1.8)
		heading = heading.rotated(Vector3.UP, clampf(ang, -max_turn, max_turn)).normalized()
	speed = move_toward(speed, want_speed, ACCEL * delta * (2.0 if want_speed < speed else 1.0))
	_vel = heading * speed
	model.rotation.y = atan2(heading.x, heading.z)
	horse.rotation.y = model.rotation.y
	var push: Vector3 = battle.separation(self) * 0.3 if battle != null else Vector3.ZERO
	global_position += (_vel + push) * delta
	if battle != null:
		global_position = battle.constrain(self, global_position)
	fighter.mount_velocity = _vel
	if speed > HorseRules.TRAMPLE_SPEED * 0.9 and battle != null:
		_strike_ahead()
	var gait: int = HorseRules.Gait.HALT
	if speed > 6.0:
		gait = HorseRules.Gait.GALLOP
	elif speed > 3.0:
		gait = HorseRules.Gait.TROT
	elif speed > 0.2:
		gait = HorseRules.Gait.WALK
	_anim_acc += delta
	if (frame + lod_frame) % WarRules.anim_every(tier) == 0:
		horse.animate(_anim_acc, speed, gait)
		var pelvis: Vector3 = model.basis * model.pelvis_local()
		model.position = (horse.seat_global() - global_position) - pelvis
		poser.body_drop = model.pelvis_drop()
		poser.couch = 1.0 if speed > 5.0 else 0.0
		poser.lance_target = model.to_local(global_position + heading * 3.0 + Vector3(0, 1.0, 0))
		model.animate(_anim_acc, 0.0, true)
		model.advance_animation(_anim_acc)
		_anim_acc = 0.0


## Carga acabou ou mudou de alvo: começa uma passagem nova.
func _reset_charge() -> void:
	charge_state = &"chegando"
	_charge_target = null
	_hit_recently.clear()


## Para onde ir na carga e a que velocidade: [direção, velocidade].
func _charge_goal() -> Array:
	var tc: Vector3 = squad.target.center()
	var to: Vector3 = Vector3(tc.x - global_position.x, 0.0, tc.z - global_position.z)
	var d: float = to.length()
	match charge_state:
		&"chegando":
			# Mira um pouco além do centro do alvo: atravessa.
			_charge_point = tc + (to.normalized() if d > 0.1 else heading) * RIDE_THROUGH
			if d < 3.0:
				charge_state = &"passando"
			return [to.normalized() if d > 0.1 else heading, WarRules.CAVALRY_CHARGE]
		&"passando":
			var tp: Vector3 = Vector3(_charge_point.x - global_position.x, 0.0, _charge_point.z - global_position.z)
			if tp.length() < 3.0 or tp.dot(heading) < 0.0:
				charge_state = &"voltando"
			return [tp.normalized() if tp.length() > 0.1 else heading, WarRules.CAVALRY_CHARGE]
		_:
			# Dá a volta abrindo para o lado até ter distância para carregar de novo.
			if d > WHEEL_OUT:
				charge_state = &"chegando"
				_hit_recently.clear()
			var side: Vector3 = Vector3(-heading.z, 0.0, heading.x)
			var away: Vector3 = (-to.normalized() + side * 0.8).normalized() if d > 0.1 else heading
			return [away, WarRules.CAVALRY_TROT * 1.5]


## Lança e cavalo: acerta quem está logo à frente (uma vez por passagem).
func _strike_ahead() -> void:
	var now: float = battle.elapsed  # tempo da batalha (parado na pausa)
	for f: Fighter in battle.enemies_near(self, HIT_REACH + 0.5):
		if speed <= HorseRules.TRAMPLE_SPEED * 0.9:
			break  # a pancada anterior freou o cavalo
		if f.is_down() or f.body() == null:
			continue
		if _hit_recently.has(f) and now - float(_hit_recently[f]) < 3.0:
			continue
		var to: Vector3 = f.body().global_position - global_position
		to.y = 0.0
		var ahead: float = to.dot(heading)
		var lateral: float = absf(to.dot(Vector3(-heading.z, 0.0, heading.x)))
		if ahead < 0.0 or ahead > HIT_REACH or lateral > HIT_HALF_WIDTH:
			continue
		_hit_recently[f] = now
		if HorseRules.is_charge(speed):
			var dmg: float = HorseRules.charge_damage(speed, 1.0 - lateral / HIT_HALF_WIDTH, fighter.forca, 40)
			f.receive_charge(fighter, dmg, true)
		else:
			f.receive_trample(fighter, speed)
		# Bateu: perde um pouco de velocidade.
		speed *= 0.82


func think(_delta: float) -> Vector3:
	return Vector3.ZERO
