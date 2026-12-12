class_name HorseModel
extends Node3D
## Cavalo feito por código (M7), no estilo cartoon do jogo: corpo de formas
## redondas, cabeça grande e olhos expressivos, crina e rabo em mechas, sela,
## manta com as cores de Valdória, cabeçada e rédeas. Olha para +Z, como o
## PlayerModel. As patas andam por código em quatro marchas (passo em 4 tempos,
## trote em diagonal, galope e disparada), com o corpo balançando, a cabeça
## acompanhando e o rabo solto atrás. Parado, ele respira, mexe as orelhas,
## abana o rabo e às vezes baixa a cabeça.

## Pelagem: corpo, crina/rabo, focinho, cascos e marcas brancas.
@export var coat: Color = Color("#A2603A")
@export var mane_color: Color = Color("#3D261A")
@export var muzzle_color: Color = Color("#6E4330")
@export var hoof_color: Color = Color("#3B302A")
@export var blaze: bool = true
## Patas com meia branca (índices em LEG_NAMES).
@export var socks: Array[int] = [2, 3]
## Arreio: manta e acabamento.
@export var blanket_color: Color = Palette.VALDORIA_BLUE
@export var trim_color: Color = Palette.VALDORIA_SILVER
@export var saddled: bool = true

const LEG_NAMES: Array[String] = ["FL", "FR", "HL", "HR"]
## Onde cada pata sai do corpo (ombro e quadril).
const LEG_ROOTS: Dictionary[String, Vector3] = {
	"FL": Vector3(0.2, 1.16, 0.7), "FR": Vector3(-0.2, 1.16, 0.7),
	"HL": Vector3(0.21, 1.2, -0.68), "HR": Vector3(-0.21, 1.2, -0.68),
}
const UPPER_LEN: float = 0.5
const LOWER_LEN: float = 0.44
const BODY_Y: float = 1.3
## Altura do assento da sela no corpo (para o cavaleiro).
const SEAT: Vector3 = Vector3(0.0, 1.78, -0.02)
const POMMEL: Vector3 = Vector3(0.0, 1.86, 0.3)
## Cabeça em relação ao pescoço: focinho para frente e para baixo.
const HEAD_PITCH: float = 0.2

## Fase de cada pata (0..1) em cada marcha e quanto do ciclo ela fica no chão.
const PHASES: Dictionary[int, Dictionary] = {
	HorseRules.Gait.WALK: {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75},
	HorseRules.Gait.TROT: {"FL": 0.0, "HR": 0.0, "FR": 0.5, "HL": 0.5},
	HorseRules.Gait.CANTER: {"HR": 0.0, "HL": 0.28, "FR": 0.28, "FL": 0.56},
	HorseRules.Gait.GALLOP: {"HR": 0.0, "HL": 0.1, "FR": 0.42, "FL": 0.52},
}
const DUTY: Dictionary[int, float] = {
	HorseRules.Gait.WALK: 0.64, HorseRules.Gait.TROT: 0.5, HorseRules.Gait.CANTER: 0.42, HorseRules.Gait.GALLOP: 0.36,
}
## Passadas por segundo na velocidade nominal da marcha.
const STRIDE_HZ: Dictionary[int, float] = {
	HorseRules.Gait.WALK: 0.95, HorseRules.Gait.TROT: 1.45, HorseRules.Gait.CANTER: 1.85, HorseRules.Gait.GALLOP: 2.25,
}
const SWING: Dictionary[int, float] = {
	HorseRules.Gait.WALK: 0.28, HorseRules.Gait.TROT: 0.42, HorseRules.Gait.CANTER: 0.58, HorseRules.Gait.GALLOP: 0.72,
}

## M10: som dos cascos (desligado em quem só aparece de enfeite) e quantos pousaram.
var hoof_sounds: bool = true
var hoof_falls: int = 0
var trunk: Node3D
var neck: Node3D
var head: Node3D
var tail: Array[Node3D] = []
var ears: Array[Node3D] = []
var legs: Dictionary[String, Dictionary] = {}
var reins: Array[MeshInstance3D] = []
var bit_points: Array[Node3D] = []

## Marcha mostrada, fase do ciclo e quanto da marcha está valendo (0 = parado).
var gait: int = HorseRules.Gait.HALT
var phase: float = 0.0
var _move: float = 0.0
var _t: float = 0.0
var _graze: float = 0.0
var _graze_timer: float = 6.0
var _swish: float = 0.0
var _swish_timer: float = 2.0
var _ear_timer: float = 1.5
var _ear_twitch: float = 0.0
var _turn: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4242
	_build()
	animate(0.0, 0.0, HorseRules.Gait.HALT)


static func mat(color: Color, spec: float = 0.0) -> ShaderMaterial:
	return PlayerModel.material(color, Palette.SHADOW_TINT, spec)


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO,
		scl: Vector3 = Vector3.ONE, spec: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, spec)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func sphere(r: float, segments: int = 24) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segments
	s.rings = segments / 2
	return s


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c: CapsuleMesh = CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 20
	c.rings = 6
	return c


static func cylinder(top: float, bottom: float, h: float, segments: int = 16) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segments
	c.rings = 1
	return c


static func box(size: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return b


func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p: Node3D = Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	return p


# ---------------------------------------------------------------- montagem

func _build() -> void:
	trunk = _pivot(self, "Trunk", Vector3(0, BODY_Y, 0))
	var light: Color = coat.lightened(0.12)
	# Barril, peito e anca: três volumes redondos que se fundem.
	_mesh(trunk, capsule(0.4, 1.75), Vector3(0, 0.0, 0.0), coat, Vector3(PI * 0.5, 0, 0), Vector3(0.96, 1.08, 1.0))
	_mesh(trunk, sphere(0.43), Vector3(0, 0.05, 0.62), coat, Vector3.ZERO, Vector3(0.95, 1.05, 1.0))
	_mesh(trunk, sphere(0.45), Vector3(0, 0.08, -0.62), coat, Vector3.ZERO, Vector3(1.0, 1.0, 1.05))
	# Barriga um pouco mais clara por baixo.
	_mesh(trunk, sphere(0.3), Vector3(0, -0.2, 0.0), light, Vector3.ZERO, Vector3(1.15, 0.7, 2.6))
	# Ombros e coxas por cima das patas.
	for side: float in [1.0, -1.0]:
		_mesh(trunk, sphere(0.22), Vector3(0.2 * side, -0.02, 0.66), coat, Vector3.ZERO, Vector3(0.8, 1.35, 1.0))
		_mesh(trunk, sphere(0.27), Vector3(0.22 * side, -0.02, -0.64), coat, Vector3.ZERO, Vector3(0.78, 1.3, 1.1))
	_build_neck_and_head()
	_build_tail()
	for leg: String in LEG_NAMES:
		_build_leg(leg)
	if saddled:
		_build_tack()


func _build_neck_and_head() -> void:
	neck = _pivot(trunk, "Neck", Vector3(0, 0.2, 0.86))
	neck.rotation.x = 0.62
	_mesh(neck, cylinder(0.16, 0.27, 0.9, 20), Vector3(0, 0.42, 0), coat)
	_mesh(neck, sphere(0.27), Vector3(0, 0.02, 0), coat, Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
	_mesh(neck, sphere(0.17), Vector3(0, 0.86, 0), coat)
	# Crina: mechas em fila no alto do pescoço, um pouco caídas para um lado.
	for i: int in 9:
		var t: float = i / 8.0
		var tuft: MeshInstance3D = _mesh(neck, capsule(0.06, 0.26), Vector3(0.05, 0.08 + t * 0.86, -0.2 + t * 0.06),
				mane_color, Vector3(-0.5, 0, 0.35 + 0.12 * sin(i * 1.7)), Vector3(1.4, 1.0, 0.8))
		tuft.scale *= lerpf(1.15, 0.85, t)
	head = _pivot(neck, "Head", Vector3(0, 0.9, 0.02))
	head.rotation.x = HEAD_PITCH
	var face: Color = coat
	# Crânio, bochechas e focinho.
	_mesh(head, sphere(0.2), Vector3(0, 0.02, 0.0), face, Vector3.ZERO, Vector3(0.95, 1.0, 1.05))
	_mesh(head, capsule(0.15, 0.56), Vector3(0, 0.0, 0.24), face, Vector3(PI * 0.5, 0, 0), Vector3(0.95, 1.0, 1.15))
	for side: float in [1.0, -1.0]:
		_mesh(head, sphere(0.12), Vector3(0.09 * side, -0.07, 0.03), face, Vector3.ZERO, Vector3(0.7, 1.0, 1.15))
	_mesh(head, sphere(0.15), Vector3(0, -0.03, 0.46), muzzle_color, Vector3.ZERO, Vector3(1.0, 0.9, 0.95))
	# Narinas e boca.
	for side: float in [1.0, -1.0]:
		_mesh(head, sphere(0.032, 12), Vector3(0.07 * side, 0.02, 0.585), Palette.OUTLINE, Vector3.ZERO, Vector3(0.8, 1.2, 0.5))
	_mesh(head, box(Vector3(0.16, 0.012, 0.02)), Vector3(0, -0.11, 0.57), Palette.OUTLINE, Vector3(0.2, 0, 0))
	if blaze:
		_mesh(head, capsule(0.045, 0.42), Vector3(0, 0.155, 0.2), Color("#F4EEE4"), Vector3(PI * 0.5 + 0.18, 0, 0),
				Vector3(1.4, 1.0, 0.45))
	# Olhos grandes: branco, íris escura e brilho.
	for side: float in [1.0, -1.0]:
		var eye: Node3D = _pivot(head, "Eye%s" % ("L" if side > 0 else "R"), Vector3(0.155 * side, 0.08, 0.06))
		eye.rotation.y = 0.55 * side
		_mesh(eye, sphere(0.062, 16), Vector3.ZERO, Color("#FBF6EC"), Vector3.ZERO, Vector3(0.55, 1.0, 1.0))
		_mesh(eye, sphere(0.047, 16), Vector3(0.024 * side, 0.0, 0.0), Color("#2B1C16"), Vector3.ZERO, Vector3(0.5, 1.0, 1.0))
		_mesh(eye, sphere(0.014, 8), Vector3(0.05 * side, 0.02, 0.02), Color.WHITE)
		# Sobrancelha macia, da cor do pelo.
		_mesh(eye, sphere(0.05, 12), Vector3(0.0, 0.06, -0.01), coat.darkened(0.08), Vector3.ZERO, Vector3(0.6, 0.45, 1.3))
	# Orelhas em pé.
	for side: float in [1.0, -1.0]:
		var ear: Node3D = _pivot(head, "Ear", Vector3(0.09 * side, 0.18, -0.08))
		ear.rotation = Vector3(-0.25, 0, -0.25 * side)
		_mesh(ear, cylinder(0.0, 0.06, 0.2, 10), Vector3(0, 0.1, 0), coat, Vector3.ZERO, Vector3(1.0, 1.0, 0.6))
		_mesh(ear, cylinder(0.0, 0.035, 0.14, 8), Vector3(0, 0.08, 0.018), muzzle_color.lightened(0.25), Vector3.ZERO, Vector3(1.0, 1.0, 0.5))
		ears.append(ear)
	# Topete caindo na testa.
	for i: int in 3:
		_mesh(head, capsule(0.035, 0.16), Vector3(-0.035 + i * 0.035, 0.2, -0.1 + i * 0.01), mane_color,
				Vector3(0.7, 0, -0.35 + i * 0.35), Vector3(1.2, 1.0, 0.7))


func _build_tail() -> void:
	var root: Node3D = _pivot(trunk, "Tail", Vector3(0, 0.3, -1.02))
	root.rotation.x = -2.5
	var parent: Node3D = root
	for i: int in 4:
		var seg: Node3D = _pivot(parent, "T%d" % i, Vector3(0, 0.0 if i == 0 else 0.2, 0))
		var w: float = lerpf(0.11, 0.07, i / 3.0)
		_mesh(seg, capsule(w, 0.3), Vector3(0, 0.12, 0), mane_color, Vector3.ZERO, Vector3(1.0, 1.0, 0.75))
		# Fios soltos dos lados.
		if i > 0:
			for side: float in [1.0, -1.0]:
				_mesh(seg, capsule(w * 0.5, 0.26), Vector3(0.05 * side, 0.12, 0.0), mane_color.lightened(0.06),
						Vector3(0, 0, 0.18 * side))
		tail.append(seg)
		parent = seg


func _build_leg(leg: String) -> void:
	var front: bool = leg.begins_with("F")
	var root: Node3D = _pivot(self, "Leg" + leg, LEG_ROOTS[leg])
	var color: Color = coat
	# Coxa (traseira) ou braço (dianteira).
	if front:
		_mesh(root, capsule(0.115, 0.58), Vector3(0, -UPPER_LEN * 0.5, 0), color)
	else:
		_mesh(root, sphere(0.17), Vector3(0, -0.12, 0.02), color, Vector3.ZERO, Vector3(0.75, 1.3, 1.0))
		_mesh(root, capsule(0.105, 0.52), Vector3(0, -UPPER_LEN * 0.55, -0.04), color, Vector3(-0.15, 0, 0))
	var knee: Node3D = _pivot(root, "Knee", Vector3(0, -UPPER_LEN, 0))
	var sock: bool = LEG_NAMES.find(leg) in socks
	var lower_c: Color = Color("#F4EEE4") if sock else color
	_mesh(knee, sphere(0.075, 14), Vector3.ZERO, color, Vector3.ZERO, Vector3(1.0, 1.1, 1.0))
	_mesh(knee, cylinder(0.062, 0.072, LOWER_LEN, 14), Vector3(0, -LOWER_LEN * 0.5, 0), color)
	if sock:
		_mesh(knee, cylinder(0.068, 0.072, LOWER_LEN * 0.45, 14), Vector3(0, -LOWER_LEN * 0.78, 0), lower_c)
	var fetlock: Node3D = _pivot(knee, "Fetlock", Vector3(0, -LOWER_LEN, 0))
	_mesh(fetlock, sphere(0.07, 14), Vector3.ZERO, lower_c)
	_mesh(fetlock, cylinder(0.06, 0.07, 0.12, 14), Vector3(0, -0.07, 0.015), lower_c, Vector3(0.2, 0, 0))
	# Casco e o tufo de pelo por cima.
	_mesh(fetlock, cylinder(0.075, 0.095, 0.11, 16), Vector3(0, -0.15, 0.03), hoof_color, Vector3.ZERO, Vector3.ONE, 0.2)
	_mesh(fetlock, cylinder(0.085, 0.07, 0.05, 16), Vector3(0, -0.085, 0.02), lower_c.darkened(0.05))
	legs[leg] = {"root": root, "knee": knee, "fetlock": fetlock, "front": front}


func _build_tack() -> void:
	var saddle: Node3D = _pivot(trunk, "Saddle", Vector3(0, 0.0, -0.02))
	# Manta: azul de Valdória no lombo, abas dos lados com barra prateada.
	_mesh(saddle, sphere(0.42), Vector3(0, 0.37, 0.0), blanket_color, Vector3.ZERO, Vector3(1.0, 0.24, 1.25))
	for side: float in [1.0, -1.0]:
		_mesh(saddle, box(Vector3(0.03, 0.4, 0.86)), Vector3(0.375 * side, 0.17, 0.0), blanket_color,
				Vector3(0, 0, 0.2 * side))
		_mesh(saddle, box(Vector3(0.036, 0.05, 0.88)), Vector3(0.41 * side, -0.02, 0.0), trim_color,
				Vector3(0, 0, 0.2 * side), Vector3.ONE, 0.3)
		for z: float in [-0.43, 0.43]:
			_mesh(saddle, box(Vector3(0.036, 0.4, 0.04)), Vector3(0.377 * side, 0.17, z), trim_color,
					Vector3(0, 0, 0.2 * side), Vector3.ONE, 0.3)
	# Sela de couro: assento, arção da frente e patilha de trás.
	var leather: Color = Color("#6B3F24")
	_mesh(saddle, capsule(0.22, 0.66), Vector3(0, 0.43, 0.0), leather, Vector3(PI * 0.5, 0, 0), Vector3(1.25, 1.0, 0.4))
	_mesh(saddle, sphere(0.1), Vector3(0, 0.5, 0.27), leather.darkened(0.1), Vector3(-0.3, 0, 0), Vector3(1.3, 0.75, 0.55))
	_mesh(saddle, sphere(0.13), Vector3(0, 0.51, -0.29), leather.darkened(0.1), Vector3(0.35, 0, 0), Vector3(1.5, 0.6, 0.38))
	_mesh(saddle, sphere(0.028, 10), Vector3(0, 0.57, 0.3), Palette.VALDORIA_SILVER, Vector3.ZERO, Vector3.ONE, 0.8)
	# Abas da sela e cilha por baixo da barriga.
	for side: float in [1.0, -1.0]:
		# Loro e estribo.
		_mesh(saddle, box(Vector3(0.02, 0.46, 0.05)), Vector3(0.42 * side, -0.02, 0.05), leather.darkened(0.25),
				Vector3(0, 0, 0.08 * side))
		var stirrup: MeshInstance3D = _mesh(saddle, _torus(0.06, 0.08), Vector3(0.44 * side, -0.28, 0.05),
				Color("#9AA0A8"), Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.7), 0.7)
		stirrup.name = "Stirrup"
	_mesh(saddle, _torus(0.4, 0.43), Vector3(0, 0.0, 0.18), leather.darkened(0.25), Vector3(PI * 0.5, 0, 0),
			Vector3(0.98, 0.3, 1.02))
	# Peitoral com uma placa prateada.
	_mesh(trunk, _torus(0.42, 0.45), Vector3(0, -0.02, 0.6), leather.darkened(0.2), Vector3(0.35, 0, 0),
			Vector3(1.0, 0.5, 1.0))
	_mesh(trunk, sphere(0.055, 12), Vector3(0, 0.02, 1.04), Palette.VALDORIA_SILVER, Vector3(0.35, 0, 0), Vector3(1, 1, 0.4), 0.8)
	# Cabeçada: focinheira, testeira e argolas do freio.
	_mesh(head, _torus(0.165, 0.185), Vector3(0, -0.01, 0.36), leather.darkened(0.2), Vector3(PI * 0.5, 0, 0),
			Vector3(0.92, 1.0, 1.05))
	_mesh(head, _torus(0.2, 0.22), Vector3(0, 0.05, -0.06), leather.darkened(0.2), Vector3(PI * 0.5 - 0.5, 0, 0),
			Vector3(1.0, 1.0, 1.0))
	_mesh(head, box(Vector3(0.26, 0.03, 0.025)), Vector3(0, 0.17, 0.07), blanket_color)
	for side: float in [1.0, -1.0]:
		var ring: Node3D = _pivot(head, "Bit", Vector3(0.15 * side, -0.07, 0.44))
		_mesh(ring, _torus(0.022, 0.034), Vector3.ZERO, Color("#B8BEC6"), Vector3(0, 0, PI * 0.5), Vector3.ONE, 0.8)
		bit_points.append(ring)
		var rein: MeshInstance3D = _mesh(self, box(Vector3(0.018, 0.018, 1.0)), Vector3.ZERO, leather.darkened(0.3))
		rein.name = "Rein"
		reins.append(rein)


static func _torus(inner: float, outer: float) -> TorusMesh:
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 10
	return t


# ---------------------------------------------------------------- animação

## speed: velocidade no chão (m/s, negativa = ré); turn: quanto está virando
## (rad/s, + = para a esquerda); g: marcha (HorseRules.Gait).
## M10: cada casco que pousa faz barulho (mais forte no galope).
func _hoof_steps(before: float, phases: Dictionary) -> void:
	if not is_inside_tree():
		return
	var louder: float = 3.0 if gait >= HorseRules.Gait.CANTER else (0.0 if gait == HorseRules.Gait.TROT else -3.0)
	for leg: String in LEG_NAMES:
		var off: float = float(phases[leg])
		if fposmod(phase + off, 1.0) < fposmod(before + off, 1.0):
			hoof_falls += 1
			Sfx.play_at("casco", global_position, louder)


func animate(delta: float, speed: float, g: int, turn: float = 0.0) -> void:
	if trunk == null:
		return
	_t += delta
	var abs_speed: float = absf(speed)
	var moving: bool = abs_speed > 0.08
	if moving and g == HorseRules.Gait.HALT:
		g = HorseRules.Gait.WALK
	if moving:
		gait = g
	_move = move_toward(_move, 1.0 if moving else 0.0, delta * 3.0) if delta > 0.0 else (1.0 if moving else 0.0)
	_turn = lerpf(_turn, turn, 1.0 - exp(-4.0 * delta)) if delta > 0.0 else turn
	var nominal: float = maxf(HorseRules.GAIT_SPEED.get(gait, 1.8), 0.5)
	var hz: float = STRIDE_HZ.get(gait, 1.0) * clampf(abs_speed / nominal, 0.55, 1.35)
	var before: float = phase
	phase = fposmod(phase + hz * delta * signf(speed if moving else 1.0), 1.0)
	var swing: float = SWING.get(gait, 0.3) * _move
	var duty: float = DUTY.get(gait, 0.6)
	var phases: Dictionary = PHASES.get(gait, PHASES[HorseRules.Gait.WALK])
	if hoof_sounds and moving and _move > 0.4 and speed > 0.0:
		_hoof_steps(before, phases)
	for leg: String in LEG_NAMES:
		_pose_leg(leg, fposmod(phase + float(phases[leg]), 1.0), duty, swing)
	# Corpo: sobe e desce (duas vezes por passada no trote; balanço no galope).
	var bob: float = 0.0
	var pitch: float = 0.0
	var neck_nod: float = 0.0
	match gait:
		HorseRules.Gait.WALK:
			bob = 0.012 * sin(phase * TAU * 2.0)
			neck_nod = 0.06 * sin(phase * TAU * 2.0 + 0.6)
		HorseRules.Gait.TROT:
			bob = 0.035 * absf(sin(phase * TAU))
			neck_nod = 0.03 * sin(phase * TAU * 2.0)
		_:
			bob = 0.06 * sin(phase * TAU)
			pitch = 0.07 * sin(phase * TAU + 0.8)
			neck_nod = 0.14 * sin(phase * TAU + 2.0)
	_tick_idle(delta)
	var breathe: float = 0.012 * sin(_t * 1.6) * (1.0 - _move)
	trunk.position = Vector3(0, BODY_Y + bob * _move, 0)
	trunk.rotation = Vector3(pitch * _move, 0, clampf(_turn * 0.06, -0.12, 0.12) * _move)
	trunk.scale = Vector3(1.0 + breathe, 1.0 + breathe * 0.5, 1.0)
	# Pescoço: mais esticado na corrida; parado, às vezes baixa para pastar.
	var stretch: float = 0.18 * (_move if gait >= HorseRules.Gait.CANTER else 0.0)
	neck.rotation = Vector3(0.62 + stretch + neck_nod * _move + _graze * 0.85, clampf(_turn * 0.25, -0.35, 0.35), 0)
	head.rotation = Vector3(HEAD_PITCH - stretch * 0.5 + _graze * 0.25, 0, 0)
	for i: int in ears.size():
		var side: float = 1.0 if i == 0 else -1.0
		var back: float = 0.5 * _move if gait >= HorseRules.Gait.CANTER else 0.0
		ears[i].rotation = Vector3(-0.25 - back + _ear_twitch * (0.6 if i == 0 else 0.0), 0, -0.25 * side)
	# Rabo: solto, balança com o passo, levanta na corrida, abana parado.
	var lift: float = 0.5 * _move * (1.0 if gait >= HorseRules.Gait.CANTER else 0.3)
	for i: int in tail.size():
		var wave: float = sin(_t * 2.2 - i * 0.7) * 0.06 + _swish * sin(_t * 9.0 - i * 0.9) * 0.35
		var trail: float = sin(phase * TAU - i * 0.8) * 0.08 * _move
		var seg: Node3D = tail[i]
		if i == 0:
			seg.rotation = Vector3(-0.15 + lift, wave + trail, 0)
		else:
			seg.rotation = Vector3(0.15 - lift * 0.35, wave + trail, 0)
	_update_reins()


## Uma pata: no chão vai de frente para trás; no ar volta dobrando o joelho.
func _pose_leg(leg: String, q: float, duty: float, swing: float) -> void:
	var d: Dictionary = legs[leg]
	var front: bool = d["front"]
	var upper: float
	var bend: float
	if q < duty:
		var s: float = q / duty
		upper = lerpf(-swing, swing, s)
		bend = 0.0
	else:
		var s2: float = (q - duty) / (1.0 - duty)
		var e: float = s2 * s2 * (3.0 - 2.0 * s2)
		upper = lerpf(swing, -swing, e)
		bend = sin(s2 * PI) * (0.9 + swing * 0.8) * clampf(_move, 0.0, 1.0)
	# Parado: patas retas, a traseira um pouco para frente.
	var rest_upper: float = 0.0 if front else -0.08
	var rest_lower: float = 0.0 if front else 0.14
	(d["root"] as Node3D).rotation.x = rest_upper + upper
	if front:
		(d["knee"] as Node3D).rotation.x = rest_lower + bend
		(d["fetlock"] as Node3D).rotation.x = -bend * 0.6
	else:
		(d["knee"] as Node3D).rotation.x = rest_lower + bend * 0.7
		(d["fetlock"] as Node3D).rotation.x = -bend * 0.5 - 0.08


func _tick_idle(delta: float) -> void:
	if delta <= 0.0:
		return
	var still: bool = _move < 0.1
	# _graze_timer > 0: esperando; < 0: pastando (conta para cima até 0).
	if _graze_timer < 0.0:
		_graze_timer = minf(_graze_timer + delta, 0.0)
		if _graze_timer >= 0.0 or not still:
			_graze_timer = _rng.randf_range(5.0, 11.0)
	else:
		_graze_timer -= delta
		if _graze_timer <= 0.0:
			_graze_timer = _rng.randf_range(5.0, 11.0)
			if still and _graze < 0.5 and _rng.randf() < 0.45:
				_graze_timer = -_rng.randf_range(3.0, 5.0)  # tempo pastando
	var want_graze: float = 1.0 if still and _graze_timer < 0.0 else 0.0
	_graze = move_toward(_graze, want_graze, delta * 0.8)
	_swish_timer -= delta
	if _swish_timer <= 0.0:
		_swish_timer = _rng.randf_range(2.0, 6.0)
		_swish = 1.0
	_swish = move_toward(_swish, 0.0, delta * 1.2)
	_ear_timer -= delta
	if _ear_timer <= 0.0:
		_ear_timer = _rng.randf_range(1.0, 4.0)
		_ear_twitch = 1.0
	_ear_twitch = move_toward(_ear_twitch, 0.0, delta * 4.0)


## Rédeas: do freio até a frente da sela (ou até as mãos, quando informadas).
var reins_to: Vector3 = POMMEL
func _update_reins() -> void:
	if reins.size() < 2 or bit_points.size() < 2:
		return
	for i: int in 2:
		var a: Vector3 = to_local(bit_points[i].global_position)
		var b: Vector3 = reins_to + Vector3(0.07 * (1.0 if i == 0 else -1.0), 0, 0)
		var mid: Vector3 = (a + b) * 0.5
		var span: float = a.distance_to(b)
		if span < 0.01:
			continue
		var r: MeshInstance3D = reins[i]
		r.position = mid + Vector3(0, -0.04, 0)
		r.basis = Basis.looking_at(b - a, Vector3.UP) * Basis.from_scale(Vector3(1, 1, span))


## Assento da sela no mundo (onde o quadril do cavaleiro fica).
func seat_global() -> Vector3:
	return trunk.global_transform * (SEAT - Vector3(0, BODY_Y, 0)) if trunk != null else global_position + SEAT
