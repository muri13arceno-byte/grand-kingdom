class_name Player
extends CharacterBody3D
## Personagem jogável (Murilo, ver PlayerModel): anda, corre, agacha e dá um pulo baixo.
## O movimento é relativo à câmera; só o modelo gira, o corpo físico não.
## Combate (M3): a direção do golpe e do bloqueio sai do movimento do mouse
## (ou do analógico direito); clique esquerdo ataca, direito bloqueia, F chuta.

const WALK_SPEED: float = 3.2
const RUN_SPEED: float = 6.5
const CROUCH_SPEED: float = 1.6
const JUMP_VELOCITY: float = 3.6
const GROUND_ACCEL: float = 14.0
const AIR_ACCEL: float = 3.0
const TURN_SPEED: float = 10.0
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.2
## Em guarda anda mais devagar e não corre.
const COMBAT_SPEED: float = 2.4
## Segundos em guarda depois do último golpe (fora de duelo).
const STANCE_LINGER: float = 4.0
## Quanto cada pixel do mouse empurra a mira e quão rápido ela volta ao centro.
const AIM_PER_PIXEL: float = 0.03
const AIM_DECAY: float = 3.5

const FISTS: WeaponData = preload("res://data/weapons/punhos.tres")

signal crouch_changed(crouching: bool)
## Aviso curto para o HUD (atadura, item quebrou, cicatriz).
signal notice(text: String)

var crouching: bool = false
var sprinting: bool = false
## Alvo travado (duelo): a câmera e o corpo olham para ele.
var lock_target: Node3D = null
## Mira de combate (x lado, y cima/baixo como na tela) e última direção escolhida.
var aim: Vector2 = Vector2.ZERO
var aim_dir: int = CombatRules.Dir.RIGHT
## Sem controle (cena, fim de luta).
var frozen: bool = false
## Numa luta sem alvo travado (briga): fica em guarda o tempo todo.
var in_fight: bool = false
## Arma imposta por uma luta (a briga das levas é só com madeira). null = a equipada.
var forced_weapon: WeaponData = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _model: PlayerModel = $Model
@onready var _rig: CameraRig = $CameraRig
@onready var fighter: Fighter = $Fighter

var _poser: CombatPoser
var _stance_timer: float = 0.0
var _walk: Vector3 = Vector3.ZERO
## Inventário em uso (o do GameState; um vazio nas ferramentas sem autoload).
var inventory: Inventory = Inventory.new()


## Velocidade alvo conforme o estado. Agachar tem prioridade sobre correr.
static func target_speed(is_sprinting: bool, is_crouching: bool) -> float:
	if is_crouching:
		return CROUCH_SPEED
	return RUN_SPEED if is_sprinting else WALK_SPEED


## Converte o input (x = lado, y = frente/trás como em Input.get_vector)
## numa direção no mundo, girada pelo yaw da câmera.
static func input_to_world(input: Vector2, camera_yaw: float) -> Vector3:
	var dir: Vector3 = Vector3(input.x, 0.0, input.y)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	return dir.rotated(Vector3.UP, camera_yaw)


func _ready() -> void:
	_model.rotation.y = PI  # começa de costas para a câmera
	fighter.facing_node = _model
	# Sem referência direta ao autoload: a cena também roda em ferramentas (-s).
	var state: Node = get_node_or_null(^"/root/GameState")
	if state != null:
		var attr: Dictionary = state.get(&"attributes")
		var skills: Dictionary = state.get(&"skills")
		fighter.forca = clampi(int(attr.get(&"forca", 5)), 1, 10)
		fighter.vigor = clampi(int(attr.get(&"vigor", 5)), 1, 10)
		fighter.esgrima = clampi(int(skills.get(&"esgrima", 0)), 0, 100)
		fighter.skill_used.connect(func(skill: StringName, xp: float) -> void:
			state.call(&"train_skill", skill, xp)
			# O nível novo vale já no próximo golpe.
			fighter.esgrima = clampi(int(skills.get(&"esgrima", 0)), 0, 100))
		inventory = state.get(&"inventory")
		fighter.wounds = state.get(&"wounds")
		fighter.scarred.connect(func(w: Dictionary) -> void:
			notice.emit(state.call(&"add_scar", w))
			if w.get("part") == &"cabeca":
				_model.apply_sheet(state.get(&"sheet")))
	fighter.regen_health = true
	inventory.changed.connect(apply_gear)
	fighter.gear_worn.connect(_on_gear_worn)
	fighter.wounded.connect(func(w: Dictionary) -> void:
		if w["grave"] or Wounds.is_bleeding(w):
			notice.emit(Wounds.describe(w)))
	fighter.reset_full()
	fighter.display_name = "Você"
	fighter.hit_taken.connect(_on_hit_taken)
	fighter.downed.connect(func() -> void: _model.set_down(true))
	_poser = _model.enable_combat(fighter)
	apply_gear()


## Põe no lutador e no corpo o que está equipado: arma (ou punhos), escudo,
## armadura por parte do corpo, estado das peças e o peso.
func apply_gear() -> void:
	var inv: Inventory = inventory
	var arma: ItemData = inv.equipped_item(&"arma")
	var new_weapon: WeaponData = arma.weapon if arma != null and arma.weapon != null else FISTS
	if forced_weapon != null:
		new_weapon = forced_weapon
	var new_shield: ItemData = inv.equipped_item(&"escudo")
	var gear_changed: bool = new_weapon != fighter.weapon or new_shield != fighter.shield
	fighter.weapon = new_weapon
	fighter.weapon_condition = inv.condition(&"arma") if arma != null and forced_weapon == null else 1.0
	fighter.shield = new_shield
	fighter.shield_broken = new_shield != null and inv.condition(&"escudo") <= 0.0
	var head: ItemData = inv.equipped_item(&"cabeca")
	var body_piece: ItemData = inv.equipped_item(&"corpo")
	var head_armor: Dictionary = head.armor() if head != null and inv.condition(&"cabeca") > 0.0 else {}
	var body_armor: Dictionary = body_piece.armor() if body_piece != null and inv.condition(&"corpo") > 0.0 else {}
	fighter.armor_by_part = {&"cabeca": head_armor, &"tronco": body_armor, &"braco": body_armor, &"perna": {}}
	inv.capacity_kg = Inventory.capacity(fighter.forca)
	fighter.regen_mult = Inventory.regen_mult(inv.worn_weight())
	_model.set_gear(head, body_piece)
	if gear_changed and _poser != null:
		_poser.refresh_gear()


func _on_gear_worn(slot: StringName, amount: float) -> void:
	if slot == &"arma" and forced_weapon != null:
		return  # a espada emprestada do pátio não é sua
	var item: ItemData = inventory.equipped_item(slot)
	if item != null and inventory.wear(slot, amount):
		notice.emit("%s quebrou." % item.display_name)


## Enfaixa a ferida que mais sangra (tecla B). Gasta uma atadura.
func use_bandage() -> bool:
	if inventory.count(&"ataduras") <= 0:
		notice.emit("Sem ataduras.")
		return false
	if not fighter.wounds.bandage():
		notice.emit("Nada sangrando.")
		return false
	inventory.consume(&"ataduras")
	notice.emit("Ferida enfaixada. Restam %d ataduras." % inventory.count(&"ataduras"))
	return true


## Come ou bebe um item de comida (M6): devolve vida (até o limite das feridas) e fôlego.
func eat(uid: int) -> bool:
	var e: Dictionary = inventory.get_entry(uid)
	var item: ItemData = Inventory.item_of(e) if not e.is_empty() else null
	if item == null or item.kind != ItemData.Kind.FOOD:
		return false
	inventory.remove(uid, 1)
	var cap: float = fighter.wounds.health_cap(fighter.max_health)
	fighter.health = minf(maxf(fighter.health, minf(fighter.health + item.food_health, cap)), fighter.max_health)
	fighter.stamina = minf(fighter.stamina + item.food_stamina, fighter.max_stamina)
	fighter.health_changed.emit(fighter.health, fighter.max_health)
	fighter.stamina_changed.emit(fighter.stamina, fighter.max_stamina)
	notice.emit("%s: comeu." % item.display_name if item.price_category() != &"bebida" else "%s: bebeu." % item.display_name)
	return true


func get_model() -> PlayerModel:
	return _model


## Liga/desliga a guarda de duelo travada num alvo (null = solta).
func set_lock_target(target: Node3D) -> void:
	lock_target = target
	_rig.lock_target = target
	if target == null:
		_stance_timer = 0.0


func in_stance() -> bool:
	return lock_target != null or in_fight or _stance_timer > 0.0 or fighter.state != Fighter.State.READY


## Levanta (depois de cair numa luta) com vida e stamina cheias.
func recover() -> void:
	fighter.reset_full()
	_model.set_down(false)


func _on_hit_taken(_attacker: Fighter, result: CombatRules.Result, _amount: int, _type: CombatRules.DmgType) -> void:
	if result == CombatRules.Result.HIT or result == CombatRules.Result.GUARD_BROKEN:
		_model.play_hit()


func get_camera_rig() -> CameraRig:
	return _rig


func set_crouching(value: bool) -> void:
	if value == crouching:
		return
	if not value and not _has_headroom():
		return
	crouching = value
	var capsule: CapsuleShape3D = _shape.shape as CapsuleShape3D
	capsule.height = CROUCH_HEIGHT if crouching else STAND_HEIGHT
	_shape.position.y = capsule.height * 0.5
	_model.set_crouch(crouching)
	crouch_changed.emit(crouching)


func _has_headroom() -> bool:
	var up: Vector3 = Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)
	return not test_move(global_transform, up)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		push_aim((event as InputEventMouseMotion).relative * AIM_PER_PIXEL)
	if frozen:
		return
	if event.is_action_pressed(&"crouch"):
		set_crouching(not crouching)
	elif event.is_action_pressed(&"attack"):
		_combat_action()
		fighter.start_attack(aim_dir)
	elif event.is_action_released(&"attack"):
		fighter.release_attack()
	elif event.is_action_pressed(&"block"):
		_combat_action()
		fighter.start_block(aim_dir)
	elif event.is_action_released(&"block"):
		fighter.stop_block()
	elif event.is_action_pressed(&"kick"):
		_combat_action()
		fighter.kick()
	elif event.is_action_pressed(&"bandage") and fighter.can_act():
		use_bandage()


func _notification(what: int) -> void:
	# Soltar o bloqueio com o jogo pausado não chega aqui: confere ao voltar.
	if what == NOTIFICATION_UNPAUSED and fighter != null and fighter.is_blocking() 			and not Input.is_action_pressed(&"block"):
		fighter.stop_block()


## Soma um movimento à mira e atualiza a direção escolhida.
func push_aim(motion: Vector2) -> void:
	aim = (aim + motion).limit_length(1.5)
	var d: int = CombatRules.dir_from_vector(aim)
	if d >= 0:
		aim_dir = d
		fighter.set_block_dir(d)


func _combat_action() -> void:
	_stance_timer = STANCE_LINGER
	if crouching:
		set_crouching(false)


func _physics_process(delta: float) -> void:
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if frozen or fighter.is_down():
		input = Vector2.ZERO
	# Mira volta devagar ao centro; travado num alvo, o analógico direito também mira.
	aim = aim.lerp(Vector2.ZERO, 1.0 - exp(-AIM_DECAY * delta))
	if lock_target != null:
		var look: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if look.length() > 0.5:
			push_aim(look * 0.6)
	_stance_timer = maxf(_stance_timer - delta, 0.0)
	var stance: bool = in_stance()
	_poser.stance_target = 1.0 if stance else 0.0
	sprinting = Input.is_action_pressed(&"sprint") and input != Vector2.ZERO and not stance and fighter.wounds.can_sprint()
	if sprinting and crouching:
		set_crouching(false)  # correr levanta o personagem

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed(&"jump") and not crouching and not frozen and fighter.can_act():
		velocity.y = JUMP_VELOCITY

	var dir: Vector3 = input_to_world(input, _rig.get_yaw())
	var speed: float = minf(target_speed(sprinting, crouching), COMBAT_SPEED) if stance else target_speed(sprinting, crouching)
	if fighter.state in [Fighter.State.STAGGER, Fighter.State.KICK]:
		speed *= 0.3
	# Perna quebrada deixa lento.
	speed *= fighter.wounds.leg_mult()
	var target: Vector3 = dir * speed
	var accel: float = GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	# O andar fica separado do empurrão, senão o empurrão se soma a cada frame.
	var horizontal: Vector3 = Vector3(_walk.x, 0.0, _walk.z).move_toward(target, accel * delta * RUN_SPEED)
	_walk = horizontal
	velocity.x = horizontal.x + fighter.knockback.x
	velocity.z = horizontal.z + fighter.knockback.z
	move_and_slide()

	# O modelo vira para onde anda; em guarda, para o alvo (ou para onde a câmera olha).
	var flat_speed: float = horizontal.length()
	var want: float = _model.rotation.y
	var turn: bool = flat_speed > 0.2
	if lock_target != null and is_instance_valid(lock_target):
		var to: Vector3 = lock_target.global_position - global_position
		want = atan2(to.x, to.z)
		turn = true
	elif stance:
		want = _rig.get_yaw() + PI
		turn = true
	elif flat_speed > 0.2:
		want = atan2(horizontal.x, horizontal.z)
	if turn and not fighter.is_down():
		_model.rotation.y = lerp_angle(_model.rotation.y, want, 1.0 - exp(-TURN_SPEED * delta))
	_model.animate(delta, flat_speed, is_on_floor())
