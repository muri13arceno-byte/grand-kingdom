class_name PlayerModel
extends Node3D
## Boneco placeholder com proporções do guia de arte (cabeça, mãos e pés
## um pouco maiores). Animação procedural simples: braços e pernas balançam.
## O modelo olha para +Z local (o Player gira este nó).

var _hips: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _crouch_amount: float = 0.0
var _crouch_target: float = 0.0


func _ready() -> void:
	_hips = Node3D.new()
	_hips.name = "Hips"
	_hips.position.y = 0.85
	add_child(_hips)
	# Tronco (gambeson) e cabeça.
	_capsule(_hips, 0.3, 0.85, Vector3(0, 0.38, 0), Palette.GAMBESON)
	_sphere(_hips, 0.26, Vector3(0, 1.05, 0), Palette.SKIN)
	_box(_hips, Vector3(0.36, 0.12, 0.3), Vector3(0, 1.26, -0.04), Palette.TIMBER)  # cabelo
	_box(_hips, Vector3(0.62, 0.12, 0.36), Vector3(0, 0.02, 0), Palette.TIMBER)  # cinto
	# Pernas e braços com pivô no topo (para balançar).
	for side: float in [-1.0, 1.0]:
		var leg: Node3D = _pivot(_hips, Vector3(side * 0.14, -0.02, 0))
		_capsule(leg, 0.11, 0.8, Vector3(0, -0.4, 0), Palette.TIMBER)
		_box(leg, Vector3(0.2, 0.12, 0.34), Vector3(0, -0.8, 0.06), Palette.WOOD)  # bota grande
		_legs.append(leg)
		var arm: Node3D = _pivot(_hips, Vector3(side * 0.38, 0.68, 0))
		_capsule(arm, 0.09, 0.65, Vector3(0, -0.3, 0), Palette.GAMBESON)
		_sphere(arm, 0.11, Vector3(0, -0.66, 0), Palette.SKIN)  # mão grande
		_arms.append(arm)


func set_crouch(value: bool) -> void:
	_crouch_target = 1.0 if value else 0.0


## phase: fase do passo; speed01: 0 parado, 1 correndo; grounded: no chão.
func animate(phase: float, speed01: float, grounded: bool) -> void:
	var dt: float = get_process_delta_time()
	_crouch_amount = move_toward(_crouch_amount, _crouch_target, dt * 6.0)
	var swing: float = sin(phase) * clampf(speed01 * 1.4, 0.0, 0.9)
	if not grounded:
		swing = 0.35
	_legs[0].rotation.x = swing
	_legs[1].rotation.x = -swing
	_arms[0].rotation.x = -swing * 0.9
	_arms[1].rotation.x = swing * 0.9
	var bob: float = absf(sin(phase)) * 0.06 * clampf(speed01 * 2.0, 0.0, 1.0)
	_hips.position.y = 0.85 + bob - _crouch_amount * 0.4
	_hips.rotation.x = speed01 * 0.18 + _crouch_amount * 0.25
	for leg: Node3D in _legs:
		leg.rotation.x -= _crouch_amount * 0.9


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> void:
	var m: CapsuleMesh = CapsuleMesh.new()
	m.radius = radius
	m.height = height
	_add(parent, m, pos, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> void:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	_add(parent, m, pos, color)


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	_add(parent, m, pos, color)


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(color, true)
	mi.position = pos
	parent.add_child(mi)
