class_name NpcFighter
extends CharacterBody3D
## Lutador controlado pela IA (Dagan, recrutas da briga). Luta com a mesma regra
## do jogador (Fighter): lê o golpe armado e bloqueia o lado certo parte das
## vezes, chuta quem fica só bloqueando, recua quando cansa e ataca pelo lado
## que o outro não guarda. Com vários inimigos (briga), escolhe o alvo mais perto
## e evita que muitos ataquem o mesmo de uma vez.
## Fora de combate (active = false) fica parado.

const GROUP: StringName = &"npc_fighters"
const KEEP_MIN: float = 1.25
const KEEP_MAX: float = 1.85
## Quantos podem estar golpeando o mesmo alvo ao mesmo tempo.
const MAX_ATTACKERS: int = 2
const RETARGET_TIME: float = 0.8

## Ficha (corpo e rosto). Defina antes de entrar na árvore.
var sheet: CharacterSheet
var weapon: WeaponData = preload("res://data/weapons/espada_treino.tres")
var shield_item: ItemData = null
var display_name: String = ""
var forca: int = 5
var vigor: int = 5
var esgrima: int = 10
## Capacidade de luta: chance de ler o golpe, tempo de reação (s) e andar (m/s).
var read_chance: float = 0.4
var react_min: float = 0.2
var react_max: float = 0.45
var move_speed: float = 2.0
var attack_wait: Vector2 = Vector2(1.2, 2.6)
## Cor da braçadeira do grupo (briga).
var band: Color = Color(0, 0, 0, 0)
## M9: molde do corpo (soldados iguais copiam o corpo pronto; vazio = monta do zero).
var model_key: String = ""
## M9: elmo e peça do corpo vestidos (só visual; a armadura vale pelo Fighter).
var head_gear: ItemData = null
var body_gear: ItemData = null

var fighter: Fighter
var model: PlayerModel
var poser: CombatPoser
## O alvo atual.
var opponent: Fighter
## Inimigos possíveis (vazio = só `opponent`).
var enemies: Array[Fighter] = []
var active: bool = false:
	set(v):
		active = v
		if poser != null:
			poser.stance_target = 1.0 if v else 0.0
		if not v and fighter != null:
			fighter.stop_block()

var _walk: Vector3 = Vector3.ZERO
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
var _retarget: float = 0.0


func _init() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 4


func _ready() -> void:
	add_to_group(GROUP)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.9
	shape.shape = capsule
	shape.position.y = 0.95
	add_child(shape)
	model = PlayerModel.new()
	model.name = "Model"
	model.sheet = sheet if sheet != null else CharacterOptions.murilo()
	model.armband = band
	model.cache_key = model_key
	model.head_gear = head_gear
	model.body_gear = body_gear
	add_child(model)
	fighter = Fighter.new()
	fighter.name = "Fighter"
	fighter.weapon = weapon
	fighter.shield = shield_item
	fighter.display_name = display_name
	fighter.forca = forca
	fighter.vigor = vigor
	fighter.esgrima = esgrima
	fighter.facing_node = model
	add_child(fighter)
	fighter.hit_taken.connect(_on_hit_taken)
	fighter.attack_resolved.connect(_on_attack_resolved)
	fighter.downed.connect(func() -> void: model.set_down(true))
	poser = model.enable_combat(fighter)


func seed_ai(value: int) -> void:
	_rng.seed = value
	if fighter != null:
		fighter.rng.seed = value * 7 + 1


## Volta de pé, vida e stamina cheias.
func recover(heal_wounds: bool = false) -> void:
	if heal_wounds:
		fighter.wounds.clear()
	fighter.reset_full()
	model.set_down(false)
	_react_timer = -1.0
	_last_opponent_state = Fighter.State.READY
	_attack_cooldown = 1.0 + _rng.randf() * 0.6


## Vira o modelo para um ponto (suave).
func face(point: Vector3, delta: float, speed: float = 8.0) -> void:
	var to: Vector3 = point - global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	var want: float = atan2(to.x, to.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, 1.0 - exp(-speed * delta) if delta > 0.0 else 1.0)


## Até onde chega antes de rodear: um pouco dentro do alcance da arma.
func keep_max() -> float:
	if fighter.weapon == null:
		return KEEP_MAX
	return minf(KEEP_MAX, fighter.weapon.reach - 0.2)


## Liga a lista de inimigos (briga) e o lutador só acerta neles.
func set_enemies(list: Array[Fighter]) -> void:
	enemies = list
	fighter.opponents = list
	opponent = null
	_retarget = 0.0


func _physics_process(delta: float) -> void:
	_tick_lines(delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var move: Vector3 = Vector3.ZERO
	if active and not fighter.is_down():
		_pick_target(delta)
		if opponent != null and is_instance_valid(opponent) and not opponent.is_down():
			move = think(delta)
		elif fighter.is_blocking():
			fighter.stop_block()
	# O andar fica separado do empurrão, senão o empurrão se soma a cada frame.
	var horizontal: Vector3 = _walk.move_toward(move, delta * 14.0)
	_walk = horizontal
	velocity.x = horizontal.x + fighter.knockback.x
	velocity.z = horizontal.z + fighter.knockback.z
	move_and_slide()
	model.animate(delta, horizontal.length(), is_on_floor())


## Briga: o inimigo de pé mais perto, preferindo quem tem menos gente em cima.
func _pick_target(delta: float) -> void:
	if enemies.is_empty():
		return
	_retarget -= delta
	var lost: bool = opponent == null or not is_instance_valid(opponent) or opponent.is_down()
	if not lost and _retarget > 0.0:
		return
	_retarget = RETARGET_TIME
	var best: Fighter = null
	var best_score: float = INF
	for e: Fighter in enemies:
		if not is_instance_valid(e) or e.is_down() or e.body() == null:
			continue
		var d: float = global_position.distance_to(e.body().global_position)
		var crowd: int = attackers_on(e) - (1 if e == opponent else 0)
		var score: float = d + crowd * 2.5 - (1.0 if e == opponent else 0.0)
		if score < best_score:
			best_score = score
			best = e
	if best != opponent:
		opponent = best
		_last_opponent_state = Fighter.State.READY


## Quantos NPCs estão com esse alvo.
func attackers_on(target: Fighter) -> int:
	var n: int = 0
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var npc: NpcFighter = node as NpcFighter
		if npc != null and npc.active and npc.opponent == target and not npc.fighter.is_down():
			n += 1
	return n


## Quantos NPCs estão golpeando esse alvo agora.
func swinging_on(target: Fighter) -> int:
	var n: int = 0
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var npc: NpcFighter = node as NpcFighter
		if npc != null and npc != self and npc.opponent == target and npc.fighter.is_attacking():
			n += 1
	return n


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
		_on_event(&"tired")
	var speed: float = move_speed * (0.3 if fighter.state == Fighter.State.STAGGER else 1.0)
	speed *= fighter.wounds.leg_mult() if fighter.wounds != null else 1.0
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
		if _rng.randf() < read_chance:
			_planned_block = right
		else:
			var others: Array[int] = [0, 1, 2, 3]
			others.erase(right)
			_planned_block = others[_rng.randi() % others.size()]
		_react_timer = _rng.randf_range(react_min, react_max)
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
	# Quem só bloqueia leva chute (ou empurrão de escudo).
	if _opponent_block_time > 1.0 and dist < CombatRules.KICK_REACH and _rng.randf() < 0.7:
		if fighter.kick():
			_on_event(&"turtle")
			_attack_cooldown = 1.0
		return
	if _attack_cooldown > 0.0 or swinging_on(o) >= MAX_ATTACKERS:
		return
	# Ataca por um lado que o outro não está guardando.
	var dirs: Array[int] = [0, 1, 2, 3]
	if o.is_blocking():
		for d: int in [0, 1, 2, 3]:
			if CombatRules.covers(o.block_dir, d, o.has_shield()):
				dirs.erase(d)
		if dirs.is_empty():
			dirs = [0, 1, 2, 3]
	var dir: int = dirs[_rng.randi() % dirs.size()]
	if fighter.start_attack(dir):
		_hold_until = CombatRules.WINDUP_TIME + _rng.randf_range(0.0, 0.35)
		_attack_cooldown = _rng.randf_range(attack_wait.x, attack_wait.y)


## Gancho para falas (o Dagan comenta; recrutas ficam calados).
func _on_event(_key: StringName) -> void:
	pass


func _tick_lines(_delta: float) -> void:
	pass


func _on_hit_taken(_attacker: Fighter, result: CombatRules.Result, _amount: int, _type: CombatRules.DmgType) -> void:
	match result:
		CombatRules.Result.HIT, CombatRules.Result.GUARD_BROKEN:
			model.play_hit()
			if not fighter.is_down():
				_on_event(&"took_hit")
		CombatRules.Result.PARRIED:
			_on_event(&"parry")


func _on_attack_resolved(_target: Fighter, result: CombatRules.Result, _amount: int) -> void:
	if result == CombatRules.Result.HIT:
		_on_event(&"hit_player")
