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
## M7: montou (horse) ou desceu (null).
signal mount_changed(horse: Horse)
## M7: a ponta da lança pegou alguma coisa ({"kind", "accuracy", "speed", ...}).
signal lance_hit(info: Dictionary)

## M7: altura da câmera montado, ponta da lança e argolas/alvos que ela procura.
const RIG_Y: float = 1.5
const RIG_MOUNTED_Y: float = 2.55
const LANCE_TARGETS: StringName = &"lance_targets"
## Ponta da lança abaixada: à frente do quadril, um pouco para a esquerda do cavalo.
const LANCE_REACH: float = 2.75
const LANCE_LEFT: float = 0.32
const LANCE_UP: float = 0.16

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

## M7: cavalo em que está montado (null = a pé), lança abaixada (0..1) e tranco
## de golpe em escudo (segundos sem poder atacar).
var mount: Horse = null
var couch: float = 0.0
var couching: bool = false
var jolt: float = 0.0
var _last_tip: Vector3 = Vector3.ZERO
var _tip_valid: bool = false
var _trampled: Dictionary = {}
var _prev_weapon_uid: int = -1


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
	fighter.downed.connect(func() -> void:
		if mount != null:
			dismount(true)
		_model.set_down(true))
	fighter.jolted.connect(func() -> void:
		jolt = HorseRules.JOLT_TIME
		notice.emit("O golpe bateu no escudo a galope: o braço ficou dormente."))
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
		if mount == null:
			set_crouching(not crouching)
	elif event.is_action_pressed(&"swap_weapon"):
		swap_lance()
	elif event.is_action_pressed(&"block") and mount != null and has_lance():
		start_couch()
	elif event.is_action_released(&"block") and couching:
		stop_couch()
	elif event.is_action_pressed(&"attack") and mount != null:
		if jolt <= 0.0 and couch <= 0.01:
			_stance_timer = STANCE_LINGER
			fighter.start_attack(HorseRules.mounted_dir(aim_dir))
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
	elif event.is_action_pressed(&"kick") and mount == null:
		_combat_action()
		fighter.kick()
	elif event.is_action_pressed(&"bandage") and fighter.can_act():
		use_bandage()


func _notification(what: int) -> void:
	# Soltar o bloqueio com o jogo pausado não chega aqui: confere ao voltar.
	if what == NOTIFICATION_UNPAUSED and fighter != null and not Input.is_action_pressed(&"block"):
		if fighter.is_blocking():
			fighter.stop_block()
		if couching:
			stop_couch()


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
	if mount != null:
		_physics_mounted(delta)
		return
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


# ---------------------------------------------------------------- M7: a cavalo

func is_mounted() -> bool:
	return mount != null


## Arma equipada é lança de cavalaria (e não está quebrada).
func has_lance() -> bool:
	return fighter.weapon != null and fighter.weapon.lance and fighter.weapon_condition > 0.0


func _montaria() -> int:
	var state: Node = get_node_or_null(^"/root/GameState")
	if state == null:
		return 0
	return clampi(int((state.get(&"skills") as Dictionary).get(&"montaria", 0)), 0, 100)


## Sobe no cavalo. false = não deu (já montado, caído, em luta).
func mount_horse(h: Horse) -> bool:
	if h == null or mount != null or h.is_ridden() or fighter.is_down() or frozen \
			or in_fight or lock_target != null:
		return false
	if crouching:
		set_crouching(false)
	fighter.cancel_attack()
	fighter.stop_block()
	mount = h
	h.rider = self
	h.montaria = _montaria()
	_shape.disabled = true
	velocity = Vector3.ZERO
	_walk = Vector3.ZERO
	fighter.reach_bonus = HorseRules.MOUNTED_REACH
	_model.set_riding(true)
	_rig.position.y = RIG_MOUNTED_Y
	_rig.extra_length = 1.6
	global_position = h.global_position
	_model.rotation.y = h.rotation.y
	_tip_valid = false
	mount_changed.emit(h)
	return true


## Desce do cavalo. fall = caiu (dói um pouco e o cavalo para).
## quiet (M8): desce sem cair nem reclamar de espaço (viagem, troca de região).
func dismount(fall: bool = false, quiet: bool = false) -> bool:
	if mount == null:
		return false
	var h: Horse = mount
	var exit: Variant = _find_exit(h)
	if exit == null:
		if not fall and not quiet:
			notice.emit("Sem espaço para descer aqui. Afaste o cavalo da cerca.")
			return false
		# Caindo não dá para escolher: vai para onde o cavalo está e a física empurra.
		exit = h.global_position
	stop_couch()
	couch = 0.0
	h.rider = null
	h.halt()
	mount = null
	fighter.reach_bonus = 0.0
	fighter.mount_velocity = Vector3.ZERO
	_model.set_riding(false)
	if _poser != null:
		_poser.body_drop = 0.0
		_poser.couch = 0.0
	_rig.position.y = RIG_Y
	_rig.extra_length = 0.0
	_shape.disabled = false
	global_position = exit
	if fall and not quiet and not fighter.is_down():
		fighter.health = maxf(fighter.health - 5.0, 1.0)
		fighter.health_changed.emit(fighter.health, fighter.max_health)
		fighter.knockback += h.global_basis.x.normalized() * 2.0
		notice.emit("Você caiu do cavalo.")
	mount_changed.emit(null)
	return true


## Onde descer: lado esquerdo (+X do cavalo), direito, por trás e, se a cerca
## pegar os três, uma volta em torno do cavalo. null = nenhum lugar livre.
func _find_exit(h: Horse) -> Variant:
	var side: Vector3 = h.global_basis.x.normalized()
	var back: Vector3 = -h.global_basis.z.normalized()
	var spots: Array[Vector3] = [h.global_position + side, h.global_position - side, h.global_position + back * 1.9]
	for r: float in [1.5, 2.2]:
		for i: int in 8:
			spots.append(h.global_position + side.rotated(Vector3.UP, TAU * i / 8.0) * r)
	if not is_inside_tree():
		return spots[0]
	var was_disabled: bool = _shape.disabled
	_shape.disabled = false
	var found: Variant = null
	for c: Vector3 in spots:
		# recovery_as_collision: conta também quando o lugar já encosta em algo.
		# Testa um palmo acima do chão para o próprio chão não contar.
		if not test_move(Transform3D(Basis.IDENTITY, c + Vector3.UP * 0.2), Vector3.ZERO, null, 0.001, true):
			found = c
			break
	_shape.disabled = was_disabled
	return found


## Botão direito montado com lança: abaixa a lança para a carga (escolha 3A).
func start_couch() -> void:
	if mount == null or not has_lance() or fighter.stamina < CombatRules.MIN_TO_ACT:
		return
	if absf(mount.speed) < HorseRules.CHARGE_MIN_SPEED:
		notice.emit("A lança só abaixa a galope.")
		return
	fighter.cancel_attack()
	couching = true
	_tip_valid = false


func stop_couch() -> void:
	couching = false


## X: troca entre a lança e a arma de antes (sem abrir o inventário).
func swap_lance() -> bool:
	var current: Dictionary = inventory.equipped_entry(&"arma")
	var cur_item: ItemData = Inventory.item_of(current) if not current.is_empty() else null
	if cur_item != null and cur_item.weapon != null and cur_item.weapon.lance:
		stop_couch()
		if _prev_weapon_uid >= 0 and not inventory.get_entry(_prev_weapon_uid).is_empty():
			inventory.equip(_prev_weapon_uid)
		else:
			inventory.unequip(&"arma")
		notice.emit("Lança de lado.")
		return true
	for e: Dictionary in inventory.entries:
		var item: ItemData = Inventory.item_of(e)
		if item != null and item.weapon != null and item.weapon.lance and Inventory.entry_condition(e) > 0.0:
			_prev_weapon_uid = int(current.get("uid", -1))
			inventory.equip(int(e["uid"]))
			notice.emit("%s na mão." % item.display_name)
			return true
	notice.emit("Sem lança inteira na mochila.")
	return false


## Ponta da lança abaixada, no mundo.
func lance_tip() -> Vector3:
	if mount == null:
		return global_position + Vector3(0, 1.9, 0)
	var f: Vector3 = mount.forward()
	var left: Vector3 = Vector3(f.z, 0.0, -f.x)  # +X do modelo = esquerda
	var side: float = LANCE_LEFT - clampf(aim.x, -1.0, 1.0) * HorseRules.LANCE_AIM_RANGE
	return mount.seat_global() + f * LANCE_REACH + left * side + Vector3.UP * LANCE_UP


func _physics_mounted(delta: float) -> void:
	var h: Horse = mount
	var steer: float = Input.get_axis(&"move_left", &"move_right")
	var back: bool = Input.is_action_pressed(&"move_back")
	var spur: bool = Input.is_action_pressed(&"sprint")
	if frozen or fighter.is_down():
		steer = 0.0
		back = false
		spur = false
	elif Input.is_action_just_pressed(&"move_forward"):
		h.shift(true)
	elif Input.is_action_just_pressed(&"move_back"):
		h.shift(false)
	drive_mounted(delta, steer, back, spur)


## Um passo montado (separado do input para os testes).
func drive_mounted(delta: float, steer: float, back: bool, spur: bool) -> void:
	var h: Horse = mount
	aim = aim.lerp(Vector2.ZERO, 1.0 - exp(-AIM_DECAY * delta * 0.6))
	_stance_timer = maxf(_stance_timer - delta, 0.0)
	jolt = maxf(jolt - delta, 0.0)
	h.montaria = _montaria()
	h.drive(delta, steer, back, spur)
	global_position = h.global_position
	_model.rotation.y = h.rotation.y
	fighter.mount_velocity = h.velocity
	# Sentado na sela: o quadril do modelo vai para o assento.
	var pelvis: Vector3 = _model.basis * _model.pelvis_local()
	var want: Vector3 = (h.seat_global() - global_position) - pelvis
	_model.position = _model.position.lerp(want, 1.0 - exp(-20.0 * delta)) if delta > 0.0 else want
	_poser.body_drop = _model.pelvis_drop()
	_update_couch(delta)
	var stance: bool = in_stance() or has_lance() or couch > 0.0
	_poser.stance_target = 1.0 if stance else 0.0
	_poser.couch = couch
	_poser.lance_target = _model.to_local(lance_tip())
	_trample(h)
	_train_riding(h, delta)
	_model.animate(delta, 0.0, true)


func _update_couch(delta: float) -> void:
	if couching and has_lance():
		couch = minf(couch + delta / HorseRules.COUCH_TIME, 1.0)
		fighter.spend_stamina(HorseRules.COUCH_DRAIN * delta)
		if mount != null and absf(mount.speed) < HorseRules.CHARGE_MIN_SPEED * 0.8:
			couching = false
			notice.emit("Devagar demais: a lança sobe.")
		elif fighter.stamina <= 0.5:
			couching = false
			notice.emit("O braço não aguenta mais a lança abaixada.")
	else:
		couching = couching and has_lance()
		couch = maxf(couch - delta / (HorseRules.COUCH_TIME * 0.6), 0.0)
	# Contato só conta a galope; abaixo disso a ponta não acerta nada.
	if couch < 1.0 or (mount != null and absf(mount.speed) < HorseRules.CHARGE_MIN_SPEED):
		_tip_valid = false
		return
	var tip: Vector3 = lance_tip()
	if _tip_valid:
		check_lance(_last_tip, tip)
	_last_tip = tip
	_tip_valid = true


## A ponta foi de a até b neste quadro: pegou alguém ou algum alvo?
func check_lance(a: Vector3, b: Vector3) -> Dictionary:
	if mount == null:
		return {}
	var speed: float = absf(mount.speed)
	var info: Dictionary = {}
	if is_inside_tree():
		for t: Node in get_tree().get_nodes_in_group(LANCE_TARGETS):
			if t.has_method(&"lance_contact"):
				info = t.call(&"lance_contact", a, b, speed, self)
				if not info.is_empty():
					break
		if info.is_empty():
			info = _lance_fighters(a, b, speed)
	if info.is_empty():
		return {}
	info["speed"] = speed
	if bool(info.get("lift", true)):
		couching = false
		couch = 0.0
		_tip_valid = false
	_after_lance_hit(info)
	lance_hit.emit(info)
	return info


func _lance_fighters(a: Vector3, b: Vector3, speed: float) -> Dictionary:
	for f: Node in get_tree().get_nodes_in_group(Fighter.GROUP):
		var other: Fighter = f as Fighter
		if other == null or other == fighter or other.is_down() or other.body() == null \
				or fighter.is_ally(other):
			continue
		var at: Vector3 = other.body().global_position
		var d: float = _seg_dist_xz(at, a, b)
		if d > 0.45:
			continue
		var acc: float = 1.0 - d / 0.45
		var dmg: float = HorseRules.charge_damage(speed, acc, fighter.forca, _montaria())
		var charge: bool = HorseRules.is_charge(speed)
		var res: CombatRules.Result = other.receive_charge(fighter, dmg, charge)
		return {"kind": "lutador", "target": other, "accuracy": acc, "result": res, "charge": charge,
			"amount": other.last_hit_amount}
	return {}


static func _seg_dist_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2: Vector2 = Vector2(p.x, p.z)
	var a2: Vector2 = Vector2(a.x, a.z)
	var b2: Vector2 = Vector2(b.x, b.z)
	var ab: Vector2 = b2 - a2
	var t: float = 0.0 if ab.length_squared() < 0.000001 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


## Depois de um acerto: a lança pode quebrar (carga forte) e a Montaria sobe.
func _after_lance_hit(info: Dictionary) -> void:
	var state: Node = get_node_or_null(^"/root/GameState")
	if state != null:
		state.call(&"train_skill", &"montaria", 1.5 if info.get("kind") != "argola" else 1.0)
	if not bool(info.get("solid", info.get("kind") == "lutador" or info.get("kind") == "quintana")):
		return
	var speed: float = float(info.get("speed", 0.0))
	var chance: float = HorseRules.break_chance(speed, float(info.get("accuracy", 0.0)))
	var roll: float = float(info["roll"]) if info.has("roll") else fighter.rng.randf()
	if roll < chance:
		var item: ItemData = inventory.equipped_item(&"arma")
		var e: Dictionary = inventory.equipped_entry(&"arma")
		if not e.is_empty():
			e["dur"] = 0.0
			inventory.changed.emit()
		info["broke"] = true
		notice.emit("CRAC! %s partiu no meio." % (item.display_name if item != null else "A lança"))
		if state != null:
			state.call(&"set_flag", &"lanca_quebrada", true)


## Atropelar: a partir do trote, quem está bem na frente do cavalo cai.
func _trample(h: Horse) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	if absf(h.speed) < HorseRules.TRAMPLE_SPEED or not is_inside_tree():
		return
	var f: Vector3 = h.forward()
	for n: Node in get_tree().get_nodes_in_group(Fighter.GROUP):
		var other: Fighter = n as Fighter
		if other == null or other == fighter or other.is_down() or other.body() == null \
				or fighter.is_ally(other):
			continue
		var to: Vector3 = other.body().global_position - h.global_position
		to.y = 0.0
		var ahead: float = to.dot(f)
		if ahead < 0.4 or ahead > 1.6 or absf(to.cross(f).y) > 0.6:
			continue
		if now - float(_trampled.get(other.get_instance_id(), -9.0)) < 1.2:
			continue
		_trampled[other.get_instance_id()] = now
		other.receive_trample(fighter, absf(h.speed))


## Montaria sobe devagar andando a cavalo (mais no galope).
func _train_riding(h: Horse, delta: float) -> void:
	if absf(h.speed) < 1.0:
		return
	var state: Node = get_node_or_null(^"/root/GameState")
	if state == null:
		return
	var rate: float = 0.03 if h.gait <= HorseRules.Gait.TROT else 0.06
	state.call(&"train_skill", &"montaria", rate * delta)
