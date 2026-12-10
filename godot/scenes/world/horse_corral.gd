class_name HorseCorral
extends Node3D
## Curral do Mestre Yesun (M8), a oeste do acampamento das levas, em Aldermarch.
## O mercador das estepes mostra os quatro cavalos da semana (HorseMarket);
## os vendidos somem do curral. A conversa com ele abre a tela de compra.
## Coordenadas do mundo (o nó fica na origem), como o resto de Aldermarch.

const CENTER: Vector3 = Vector3(-44.0, 0.0, 12.0)
const HALF: Vector2 = Vector2(6.0, 4.5)
const YESUN_SPOT: Vector3 = Vector3(-36.6, 0.0, 13.6)

var yesun: PlayerModel
var horses: Array[Horse] = []
var _week: int = -1


static func yesun_sheet() -> CharacterSheet:
	var s: CharacterSheet = RegionStage.npc(&"masculino", 50, -0.2, &"atarracado", &"redondo", &"castanho_escuro",
		&"morena", &"careca", &"preto", &"mercador", "Yesun")
	s.eye_shape = &"estreito"
	s.beard = &"por_fazer"
	s.nose_width = 0.5
	s.ear_size = 0.4
	return s


func _ready() -> void:
	name = "HorseCorral"
	_build()
	yesun = PlayerModel.new()
	yesun.name = "Yesun"
	yesun.sheet = yesun_sheet()
	yesun.position = YESUN_SPOT + Vector3(0, 0.05, 0)
	yesun.rotation.y = PI * 0.5
	add_child(yesun)
	_solid_capsule(YESUN_SPOT)
	refresh()


func setup(camp: LevasCamp) -> void:
	camp.add_talker("yesun", "Mestre Yesun", yesun)


## Os cavalos da semana no curral (sem os vendidos).
func refresh() -> void:
	for h: Horse in horses:
		h.queue_free()
	horses.clear()
	_week = HorseMarket.week()
	var list: Array[Dictionary] = HorseMarket.offers()
	for i: int in list.size():
		if HorseMarket.is_sold(list[i]):
			continue
		var h: Horse = Horse.new()
		HorseMarket.dress(h, list[i])
		h.name = "Venda%d" % i
		h.position = CENTER + Vector3(-3.6 + i * 2.4, 0.05, -1.2 + (i % 2) * 2.2)
		h.rotation.y = PI * 0.5 + (0.3 if i % 2 == 0 else -0.4)
		add_child(h)
		horses.append(h)


func _physics_process(delta: float) -> void:
	if yesun != null:
		yesun.animate(delta, 0.0, true)
	if HorseMarket.week() != _week:
		refresh()


func _build() -> void:
	var g: Node3D = Node3D.new()
	g.name = "Scenery"
	add_child(g)
	var c: Vector3 = CENTER
	_box(g, Vector3(HALF.x * 2.0 - 0.3, 0.04, HALF.y * 2.0 - 0.3), c + Vector3(0, 0.02, 0), Palette.DIRT.darkened(0.05))
	var x0: float = c.x - HALF.x
	var x1: float = c.x + HALF.x
	var z0: float = c.z - HALF.y
	var z1: float = c.z + HALF.y
	_fence(g, Vector3(x0, 0, z0), Vector3(x1, 0, z0))
	_fence(g, Vector3(x0, 0, z1), Vector3(x1, 0, z1))
	_fence(g, Vector3(x0, 0, z0), Vector3(x0, 0, z1))
	_fence(g, Vector3(x1, 0, z0), Vector3(x1, 0, c.z - 1.0))
	_fence(g, Vector3(x1, 0, c.z + 1.0), Vector3(x1, 0, z1))
	# Tenda de feltro ocre das estepes, com o cavalo branco pintado.
	var t: Vector3 = c + Vector3(-HALF.x - 3.0, 0, 0)
	var wall: CylinderMesh = CylinderMesh.new()
	wall.top_radius = 2.2
	wall.bottom_radius = 2.2
	wall.height = 1.8
	wall.radial_segments = 20
	_mesh(g, wall, t + Vector3(0, 0.9, 0), Color("#C98A4A"))
	var roof: CylinderMesh = CylinderMesh.new()
	roof.top_radius = 0.25
	roof.bottom_radius = 2.5
	roof.height = 1.2
	roof.radial_segments = 20
	_mesh(g, roof, t + Vector3(0, 2.4, 0), Color("#A8412E"))
	_box(g, Vector3(0.06, 1.3, 0.9), t + Vector3(2.2, 0.7, 0), Color("#7A2E22"))
	_box(g, Vector3(0.04, 0.5, 0.7), t + Vector3(2.23, 1.3, 0), Color("#F4EEE2"))
	_solid_cyl(g, 2.3, 2.0, t + Vector3(0, 1.0, 0))
	# Cocho, feno e uma sela de estepe no cavalete.
	_box(g, Vector3(1.8, 0.4, 0.5), c + Vector3(-2.0, 0.3, HALF.y - 0.6), Palette.WOOD.darkened(0.2))
	_box(g, Vector3(1.65, 0.05, 0.38), c + Vector3(-2.0, 0.48, HALF.y - 0.6), Color("#6FA8C9"))
	for i: int in 3:
		_box(g, Vector3(1.0, 0.5, 0.6), c + Vector3(3.6 - i * 0.4, 0.25 + (0.5 if i == 1 else 0.0), HALF.y - 0.7), Palette.WHEAT.darkened(0.05 * i))
	var stand: Vector3 = YESUN_SPOT + Vector3(0.4, 0, -1.6)
	_box(g, Vector3(0.12, 0.7, 0.9), stand + Vector3(0, 0.35, 0), Palette.TIMBER)
	_box(g, Vector3(0.6, 0.22, 0.5), stand + Vector3(0, 0.8, 0), Color("#8A3A2A"))
	_box(g, Vector3(0.66, 0.05, 0.56), stand + Vector3(0, 0.7, 0), Color("#C9A24A"))
	# Placa com uma ferradura.
	_box(g, Vector3(0.12, 1.8, 0.12), YESUN_SPOT + Vector3(1.0, 0.9, 1.4), Palette.TIMBER)
	_box(g, Vector3(0.06, 0.6, 0.9), YESUN_SPOT + Vector3(1.05, 1.6, 1.4), Palette.WOOD.lightened(0.1))
	var shoe: MeshInstance3D = _mesh(g, HorseModel._torus(0.12, 0.16), YESUN_SPOT + Vector3(1.1, 1.6, 1.4), Color("#8C929B"))
	shoe.rotation = Vector3(0, 0, PI * 0.5)


func _fence(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var dir: Vector3 = (b - a).normalized()
	var yaw: float = atan2(dir.x, dir.z)
	var posts: int = maxi(2, int(length / 2.2) + 1)
	for p: int in posts:
		_box(parent, Vector3(0.2, 1.4, 0.2), a.lerp(b, float(p) / float(posts - 1)) + Vector3(0, 0.7, 0), Palette.WOOD)
	var mid: Vector3 = (a + b) * 0.5
	for y: float in [0.6, 1.15]:
		_box(parent, Vector3(0.08, 0.12, length), mid + Vector3(0, y, 0), Palette.WOOD, Vector3(0, yaw, 0))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = mid + Vector3(0, 0.7, 0)
	body.rotation.y = yaw
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, 1.4, length)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return _mesh(parent, m, pos, color, rot)


func _solid_cyl(parent: Node3D, radius: float, height: float, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	parent.add_child(body)


func _solid_capsule(spot: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.position = spot + Vector3(0, 0.95, 0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	shape.shape = cap
	body.add_child(shape)
	add_child(body)
