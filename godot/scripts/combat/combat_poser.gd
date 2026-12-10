class_name CombatPoser
extends Node3D
## Pose de combate por cima das animações: o braço direito segue a arma por IK
## (TwoBoneIK3D), o tronco gira para armar e soltar, e a perna direita chuta.
## A arma (malha feita por código) fica no alvo da mão; as poses são posições da
## mão e direções da lâmina no espaço do modelo (olha para +Z, +X = esquerda do
## personagem, medidas para 1,80 m e escaladas pela altura).
## Lê o estado do Fighter a cada quadro; não muda regra nenhuma.

const D := CombatRules.Dir

## Mão em guarda: lâmina para frente e para cima.
const GUARD: Array = [Vector3(-0.2, 1.08, 0.36), Vector3(0.12, 0.75, 0.65)]
## Armar (atrás) e fim do golpe para cada direção: [mão, lâmina].
const WINDUP: Dictionary = {
	D.RIGHT: [Vector3(-0.5, 1.42, -0.02), Vector3(-0.55, 0.55, -0.6)],
	D.LEFT: [Vector3(0.28, 1.45, 0.12), Vector3(0.6, 0.55, -0.55)],
	D.UP: [Vector3(-0.14, 1.78, -0.02), Vector3(0.0, 0.45, -0.9)],
	D.DOWN: [Vector3(-0.3, 1.1, -0.12), Vector3(0.0, 0.1, 1.0)],
}
const STRIKE: Dictionary = {
	D.RIGHT: [Vector3(0.28, 1.12, 0.5), Vector3(0.85, 0.05, 0.5)],
	D.LEFT: [Vector3(-0.42, 1.02, 0.46), Vector3(-0.85, -0.05, 0.5)],
	D.UP: [Vector3(-0.06, 0.98, 0.58), Vector3(0.0, -0.35, 1.0)],
	D.DOWN: [Vector3(-0.06, 1.2, 0.78), Vector3(0.0, 0.02, 1.0)],
}
## Bloqueio pelo lado de onde o golpe chega (visto por quem defende).
const BLOCK: Dictionary = {
	D.RIGHT: [Vector3(-0.38, 1.25, 0.38), Vector3(-0.1, 1.0, 0.15)],
	D.LEFT: [Vector3(0.16, 1.25, 0.42), Vector3(0.1, 1.0, 0.15)],
	D.UP: [Vector3(-0.3, 1.62, 0.36), Vector3(1.0, 0.12, 0.1)],
	D.DOWN: [Vector3(-0.12, 1.0, 0.48), Vector3(0.35, -0.75, 0.45)],
}
## Giro do tronco [yaw, pitch] ao armar e no fim do golpe.
const TWIST_WINDUP: Dictionary = {D.RIGHT: Vector2(-0.6, 0.0), D.LEFT: Vector2(0.45, 0.0), D.UP: Vector2(-0.15, -0.25), D.DOWN: Vector2(-0.4, 0.0)}
const TWIST_STRIKE: Dictionary = {D.RIGHT: Vector2(0.45, 0.12), D.LEFT: Vector2(-0.5, 0.12), D.UP: Vector2(0.05, 0.4), D.DOWN: Vector2(0.15, 0.3)}

const ELBOW_POLE: Vector3 = Vector3(-0.75, 0.8, -0.4)
## Escudo na mão esquerda (M4): guarda, bloqueio por lado e empurrão.
## (posição da mão; o escudo fica uns 20 cm à frente dela).
const SHIELD_GUARD: Vector3 = Vector3(0.26, 1.08, 0.24)
const SHIELD_BLOCK: Dictionary = {
	D.LEFT: Vector3(0.32, 1.22, 0.3),
	D.RIGHT: Vector3(-0.08, 1.22, 0.34),
	D.UP: Vector3(0.12, 1.5, 0.28),
	D.DOWN: Vector3(0.14, 0.88, 0.34),
}
const SHIELD_BASH: Vector3 = Vector3(0.12, 1.18, 0.6)
const ELBOW_POLE_L: Vector3 = Vector3(0.75, 0.8, -0.4)
const FOOT_REST: Vector3 = Vector3(-0.12, 0.08, 0.05)
const FOOT_KICK: Vector3 = Vector3(-0.08, 0.72, 0.78)
const KNEE_POLE: Vector3 = Vector3(-0.15, 0.6, 1.2)

var fighter: Fighter
## M7, a cavalo: quanto o quadril desceu (sentado; as mãos descem junto),
## quanto a lança está abaixada (0..1) e para onde a ponta aponta (espaço do modelo).
var body_drop: float = 0.0
var couch: float = 0.0
var lance_target: Vector3 = Vector3(0.3, 1.0, 3.0)
## 0 = fora de combate (braço da animação, arma escondida), 1 = em guarda.
var stance_target: float = 0.0
var stance: float = 0.0

var _model: PlayerModel
var _scale: float = 1.0
var _hand: Node3D
var _elbow: Node3D
var _foot: Node3D
var _knee: Node3D
var _weapon: Node3D
var _arm_ik: TwoBoneIK3D
var _leg_ik: TwoBoneIK3D
var _twist: SpineTwist
var _hand_pos: Vector3 = GUARD[0]
var _blade: Vector3 = GUARD[1]
var _twist_now: Vector2 = Vector2.ZERO
var _shake: float = 0.0
var _hand_l: Node3D
var _elbow_l: Node3D
var _shield: Node3D
var _arm_l_ik: TwoBoneIK3D
var _shield_pos: Vector3 = SHIELD_GUARD


func setup(model: PlayerModel, f: Fighter) -> void:
	_model = model
	fighter = f
	name = "CombatPoser"
	_scale = CharacterOptions.height_m(model.sheet) / 1.8
	_hand = _marker("HandTarget")
	_elbow = _marker("ElbowPole")
	_foot = _marker("FootTarget")
	_knee = _marker("KneePole")
	_hand_l = _marker("ShieldHandTarget")
	_elbow_l = _marker("ShieldElbowPole")
	_elbow.position = ELBOW_POLE * _scale
	_elbow_l.position = ELBOW_POLE_L * _scale
	_knee.position = KNEE_POLE * _scale
	_build_weapon()
	_build_shield()
	_attach_modifiers()
	model.rebuilt.connect(_attach_modifiers)
	_apply(0.0)


func _marker(n: String) -> Node3D:
	var m: Node3D = Node3D.new()
	m.name = n
	add_child(m)
	return m


func _attach_modifiers() -> void:
	var skel: Skeleton3D = _model.skeleton
	if skel == null:
		return
	_twist = SpineTwist.new()
	_twist.name = "SpineTwist"
	_twist.model = _model
	skel.add_child(_twist)
	_arm_ik = _ik(skel, "ArmIK", "upperarm_r", "lowerarm_r", "hand_r", _hand, _elbow)
	_leg_ik = _ik(skel, "LegIK", "thigh_r", "calf_r", "foot_r", _foot, _knee)
	_arm_l_ik = _ik(skel, "ShieldArmIK", "upperarm_l", "lowerarm_l", "hand_l", _hand_l, _elbow_l)


func _ik(skel: Skeleton3D, n: String, root: String, mid: String, end: String,
		target: Node3D, pole: Node3D) -> TwoBoneIK3D:
	var ik: TwoBoneIK3D = TwoBoneIK3D.new()
	ik.name = n
	skel.add_child(ik)
	ik.set_setting_count(1)
	ik.set_root_bone_name(0, root)
	ik.set_middle_bone_name(0, mid)
	ik.set_end_bone_name(0, end)
	ik.set_target_node(0, ik.get_path_to(target))
	ik.set_pole_node(0, ik.get_path_to(pole))
	ik.influence = 0.0
	return ik


## Troca arma e escudo (equipamento mudou).
func refresh_gear() -> void:
	if _weapon != null:
		_weapon.free()
	if _shield != null:
		_shield.free()
	_build_weapon()
	_build_shield()


const LANCE_GUARD: Array = [Vector3(-0.24, 1.06, 0.22), Vector3(0.0, 1.0, 0.16)]
const LANCE_COUCH_HAND: Vector3 = Vector3(-0.2, 1.0, 0.02)


func _build_weapon() -> void:
	_weapon = Node3D.new()
	_weapon.name = "Weapon"
	_hand.add_child(_weapon)
	var w: WeaponData = fighter.weapon
	if w != null and w.lance:
		_build_lance(w)
		return
	# Punhos: nada na mão.
	if w != null and w.blade_length <= 0.0:
		return
	var length: float = w.blade_length if w != null else 0.8
	var blade_c: Color = w.blade_color if w != null else Color("#C9CED6")
	var grip_c: Color = w.grip_color if w != null else Palette.TIMBER
	var metal: float = 0.9 if w != null and w.swing_type == CombatRules.DmgType.CUT else 0.05
	_part(Vector3(0.035, 0.16, 0.035), Vector3(0, 0.0, 0), grip_c, 0.0)          # cabo
	_part(Vector3(0.05, 0.05, 0.05), Vector3(0, -0.1, 0), grip_c.darkened(0.2), 0.0)  # pomo
	_part(Vector3(0.2, 0.035, 0.05), Vector3(0, 0.09, 0), grip_c.darkened(0.1), 0.0)  # guarda
	_part(Vector3(0.055, length, 0.016), Vector3(0, 0.1 + length * 0.5, 0), blade_c, metal)  # lâmina
	_weapon.scale = Vector3.ONE * _scale


## Lança de cavalaria (M7): haste de freixo com faixas azuis de Valdória,
## empunhadura de couro, copo de ferro protegendo a mão e ponta rombuda.
func _build_lance(w: WeaponData) -> void:
	var length: float = w.blade_length
	var back: float = 0.7
	var shaft: CylinderMesh = HorseModel.cylinder(0.022, 0.036, length, 12)
	_mesh_part(shaft, Vector3(0, length * 0.5 - back, 0), w.blade_color, 0.0)
	var grip: CylinderMesh = HorseModel.cylinder(0.04, 0.04, 0.26, 12)
	_mesh_part(grip, Vector3(0, -0.02, 0), w.grip_color, 0.0)
	for i: int in 3:
		var band: CylinderMesh = HorseModel.cylinder(0.034 - i * 0.003, 0.035 - i * 0.003, 0.14, 12)
		_mesh_part(band, Vector3(0, 0.55 + i * 0.6, 0), Palette.VALDORIA_BLUE, 0.0)
	var vamplate: CylinderMesh = HorseModel.cylinder(0.035, 0.12, 0.18, 18)
	_mesh_part(vamplate, Vector3(0, 0.2, 0), Color("#A9AFB8"), 0.7)
	var tip: CylinderMesh = HorseModel.cylinder(0.0, 0.03, 0.16, 10)
	_mesh_part(tip, Vector3(0, length - back + 0.08, 0), Color("#C9CED6"), 0.8)
	_weapon.scale = Vector3.ONE * _scale


func _mesh_part(mesh: Mesh, pos: Vector3, color: Color, spec: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = PlayerModel.material(color, Palette.SHADOW_TINT, spec)
	mi.position = pos
	_weapon.add_child(mi)


func _part(size: Vector3, pos: Vector3, color: Color, spec: float, parent: Node3D = null) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = PlayerModel.material(color, Palette.SHADOW_TINT, spec)
	mi.position = pos
	(parent if parent != null else _weapon).add_child(mi)


## Escudo redondo feito por código: tábuas, aro e bossa de ferro. Fica na frente
## da mão esquerda, com a face para +Z (para frente do personagem).
func _build_shield() -> void:
	_shield = Node3D.new()
	_shield.name = "Shield"
	_hand_l.add_child(_shield)
	var item: ItemData = fighter.shield
	if item == null:
		return
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.3
	disc.bottom_radius = 0.3
	disc.height = 0.035
	disc.radial_segments = 28
	_shield_piece(disc, Vector3(0, 0, 0.22), item.color, 0.05)
	var rim: TorusMesh = TorusMesh.new()
	rim.inner_radius = 0.285
	rim.outer_radius = 0.315
	rim.rings = 28
	_shield_piece(rim, Vector3(0, 0, 0.22), item.trim_color, 0.6)
	var boss: SphereMesh = SphereMesh.new()
	boss.radius = 0.07
	boss.height = 0.07
	boss.is_hemisphere = true
	_shield_piece(boss, Vector3(0, 0, 0.24), item.trim_color.lightened(0.1), 0.9)
	# Tábuas: duas faixas escuras atravessadas.
	for x: float in [-0.1, 0.1]:
		_part(Vector3(0.012, 0.56, 0.006), Vector3(x, 0, 0.24), item.color.darkened(0.2), 0.0, _shield)
	_shield.scale = Vector3.ONE * _scale


func _shield_piece(mesh: Mesh, pos: Vector3, color: Color, spec: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = PlayerModel.material(color, Palette.SHADOW_TINT, spec)
	mi.position = pos
	mi.rotation.x = PI * 0.5  # eixo do disco para frente
	_shield.add_child(mi)


func _process(delta: float) -> void:
	_apply(delta)


## Pose desejada para o estado atual do lutador: [mão, lâmina, giro do tronco].
func desired_pose() -> Array:
	var f: Fighter = fighter
	var t: float = f.phase_progress()
	var e: float = t * t * (3.0 - 2.0 * t)
	# Lança: em pé na mão, ou abaixada debaixo do braço apontando o alvo.
	if f.weapon != null and f.weapon.lance and f.state in [Fighter.State.READY, Fighter.State.BLOCK]:
		var dir: Vector3 = (lance_target - (LANCE_COUCH_HAND * _scale + Vector3(0, body_drop, 0))).normalized()
		var c: float = couch * couch * (3.0 - 2.0 * couch)
		return [(LANCE_GUARD[0] as Vector3).lerp(LANCE_COUCH_HAND, c),
				_slerp((LANCE_GUARD[1] as Vector3).normalized(), dir, c), Vector2(0.0, 0.1 * c)]
	match f.state:
		Fighter.State.WINDUP:
			var w: Array = WINDUP[f.attack_dir]
			return [(GUARD[0] as Vector3).lerp(w[0], e), _slerp(GUARD[1], (w[1] as Vector3).normalized(), e),
					Vector2.ZERO.lerp(TWIST_WINDUP[f.attack_dir], e)]
		Fighter.State.RELEASE:
			var w: Array = WINDUP[f.attack_dir]
			var s: Array = STRIKE[f.attack_dir]
			var r: float = 1.0 - pow(1.0 - t, 3.0)
			return [(w[0] as Vector3).lerp(s[0], r), _slerp((w[1] as Vector3).normalized(), (s[1] as Vector3).normalized(), r),
					(TWIST_WINDUP[f.attack_dir] as Vector2).lerp(TWIST_STRIKE[f.attack_dir], r)]
		Fighter.State.RECOVER:
			var s: Array = STRIKE[f.attack_dir]
			return [(s[0] as Vector3).lerp(GUARD[0], e), _slerp((s[1] as Vector3).normalized(), (GUARD[1] as Vector3).normalized(), e),
					(TWIST_STRIKE[f.attack_dir] as Vector2).lerp(Vector2.ZERO, e)]
		Fighter.State.BLOCK:
			# Com escudo, quem bloqueia é o escudo; a espada fica em guarda.
			if f.has_shield():
				return [GUARD[0], GUARD[1], Vector2(0.0, -0.05)]
			var b: Array = BLOCK[maxi(f.block_dir, 0)]
			return [b[0], b[1], Vector2(0.0, -0.05)]
		Fighter.State.STAGGER:
			return [GUARD[0] + Vector3(0.05, 0.12, -0.18), GUARD[1], Vector2(0.15, -0.3 * (1.0 - t))]
	return [GUARD[0], GUARD[1], Vector2.ZERO]


func _apply(delta: float) -> void:
	if fighter == null or _model == null:
		return
	var down: bool = fighter.is_down()
	var active: float = 0.0 if down else stance_target
	if fighter.state != Fighter.State.READY and not down:
		active = 1.0
	stance = move_toward(stance, active, delta * 5.0) if delta > 0.0 else active
	_model.set_stance(stance)
	var pose: Array = desired_pose()
	var fast: bool = fighter.state in [Fighter.State.RELEASE, Fighter.State.STAGGER]
	var k: float = 1.0 if delta <= 0.0 else 1.0 - exp(-(40.0 if fast else 18.0) * delta)
	_hand_pos = _hand_pos.lerp(pose[0], k)
	_blade = _slerp(_blade, (pose[1] as Vector3).normalized(), k)
	_twist_now = _twist_now.lerp(pose[2], k)
	# Segurar o golpe armado treme um pouco (o braço cansa).
	_shake = fighter.hold_amount()
	var tremble: Vector3 = Vector3.ZERO
	if _shake > 0.0:
		var ms: float = Time.get_ticks_msec() * 0.001
		tremble = Vector3(sin(ms * 37.0), cos(ms * 41.0), 0.0) * 0.008 * _shake
	var drop: Vector3 = Vector3(0, body_drop, 0)
	_hand.position = (_hand_pos + tremble) * _scale + drop
	_elbow.position = ELBOW_POLE * _scale + drop
	_elbow_l.position = ELBOW_POLE_L * _scale + drop
	_hand.basis = _blade_basis(_blade)
	_weapon.visible = stance > 0.05
	var shield_on: bool = fighter.has_shield()
	_shield.visible = shield_on and stance > 0.05
	var shield_want: Vector3 = SHIELD_GUARD
	if fighter.state == Fighter.State.BLOCK and fighter.block_dir >= 0:
		shield_want = SHIELD_BLOCK[fighter.block_dir]
	elif fighter.state == Fighter.State.KICK and fighter.is_bashing():
		shield_want = SHIELD_GUARD.lerp(SHIELD_BASH, sin(fighter.phase_progress() * PI))
	_shield_pos = _shield_pos.lerp(shield_want, 1.0 if delta <= 0.0 else 1.0 - exp(-22.0 * delta))
	_hand_l.position = _shield_pos * _scale + drop
	# Bloqueio por cima: a face do escudo vira um pouco para cima.
	var tilt: float = -0.6 if fighter.state == Fighter.State.BLOCK and fighter.block_dir == D.UP else 0.0
	_hand_l.basis = Basis(Vector3.RIGHT, tilt)
	if _arm_l_ik != null:
		_arm_l_ik.influence = stance if shield_on else 0.0
	if _arm_ik != null:
		_arm_ik.influence = stance
		_twist.yaw = _twist_now.x * stance
		_twist.pitch = _twist_now.y * stance
	# Chute: o pé vai à frente e volta.
	var kick: float = 0.0
	if fighter.state == Fighter.State.KICK and not fighter.is_bashing():
		kick = sin(fighter.phase_progress() * PI)
	_foot.position = FOOT_REST.lerp(FOOT_KICK, kick) * _scale
	if _leg_ik != null:
		_leg_ik.influence = clampf(kick * 1.5, 0.0, 1.0)


static func _blade_basis(dir: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var ref: Vector3 = Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)


## slerp que não reclama com vetores quase iguais (o eixo da rotação sai
## impreciso e o Godot acusa "axis must be normalized").
static func _slerp(a: Vector3, b: Vector3, w: float) -> Vector3:
	if a.normalized().dot(b.normalized()) > 0.9995:
		return a.lerp(b, w)
	return a.slerp(b, w)
