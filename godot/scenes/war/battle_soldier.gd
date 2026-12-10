class_name BattleSoldier
extends NpcFighter
## Soldado da batalha (M9). Luta com a mesma regra de todo mundo (Fighter e a
## IA do NpcFighter), mas não pensa sozinho para onde ir: o esquadrão (Squad)
## decide, e ele só procura o seu lugar na formação ou o inimigo mais perto
## que o esquadrão deixou pegar. Quem manda o passo é a Battle (um laço só para
## todos, sem física por soldado).
## Nível de detalhe (LOD) pela distância da câmera (WarRules.lod_tier):
##   perto: animação todo quadro, sombra de verdade, braço por IK, contorno;
##   meio: animação a cada 3 quadros, sem sombra (fica a sombra redonda);
##   longe: animação a cada 8 quadros, pensa a cada 4, sem IK nem arma na mão.
## (o contorno some com a distância no próprio shader do contorno.)

const BLOB_SIZE: float = 0.95
const LEASH: float = 9.0
const DEFEND_RADIUS: float = 5.5
const ENGAGED_RADIUS: float = 16.0
const MELEE_NEAR: float = 6.0
const TARGET_TIME: float = 0.7

static var _blob_mesh: PlaneMesh = null
static var _blob_mat: StandardMaterial3D = null

var battle: Node = null
var squad: Squad = null
var side: int = 0
var kind: int = WarRules.Kind.INFANTARIA
## Nome do homem da sua lança ("" = da Companhia ou inimigo).
var troop_name: String = ""
var archer: bool = false
var arco: int = 30
var tier: int = 0
## Espalha quem pensa em qual quadro.
var lod_frame: int = 0
var fled: bool = false
var on_wall: bool = false
var kills: int = 0
var last_attacker: Fighter = null
## Nível de detalhe só pela distância (antes do limite de perto).
var dist_tier: int = 0
## Cerco: subindo a escada (0..1) e para onde.
var climb: float = -1.0
var climb_from: Vector3 = Vector3.ZERO
var climb_to: Vector3 = Vector3.ZERO
var climb_mid: Vector3 = Vector3.ZERO
var shooting: bool = false
## Lugar fixo (defensor da muralha).
var post: Vector3 = Vector3.ZERO

var _vel: Vector3 = Vector3.ZERO
var _push: Vector3 = Vector3.ZERO
var _pos: Vector3 = Vector3.ZERO
var _pos_valid: bool = false
## Lugar na formação (a Battle conta uma vez por quadro: índice entre os de pé).
var slot_index: int = 0
var slot_count: int = 1
var _anim_acc: float = 0.0
var _think_acc: float = 0.0
var _target_timer: float = 0.0
var _shot_timer: float = 2.0
var _blob: MeshInstance3D
var _bow: Node3D
var _weapon: Node3D = null
var _tier_applied: int = -1


func _ready() -> void:
	super._ready()
	set_physics_process(false)
	collision_mask = 0
	model.set_manual_animation(true)
	_shot_timer = _rng.randf_range(0.5, WarRules.SHOT_TIME.y)
	_make_blob()
	if archer:
		_make_bow()
	# Quem feriu de verdade por último (golpe aparado não conta): se ele
	# sangrar até cair, a baixa é de quem abriu a ferida.
	fighter.hit_taken.connect(func(attacker: Fighter, _r: CombatRules.Result, amount: int, _t: CombatRules.DmgType) -> void:
		if attacker != null and amount > 0:
			last_attacker = attacker)
	apply_tier(0)


func is_fighting() -> bool:
	return not fled and fighter != null and not fighter.is_down()


# ---------------------------------------------------------------- LOD

func apply_tier(t: int) -> void:
	tier = t
	if _tier_applied == t:
		return
	_tier_applied = t
	model.set_real_shadow(WarRules.real_shadow(t))
	if _blob != null:
		_blob.visible = not WarRules.real_shadow(t) and not fled
	var ik_on: bool = t == 0
	if poser != null:
		poser.process_mode = Node.PROCESS_MODE_INHERIT if ik_on else Node.PROCESS_MODE_DISABLED
	_sync_weapon()
	if _bow != null:
		_bow.visible = t != 2
	if model.skeleton != null:
		for m: Node in model.skeleton.get_children():
			if m is SkeletonModifier3D and not m is RidePose:
				(m as SkeletonModifier3D).active = ik_on


## Arma à vista no meio e longe: longe some; no meio segue a regra do poser
## (em guarda e de pé). Perto, o próprio poser cuida dela. Chamado ao trocar de
## nível e a cada quadro de animação, para seguir guarda e queda sem trocar de nível.
func _sync_weapon() -> void:
	if tier == 0 or poser == null:
		return
	if _weapon == null:
		_weapon = poser.find_child("Weapon", true, false) as Node3D
		if _weapon == null:
			return
	_weapon.visible = tier == 1 and poser.stance_target > 0.5 and not fighter.is_down()


func _make_blob() -> void:
	if _blob_mesh == null:
		_blob_mesh = PlaneMesh.new()
		_blob_mesh.size = Vector2(BLOB_SIZE, BLOB_SIZE)
		var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y: int in 32:
			for x: int in 32:
				var d: float = Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(0.12, 0.08, 0.12, clampf(1.0 - d, 0.0, 1.0) * 0.55))
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.albedo_texture = ImageTexture.create_from_image(img)
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_blob = MeshInstance3D.new()
	_blob.name = "Blob"
	_blob.mesh = _blob_mesh
	_blob.material_override = _blob_mat
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.position = Vector3(0, 0.03, 0)
	add_child(_blob)


## Arco de teixo na mão esquerda (feito por código): arco curvo e corda.
func _make_bow() -> void:
	if model.skeleton == null:
		return
	var att: BoneAttachment3D = BoneAttachment3D.new()
	att.name = "BowHand"
	att.bone_name = "hand_l"
	model.skeleton.add_child(att)
	_bow = Node3D.new()
	_bow.name = "Bow"
	att.add_child(_bow)
	var wood: Color = Color("#7A4E2A")
	for k: int in 7:
		var a: float = lerpf(-0.9, 0.9, k / 6.0)
		var seg: MeshInstance3D = MeshInstance3D.new()
		var c: CylinderMesh = CylinderMesh.new()
		c.top_radius = 0.012
		c.bottom_radius = 0.016
		c.height = 0.2
		c.radial_segments = 6
		c.rings = 1
		seg.mesh = c
		seg.material_override = PlayerModel.material(wood, Palette.SHADOW_TINT, 0.2)
		seg.position = Vector3(0.0, sin(a) * 0.6, -cos(a) * 0.14 + 0.1)
		seg.rotation = Vector3(-a, 0, 0)
		_bow.add_child(seg)
	var string: MeshInstance3D = MeshInstance3D.new()
	var s: CylinderMesh = CylinderMesh.new()
	s.top_radius = 0.003
	s.bottom_radius = 0.003
	s.height = 1.12
	s.radial_segments = 4
	s.rings = 1
	string.mesh = s
	string.material_override = PlayerModel.material(Color("#E8DFC8"))
	string.position = Vector3(0, 0, 0.09)
	_bow.add_child(string)
	_bow.rotation = Vector3(0, 0, PI * 0.5)


# ---------------------------------------------------------------- passo

## Um passo (chamado pela Battle a cada quadro de física).
func step(delta: float, frame: int) -> void:
	_anim_acc += delta
	_think_acc += delta
	var think_now: bool = (frame + lod_frame) % WarRules.think_every(tier) == 0
	if fled:
		return
	if fighter.is_down():
		_vel = Vector3.ZERO
		_push = Vector3.ZERO
		shooting = false
		model.set_aim(false)
	elif climb >= 0.0:
		_tick_climb(delta)
	elif squad != null and squad.is_routed:
		_flee(delta)
	elif think_now or (opponent != null and (frame + lod_frame) % maxi(WarRules.think_every(tier) / 2, 1) == 0):
		_vel = _decide(_think_acc)
		_think_acc = 0.0
	var push: Vector3 = _push
	if battle != null and is_fighting() and climb < 0.0 and (tier == 0 or (frame + lod_frame) % 2 == 0):
		push = battle.separation(self)
		_push = push
	var move: Vector3 = _vel + Vector3(fighter.knockback.x, 0.0, fighter.knockback.z) + push
	var anim_now: bool = (frame + lod_frame) % WarRules.anim_every(tier) == 0
	if anim_now:
		_sync_weapon()
	if climb < 0.0:
		# Longe, o nó só é movido junto com a animação (mexer no nó move os
		# ~30 filhos dele; a posição de verdade anda todo quadro em _pos).
		if not _pos_valid:
			_pos = global_position
			_pos_valid = true
		_pos += move * delta
		if battle != null:
			_pos = battle.constrain(self, _pos)
		if anim_now or tier == 0:
			global_position = _pos
	else:
		_pos_valid = false
	if anim_now:
		model.animate(_anim_acc, Vector2(_vel.x, _vel.z).length(), true)
		model.advance_animation(_anim_acc)
		_anim_acc = 0.0


## Decide o que fazer agora. Retorna a velocidade desejada no chão.
func _decide(dt: float) -> Vector3:
	_target_timer -= dt
	var slot: Vector3 = battle.slot_of(self) if battle != null else global_position
	var from_slot: float = Vector2(global_position.x - slot.x, global_position.z - slot.z).length()
	var lost: bool = opponent == null or not is_instance_valid(opponent) or opponent.is_down()
	var dropped: bool = opponent != null and lost
	if (dropped or _target_timer <= 0.0) and (battle == null or battle.enemy_close(self)):
		_target_timer = TARGET_TIME
		var radius: float = ENGAGED_RADIUS if (squad != null and squad.engaged) or (on_wall and side == 0) else DEFEND_RADIUS
		if archer and not lost:
			radius = MELEE_NEAR
		var found: Fighter = battle.pick_enemy(self, radius) if battle != null else null
		if found != opponent:
			opponent = found
			_last_opponent_state = Fighter.State.READY
	# Muito longe do lugar sem o esquadrão carregar: volta para a formação.
	if opponent != null and squad != null and not squad.engaged and from_slot > LEASH and not (on_wall and side == 0):
		opponent = null
	if opponent != null and is_instance_valid(opponent) and not opponent.is_down():
		if archer and shooting:
			_stop_shooting()
		if not active:
			active = true
		return think(dt)
	if active:
		active = false
	if archer and _archer_tick(dt):
		return Vector3.ZERO
	return _to_slot(slot, from_slot)


func _to_slot(slot: Vector3, dist: float) -> Vector3:
	var facing_dir: Vector3 = squad.facing if squad != null else Vector3.FORWARD
	if dist < 0.3:
		face(global_position + facing_dir, 0.1)
		return Vector3.ZERO
	var to: Vector3 = Vector3(slot.x - global_position.x, 0.0, slot.z - global_position.z)
	var base: float = WarRules.march_speed(squad.formation if squad != null else 0, kind,
			squad != null and squad.order == WarRules.Order.CARREGAR)
	var speed: float = minf(maxf(base * WarRules.CATCH_UP, 1.2), dist * 2.0)
	if dist > 6.0:
		speed = maxf(speed, WarRules.RUN_SPEED)
	speed *= fighter.wounds.leg_mult() if fighter.wounds != null else 1.0
	face(global_position + (to if dist > 1.0 else facing_dir), 0.12)
	return to.normalized() * speed


## Arqueiro: no lugar, mira no esquadrão alvo e solta a flecha. true = atirando.
func _archer_tick(dt: float) -> bool:
	if squad == null or not squad.fire_at_will or squad.target == null or squad.target.is_out():
		_stop_shooting()
		return false
	var aim_at: Node3D = battle.archer_target(self) if battle != null else null
	if aim_at == null:
		_stop_shooting()
		return false
	var d: float = global_position.distance_to(aim_at.global_position)
	if d < WarRules.BOW_MIN_RANGE or d > WarRules.BOW_RANGE:
		_stop_shooting()
		return false
	var slot: Vector3 = battle.slot_of(self)
	if Vector2(global_position.x - slot.x, global_position.z - slot.z).length() > 1.5 and not on_wall:
		_stop_shooting()
		return false
	shooting = true
	model.set_aim(true)
	face(aim_at.global_position, 0.2)
	_shot_timer -= dt
	if _shot_timer <= 0.0:
		_shot_timer = _rng.randf_range(WarRules.SHOT_TIME.x, WarRules.SHOT_TIME.y)
		battle.shoot(self, aim_at)
	return true


func _stop_shooting() -> void:
	if shooting:
		shooting = false
		model.set_aim(false)


## Fugindo: corre para longe do inimigo; longe o bastante, sai do campo.
func _flee(_delta: float) -> void:
	_stop_shooting()
	if active:
		active = false
	var away: Vector3 = battle.flee_dir(self) if battle != null else Vector3.BACK
	_vel = away * WarRules.RUN_SPEED * 1.1
	face(global_position + away, 0.15)
	if battle != null and battle.left_field(self):
		leave_field()


func leave_field() -> void:
	fled = true
	if battle != null and battle.player != null:
		battle.player.fighter.opponents.erase(fighter)  # some da mira do jogador
	visible = false
	opponent = null
	active = false
	if _blob != null:
		_blob.visible = false
	var shape: CollisionShape3D = get_node_or_null(^"CollisionShape3D")
	for c: Node in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
	if shape != null:
		shape.disabled = true


## Parte da subida gasta nos degraus; o resto é o passo do alto da escada
## para o adarve.
const CLIMB_RAIL_PART: float = 0.85


## Escada: sobe pelos degraus do pé até `mid` (alto da escada) e passa para
## `to` (o adarve). Sem `mid`, vai reto.
func start_climb(from: Vector3, to: Vector3, mid: Vector3 = Vector3.INF) -> void:
	climb = 0.0
	climb_from = from
	climb_to = to
	climb_mid = mid if mid != Vector3.INF else from.lerp(to, CLIMB_RAIL_PART)
	opponent = null
	active = false


func _tick_climb(delta: float) -> void:
	climb = minf(climb + delta / WarRules.LADDER_CLIMB_TIME, 1.0)
	if climb < CLIMB_RAIL_PART:
		global_position = climb_from.lerp(climb_mid, climb / CLIMB_RAIL_PART)
	else:
		global_position = climb_mid.lerp(climb_to, (climb - CLIMB_RAIL_PART) / (1.0 - CLIMB_RAIL_PART))
	_vel = Vector3(0, 0.6, 0)
	if climb >= 1.0:
		climb = -1.0
		on_wall = true
		_vel = Vector3.ZERO


# ---------------------------------------------------------------- briga

## Quantos estão golpeando esse alvo (a Battle conta uma vez por quadro).
func swinging_on(target: Fighter) -> int:
	return battle.swinging_count(target, self) if battle != null else 0


func attackers_on(target: Fighter) -> int:
	return battle.attacker_count(target) if battle != null else 0
