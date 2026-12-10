class_name RingPost
extends Node3D
## Poste das argolas (M7): uma forca baixa com uma argola pendurada sobre a
## pista, na altura da ponta da lança. Passar com a lança abaixada e a ponta
## dentro da argola leva a argola na lança (não precisa levantar a lança para
## a próxima). A argola volta para o poste depois de um tempo.
## A argola fica do lado +Z do poste.

signal taken

const ARM: float = 0.9
const RING_Y: float = 1.95
const RING_R: float = 0.11
const RESPAWN: float = 6.0

var available: bool = true
var _timer: float = 0.0
var _ring: MeshInstance3D


func _ready() -> void:
	add_to_group(Player.LANCE_TARGETS)
	_build()


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, spec: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = HorseModel.mat(c, spec)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build() -> void:
	var wood: Color = Palette.WOOD
	var top: float = RING_Y + 0.55
	_add(self, HorseModel.box(Vector3(0.7, 0.14, 0.7)), Vector3(0, 0.07, 0), wood.darkened(0.15))
	_add(self, HorseModel.cylinder(0.07, 0.09, top, 12), Vector3(0, top * 0.5, 0), wood)
	_add(self, HorseModel.box(Vector3(0.08, 0.08, ARM + 0.15)), Vector3(0, top, ARM * 0.5), wood.lightened(0.05))
	# Mão-francesa.
	_add(self, HorseModel.box(Vector3(0.05, 0.05, 0.5)), Vector3(0, top - 0.18, 0.18), wood, Vector3(0.8, 0, 0))
	# Fita azul de Valdória e a argola de ferro.
	_add(self, HorseModel.box(Vector3(0.02, top - RING_Y - RING_R, 0.03)), Vector3(0, (top + RING_Y + RING_R) * 0.5, ARM),
			Palette.VALDORIA_BLUE)
	_ring = _add(self, HorseModel._torus(RING_R - 0.018, RING_R + 0.008), Vector3(0, RING_Y, ARM), Color("#D7B45A"),
			Vector3(0, 0, PI * 0.5), 0.8)
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.12
	cyl.height = 2.0
	shape.shape = cyl
	shape.position = Vector3(0, 1.0, 0)
	body.add_child(shape)
	add_child(body)


func ring_center() -> Vector3:
	return global_transform * Vector3(0, RING_Y, ARM)


func lance_contact(a: Vector3, b: Vector3, _speed: float, rider: Player) -> Dictionary:
	if not available:
		return {}
	var c: Vector3 = ring_center()
	var p: Vector3 = Geometry3D.get_closest_point_to_segment(c, a, b)
	var d: Vector3 = p - c
	# A altura conta pela metade (a argola balança um pouco).
	var dist: float = Vector2(Vector2(d.x, d.z).length(), d.y * 0.5).length()
	if dist > HorseRules.ring_tolerance(rider._montaria() if rider != null else 0):
		return {}
	take()
	return {"kind": "argola", "accuracy": clampf(1.0 - dist / 0.24, 0.0, 1.0), "solid": false, "lift": false}


func take() -> void:
	available = false
	_timer = RESPAWN
	if _ring != null:
		_ring.visible = false
	taken.emit()


## Põe a argola de volta já (testes e reinício do campo).
func respawn_now() -> void:
	available = true
	_timer = 0.0
	if _ring != null:
		_ring.visible = true


func _physics_process(delta: float) -> void:
	if available:
		if _ring != null:
			_ring.rotation.x = sin(Time.get_ticks_msec() * 0.0015 + position.x) * 0.15
		return
	_timer -= delta
	if _timer <= 0.0:
		respawn_now()
