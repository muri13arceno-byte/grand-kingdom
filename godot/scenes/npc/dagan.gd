class_name Dagan
extends CharacterBody3D
## Mestre de Armas Dagan Volk (docs/lore/enciclopedia.md): instrutor das levas.
## Alto, magro, tapa-olho no olho esquerdo, espada de treino de madeira.
## Fora do duelo fica parado olhando quem chega. No duelo (active = true) luta
## com a mesma regra do jogador (Fighter): lê o golpe armado e bloqueia o lado
## certo na maioria das vezes, castiga quem fica só bloqueando com um chute e
## recua quando cansa. Fala pouco e humilha com uma frase.

const WEAPON: WeaponData = preload("res://data/weapons/espada_treino.tres")
const MOVE_SPEED: float = 2.1
const KEEP_MIN: float = 1.25
const KEEP_MAX: float = 1.85

var _walk: Vector3 = Vector3.ZERO
## Chance de ler o golpe e bloquear o lado certo, e o tempo de reação (s).
const READ_CHANCE: float = 0.68
const REACT_MIN: float = 0.14
const REACT_MAX: float = 0.34
const LINE_COOLDOWN: float = 3.5

## Fala curta (legenda na tela).
signal said(text: String)

const LINES: Dictionary[StringName, Array] = {
	&"parry": ["Lento.", "Eu vi esse golpe antes de você pensar nele.", "Você avisa com o ombro."],
	&"hit_player": ["Morto. De novo.", "Guarda.", "Na frente de verdade, isso era o seu pescoço."],
	&"took_hit": ["Bom. De novo.", "Isso. Não comemora.", "Sorte. Prova que não foi."],
	&"turtle": ["Bloquear não ganha luta.", "Guarda parada é porta aberta."],
	&"tired": ["Respira. O inimigo não espera."],
}

var fighter: Fighter
var model: PlayerModel
var poser: CombatPoser
## O adversário do duelo (o jogador).
var opponent: Fighter
var active: bool = false:
	set(v):
		active = v
		if poser != null:
			poser.stance_target = 1.0 if v else 0.0
		if not v and fighter != null:
			fighter.stop_block()

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _react_timer: float = -1.0
var _planned_block: int = -1
var _last_opponent_state: Fighter.State = Fighter.State.READY
var _attack_cooldown: float = 1.2
var _hold_until: float = 0.0
var _opponent_block_time: float = 0.0
var _strafe: float = 1.0
var _strafe_timer: float = 0.0
var _line_timer: float = 0.0


## Ficha do Dagan para o modelo (corpo, rosto e marcas).
static func sheet() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"masculino"
	s.height = 0.95
	s.build = &"magro"
	s.age = 41
	s.face_shape = &"fino"
	s.nose_length = 0.5
	s.nose_width = -0.2
	s.mouth_width = -0.3
	s.brows = &"grossa"
	s.eye_shape = &"estreito"
	s.eye_color = &"cinza"
	s.skin = &"trigueira"
	s.marks = [&"tapa_olho", &"cicatriz_olho"]
	s.hair_style = &"raspado"
	s.hair_color = &"preto"
	s.beard = &"por_fazer"
	s.social_class = &"ferreiro"
	s.first_name = "Dagan"
	s.family_name = "Volk"
	return s


func _init() -> void:
	name = "Dagan"
	collision_layer = 4
	collision_mask = 1 | 2
	_rng.seed = 41


func _ready() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.9
	shape.shape = capsule
	shape.position.y = 0.95
	add_child(shape)
	model = PlayerModel.new()
	model.name = "Model"
	model.sheet = sheet()
	add_child(model)
	fighter = Fighter.new()
	fighter.name = "Fighter"
	fighter.weapon = WEAPON
	fighter.display_name = "Mestre Dagan"
	fighter.forca = 6
	fighter.vigor = 7
	fighter.esgrima = 45
	fighter.facing_node = model
	add_child(fighter)
	fighter.hit_taken.connect(_on_hit_taken)
	fighter.attack_resolved.connect(_on_attack_resolved)
	fighter.downed.connect(func() -> void: model.set_down(true))
	poser = model.enable_combat(fighter)


## Volta de pé, vida e stamina cheias.
func recover() -> void:
	fighter.reset_full()
	model.set_down(false)
	_react_timer = -1.0
	_last_opponent_state = Fighter.State.READY
	_attack_cooldown = 1.0 + _rng.randf() * 0.6


func say(key: StringName, force: bool = false) -> void:
	if _line_timer > 0.0 and not force:
		return
	var options: Array = LINES.get(key, [])
	if options.is_empty():
		return
	_line_timer = LINE_COOLDOWN
	said.emit(options[_rng.randi() % options.size()])


## Vira o modelo para um ponto (suave).
func face(point: Vector3, delta: float, speed: float = 8.0) -> void:
	var to: Vector3 = point - global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	var want: float = atan2(to.x, to.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, 1.0 - exp(-speed * delta) if delta > 0.0 else 1.0)


## Até onde ele chega antes de rodear: um pouco dentro do alcance da arma.
func keep_max() -> float:
	if fighter.weapon == null:
		return KEEP_MAX
	return minf(KEEP_MAX, fighter.weapon.reach - 0.2)


func _physics_process(delta: float) -> void:
	_line_timer = maxf(_line_timer - delta, 0.0)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var move: Vector3 = Vector3.ZERO
	if active and opponent != null and is_instance_valid(opponent) and not fighter.is_down():
		move = think(delta)
	# O andar fica separado do empurrão, senão o empurrão se soma a cada frame.
	var horizontal: Vector3 = _walk.move_toward(move, delta * 14.0)
	_walk = horizontal
	velocity.x = horizontal.x + fighter.knockback.x
	velocity.z = horizontal.z + fighter.knockback.z
	move_and_slide()
	model.animate(delta, horizontal.length(), is_on_floor())


## Uma decisão da IA. Retorna a velocidade desejada no chão.
func think(delta: float) -> Vector3:
	var me: Vector3 = global_position
	var them: Vector3 = opponent.body().global_position
	face(them, delta)
	var to: Vector3 = Vector3(them.x - me.x, 0.0, them.z - me.z)
	var dist: float = to.length()
	var fwd: Vector3 = to.normalized() if dist > 0.01 else Vector3.FORWARD
	_defend(delta)
	_attack(delta, dist)
	# Distância: chega perto, recua se colado ou cansado, senão rodeia devagar.
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = _rng.randf_range(1.2, 2.6)
		_strafe = -_strafe if _rng.randf() < 0.6 else _strafe
	var tired: bool = fighter.stamina < 25.0
	if tired:
		say(&"tired")
	var speed: float = MOVE_SPEED * (0.3 if fighter.state == Fighter.State.STAGGER else 1.0)
	if dist > keep_max() and not tired:
		return fwd * speed
	if dist < KEEP_MIN or (tired and dist < 2.6):
		return -fwd * speed * 0.8
	return fwd.cross(Vector3.UP) * _strafe * speed * 0.35


func _defend(delta: float) -> void:
	var o: Fighter = opponent
	var threat: bool = o.state == Fighter.State.WINDUP or o.state == Fighter.State.RELEASE
	var new_attack: bool = o.state == Fighter.State.WINDUP and _last_opponent_state != Fighter.State.WINDUP
	_last_opponent_state = o.state
	if new_attack:
		# Golpe novo: decide se leu certo e quando reage.
		var right: int = CombatRules.incoming_side(o.attack_dir)
		if _rng.randf() < READ_CHANCE:
			_planned_block = right
		else:
			var others: Array[int] = [0, 1, 2, 3]
			others.erase(right)
			_planned_block = others[_rng.randi() % others.size()]
		_react_timer = _rng.randf_range(REACT_MIN, REACT_MAX)
	if _react_timer >= 0.0:
		_react_timer -= delta
		if _react_timer < 0.0:
			if fighter.is_blocking():
				fighter.set_block_dir(_planned_block)
			elif fighter.state == Fighter.State.WINDUP or fighter.can_act():
				fighter.start_block(_planned_block)
	if not threat and fighter.is_blocking() and o.state != Fighter.State.RELEASE and fighter.state_time > 0.3:
		fighter.stop_block()


func _attack(delta: float, dist: float) -> void:
	_attack_cooldown -= delta
	var o: Fighter = opponent
	_opponent_block_time = _opponent_block_time + delta if o.is_blocking() else 0.0
	if fighter.state == Fighter.State.WINDUP and fighter.state_time >= _hold_until:
		fighter.release_attack()
	if fighter.state != Fighter.State.READY or _react_timer >= 0.0:
		return
	if fighter.stamina < 30.0 or dist > fighter.weapon.reach - 0.1:
		return
	# Quem só bloqueia leva chute.
	if _opponent_block_time > 1.0 and dist < CombatRules.KICK_REACH and _rng.randf() < 0.7:
		if fighter.kick():
			say(&"turtle")
			_attack_cooldown = 1.0
		return
	if _attack_cooldown > 0.0:
		return
	# Ataca por um lado que o jogador não está guardando.
	var dirs: Array[int] = [0, 1, 2, 3]
	if o.is_blocking():
		for d: int in [0, 1, 2, 3]:
			if CombatRules.incoming_side(d) == o.block_dir:
				dirs.erase(d)
	var dir: int = dirs[_rng.randi() % dirs.size()]
	if fighter.start_attack(dir):
		_hold_until = CombatRules.WINDUP_TIME + _rng.randf_range(0.0, 0.35)
		_attack_cooldown = _rng.randf_range(1.0, 2.2)


func _on_hit_taken(_attacker: Fighter, result: CombatRules.Result, _amount: int, _type: CombatRules.DmgType) -> void:
	match result:
		CombatRules.Result.HIT, CombatRules.Result.GUARD_BROKEN:
			model.play_hit()
			if not fighter.is_down():
				say(&"took_hit")
		CombatRules.Result.PARRIED:
			say(&"parry", true)


func _on_attack_resolved(_target: Fighter, result: CombatRules.Result, _amount: int) -> void:
	if result == CombatRules.Result.HIT:
		say(&"hit_player")
