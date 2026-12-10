class_name BattleStage
extends RegionStage
## Cenário das batalhas (M9), montado longe de tudo (Battle.ORIGIN):
## - "campo": o Campo de Sorvale, um prado aberto com a estrada velha, Valdória
##   no sul (+z) e Graumark no norte (−z);
## - "cerco": Rocabrava, só a parte que importa para cada fase: a muralha sul
##   com o portão, as duas escadas, o aríete e, atrás, a praça do mercado.
## A muralha corre em x, com a face de fora em z = +WALL_HALF.

const FIELD_HALF: Vector2 = Vector2(75.0, 95.0)
const WALL_HALF: float = 1.6
const WALL_H: float = 7.0
const WALL_LEN: float = 46.0
const GATE_W: float = 4.6
const GATE_H: float = 5.2
## Distância do pé da escada até a muralha.
const LADDER_FOOT_OUT: float = 1.4
## A escada tomba esse tanto (rad) até a muralha.
const LADDER_LEAN: float = 0.2
## Quem sobe fica um pouco à frente dos degraus, não dentro deles.
const CLIMB_OUT: float = 0.3
const LADDER_X: Array[float] = [-16.0, 16.0]
const PLAZA: Vector3 = Vector3(0.0, 0.0, -26.0)
const RAM_START: Vector3 = Vector3(0.0, 0.0, 58.0)

var mode: StringName = &"campo"
var gate_body: StaticBody3D
var gate_node: Node3D
var ram: Node3D
var ladders: Array[Node3D] = []
var _ram_log: Node3D
var _ram_wheels: Array[Node3D] = []


func _ready() -> void:
	name = "BattleStage_%s" % mode
	place_id = &"campo_batalha"
	_rng.seed = hash([String(mode), 1187])
	if mode == &"cerco":
		_build_siege()
	else:
		_build_field()
	_build_ground()
	_build_grass()
	_build_hills()
	_build_field_bounds()


func spawn_point() -> Vector3:
	return to_global(Vector3(road_x(66.0) + 2.0, 0.1, 66.0))


# ---------------------------------------------------------------- campo

func _build_field() -> void:
	var g: Node3D = _group("Campo")
	# Estandartes nas duas linhas e uma carroça virada no meio do campo.
	for x: float in [-26.0, 0.0, 26.0]:
		_banner_pole(g, Vector3(x, 0, 72.0))
		_graumark_banner(g, Vector3(x, 0, -72.0))
	_cart(g, Vector3(18.0, 0, 6.0), 0.7)
	var stone: MeshInstance3D = _sphere(g, 1.4, Vector3(-30.0, 0.4, -6.0), Palette.STONE, Vector3(1.3, 0.6, 1.0))
	stone.rotation.y = 0.4
	_solid_cylinder(g, 1.4, 1.2, Vector3(-30.0, 0.6, -6.0))
	# Bosques dos lados (fecham o campo).
	var season: StringName = GameState.season()
	for i: int in 40:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var p: Vector3 = Vector3(side * _rng.randf_range(58.0, 72.0), 0, _rng.randf_range(-85.0, 85.0))
		_tree(g, p, _rng.randf_range(1.0, 1.5), season, true)


func _graumark_banner(parent: Node3D, pos: Vector3) -> void:
	_cylinder(parent, 0.05, 0.06, 4.6, pos + Vector3(0, 2.3, 0), Palette.TIMBER)
	_box(parent, Vector3(0.05, 1.3, 0.8), pos + Vector3(0, 3.7, -0.45), Color("#2E2A2C"))
	_box(parent, Vector3(0.06, 0.5, 0.5), pos + Vector3(0, 3.75, -0.45), Color("#C9A227"), Vector3(PI * 0.25, 0, 0))
	_solid_cylinder(parent, 0.1, 4.6, pos + Vector3(0, 2.3, 0))


# ---------------------------------------------------------------- cerco

func _build_siege() -> void:
	var g: Node3D = _group("Rocabrava")
	var stone: Color = Palette.STONE.darkened(0.05)
	var dark: Color = Palette.STONE_DARK
	# Muralha sul em duas metades (o portão no meio).
	var half_gate: float = GATE_W * 0.5 + 1.0
	for side: float in [-1.0, 1.0]:
		var len: float = WALL_LEN - half_gate
		var cx: float = side * (half_gate + len * 0.5)
		_box(g, Vector3(len, WALL_H, WALL_HALF * 2.0), Vector3(cx, WALL_H * 0.5, 0), stone)
		_solid_box(g, Vector3(len, WALL_H, WALL_HALF * 2.0), Vector3(cx, WALL_H * 0.5, 0))
		# Ameias dos dois lados do caminho de ronda.
		var n: int = int(len / 1.6)
		for k: int in n:
			var x: float = cx - len * 0.5 + 0.8 + k * 1.6
			_box(g, Vector3(0.9, 1.0, 0.4), Vector3(x, WALL_H + 0.5, WALL_HALF - 0.2), stone.lightened(0.05))
		_box(g, Vector3(len, 0.7, 0.3), Vector3(cx, WALL_H + 0.35, -WALL_HALF + 0.15), stone)
		_solid_box(g, Vector3(len, 1.2, 0.4), Vector3(cx, WALL_H + 0.6, WALL_HALF - 0.2))
		_solid_box(g, Vector3(len, 1.2, 0.3), Vector3(cx, WALL_H + 0.6, -WALL_HALF + 0.15))
		# Torre do canto.
		_cylinder(g, 3.2, 3.6, WALL_H + 4.0, Vector3(side * (WALL_LEN + 1.0), (WALL_H + 4.0) * 0.5, 0), stone)
		_cylinder(g, 0.0, 4.2, 4.0, Vector3(side * (WALL_LEN + 1.0), WALL_H + 6.0, 0), Color("#5A3E36"))
		_solid_cylinder(g, 3.6, WALL_H + 4.0, Vector3(side * (WALL_LEN + 1.0), (WALL_H + 4.0) * 0.5, 0))
		# Torres do portão.
		var tx: float = side * (GATE_W * 0.5 + 1.8)
		_box(g, Vector3(3.6, WALL_H + 3.0, 4.6), Vector3(tx, (WALL_H + 3.0) * 0.5, 0.2), stone.darkened(0.04))
		_solid_box(g, Vector3(3.6, WALL_H + 3.0, 4.6), Vector3(tx, (WALL_H + 3.0) * 0.5, 0.2))
		for k: int in 3:
			_box(g, Vector3(0.8, 0.9, 0.8), Vector3(tx - 1.2 + k * 1.2, WALL_H + 3.45, 2.2), stone)
	# Arco em cima do portão e o portão de madeira com ferragens.
	_box(g, Vector3(GATE_W + 2.0, WALL_H - GATE_H, WALL_HALF * 2.0), Vector3(0, GATE_H + (WALL_H - GATE_H) * 0.5, 0), stone)
	_solid_box(g, Vector3(GATE_W + 2.0, WALL_H - GATE_H, WALL_HALF * 2.0), Vector3(0, GATE_H + (WALL_H - GATE_H) * 0.5, 0))
	gate_node = Node3D.new()
	gate_node.name = "Portao"
	g.add_child(gate_node)
	_box(gate_node, Vector3(GATE_W, GATE_H, 0.35), Vector3(0, GATE_H * 0.5, WALL_HALF - 0.4), Palette.WOOD.darkened(0.12))
	for y: float in [1.0, 2.6, 4.2]:
		_box(gate_node, Vector3(GATE_W, 0.18, 0.4), Vector3(0, y, WALL_HALF - 0.34), dark)
	for x: float in [-1.4, 0.0, 1.4]:
		_box(gate_node, Vector3(0.12, GATE_H, 0.42), Vector3(x, GATE_H * 0.5, WALL_HALF - 0.33), Palette.WOOD.darkened(0.25))
	gate_body = StaticBody3D.new()
	gate_body.collision_layer = WORLD_LAYER
	gate_body.collision_mask = 0
	gate_body.position = Vector3(0, GATE_H * 0.5, WALL_HALF - 0.4)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(GATE_W, GATE_H, 0.6)
	shape.shape = box
	gate_body.add_child(shape)
	g.add_child(gate_body)
	_graumark_banner(g, Vector3(-(GATE_W * 0.5 + 1.8), WALL_H + 3.0, 0.2))
	_graumark_banner(g, Vector3(GATE_W * 0.5 + 1.8, WALL_H + 3.0, 0.2))
	# Escadas (aparecem encostadas quando a infantaria chega).
	for i: int in LADDER_X.size():
		ladders.append(_ladder(g, ladder_foot(i)))
	_build_ram(g)
	# Praça do mercado atrás da muralha: casas em volta, poço no meio.
	var town: Node3D = _group("Praca")
	var roofs: Array[Color] = [Color("#8E4A36"), Color("#6E5A4A"), Color("#9A5A3A"), Color("#5E4A44")]
	var spots: Array[Vector3] = [Vector3(-18, 0, -12), Vector3(18, 0, -12), Vector3(-22, 0, -28), Vector3(22, 0, -28),
		Vector3(-14, 0, -42), Vector3(0, 0, -46), Vector3(14, 0, -42)]
	for i: int in spots.size():
		var s: Vector3 = spots[i]
		var yaw: float = atan2(PLAZA.x - s.x, PLAZA.z - s.z)
		_house(town, s, yaw, roofs[i % roofs.size()], Vector2(6.0, 5.0))
	_cylinder(town, 1.2, 1.3, 0.9, PLAZA + Vector3(0, 0.45, 0), Palette.STONE)
	_cylinder(town, 0.95, 0.95, 0.92, PLAZA + Vector3(0, 0.47, 0), Color("#3A4A5A"))
	_solid_cylinder(town, 1.3, 1.0, PLAZA + Vector3(0, 0.5, 0))
	_stall(town, PLAZA + Vector3(-7, 0, 3), Color("#C9A227"))
	_stall(town, PLAZA + Vector3(7, 0, -3), Color("#8E2F3A"))
	_graumark_banner(town, PLAZA + Vector3(3.0, 0, 0))


func _ladder(parent: Node3D, base: Vector3) -> Node3D:
	var l: Node3D = Node3D.new()
	l.name = "Escada"
	l.position = base
	l.rotation.x = -LADDER_LEAN
	l.visible = false
	parent.add_child(l)
	for x: float in [-0.3, 0.3]:
		_box(l, Vector3(0.1, 7.8, 0.1), Vector3(x, 3.9, 0), Palette.WOOD)
	for k: int in 13:
		_box(l, Vector3(0.6, 0.06, 0.08), Vector3(0, 0.4 + k * 0.58, 0), Palette.WOOD.darkened(0.1))
	return l


func _build_ram(parent: Node3D) -> void:
	ram = Node3D.new()
	ram.name = "Ariete"
	ram.position = RAM_START
	parent.add_child(ram)
	var roof_col: Color = Color("#6E5238")
	for x: float in [-1.0, 1.0]:
		for z: float in [-2.2, 0.0, 2.2]:
			_box(ram, Vector3(0.22, 2.6, 0.22), Vector3(x, 1.5, z), Palette.TIMBER)
		_box(ram, Vector3(0.24, 0.24, 5.0), Vector3(x, 0.55, 0), Palette.TIMBER)
	for side: float in [-1.0, 1.0]:
		_box(ram, Vector3(1.5, 0.12, 5.2), Vector3(side * 0.62, 3.05, 0), roof_col, Vector3(0, 0, side * 0.55))
		# Couro molhado por cima (contra fogo).
		_box(ram, Vector3(1.4, 0.05, 4.8), Vector3(side * 0.66, 3.14, 0), Color("#8A5A3A"), Vector3(0, 0, side * 0.55))
	for x: float in [-1.15, 1.15]:
		for z: float in [-1.8, 1.8]:
			var w: MeshInstance3D = _cylinder(ram, 0.45, 0.45, 0.18, Vector3(x, 0.45, z), Palette.WOOD.darkened(0.2))
			w.rotation.z = PI * 0.5
			_ram_wheels.append(w)
	_ram_log = Node3D.new()
	_ram_log.name = "Tronco"
	ram.add_child(_ram_log)
	var log: MeshInstance3D = _cylinder(_ram_log, 0.26, 0.3, 6.0, Vector3(0, 1.7, 0.6), Palette.WOOD)
	log.rotation.x = PI * 0.5
	var cap: MeshInstance3D = _cylinder(_ram_log, 0.34, 0.34, 0.5, Vector3(0, 1.7, 3.6), Palette.STONE_DARK)
	cap.rotation.x = PI * 0.5
	for z: float in [-1.0, 1.2]:
		_box(_ram_log, Vector3(0.05, 1.2, 0.05), Vector3(0, 2.3, z), Color("#4A3A2A"))
	ram.rotation.y = PI  # a ponta (+z local) olha para o portão (−z)


## Põe o aríete em z (no mundo local) e balança o tronco (swing 0..1).
func set_ram(z: float, swing: float) -> void:
	if ram == null:
		return
	var moved: float = ram.position.z - z
	ram.position.z = z
	for w: Node3D in _ram_wheels:
		w.rotation.x += moved / 0.45
	_ram_log.position.z = -sin(swing * PI) * 0.7 + 0.3 * sin(swing * PI * 2.0)


func break_gate() -> void:
	if gate_node != null:
		gate_node.rotation.x = -1.35
		gate_node.position = Vector3(0, 0.2, 3.0)
	if gate_body != null:
		gate_body.queue_free()
		gate_body = null


func show_ladder(i: int) -> void:
	if i >= 0 and i < ladders.size():
		ladders[i].visible = true


## Pé e topo da escada i (local).
## O pé é onde a escada desenhada encosta no chão (ela tomba 0,2 rad até a muralha).
static func ladder_foot(i: int) -> Vector3:
	return Vector3(LADDER_X[i], 0.0, WALL_HALF + LADDER_FOOT_OUT)


## Onde quem sobe passa pelos degraus: no pé e na altura do adarve, seguindo
## a escada inclinada (um pouco à frente dela).
static func climb_foot(i: int) -> Vector3:
	return ladder_foot(i) + Vector3(0.0, 0.1, CLIMB_OUT)


static func climb_rail_top(i: int) -> Vector3:
	return ladder_foot(i) + Vector3(0.0, WALL_H, CLIMB_OUT - WALL_H * tan(LADDER_LEAN))


static func ladder_top(i: int) -> Vector3:
	return Vector3(LADDER_X[i], WALL_H, 0.0)


func _build_field_bounds() -> void:
	var g: Node3D = _group("Bounds")
	_solid_box(g, Vector3(1, 30, FIELD_HALF.y * 2.0), Vector3(-FIELD_HALF.x, 15, 0))
	_solid_box(g, Vector3(1, 30, FIELD_HALF.y * 2.0), Vector3(FIELD_HALF.x, 15, 0))
	_solid_box(g, Vector3(FIELD_HALF.x * 2.0, 30, 1), Vector3(0, 15, FIELD_HALF.y))
	_solid_box(g, Vector3(FIELD_HALF.x * 2.0, 30, 1), Vector3(0, 15, -FIELD_HALF.y))
