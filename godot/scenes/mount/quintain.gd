class_name Quintain
extends Node3D
## Quintana (M7): poste com um braço que gira. Numa ponta, um escudo pintado
## com alvo; na outra, um saco de areia. Acertou o escudo em cheio, o braço gira
## devagar; acertou torto, gira rápido, e o saco dá a volta e acerta quem ainda
## está perto (quem passa devagar leva o saco nas costas e pode cair).
## O escudo fica sobre a pista do lado de +Z do poste; o cavaleiro vem por -X.

signal struck(clean: bool, accuracy: float)
signal bagged(fell: bool)

const ARM: float = 1.0
const PIVOT_Y: float = 2.2
const TARGET_Y: float = 1.95
const SHIELD_R: float = 0.3
const FRICTION: float = 1.6
const BAG_REACH: float = 0.95

## Ângulo do braço (0 = escudo sobre a pista) e velocidade de giro (rad/s).
var angle: float = 0.0
var spin: float = 0.0
## Fôlego do braço: depois de parar, volta devagar para a pista.
var _settle: float = 0.0
var _bag_armed: bool = false
var _rider: Player = null
var _head: Node3D
var _shield_pivot: Node3D
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(Player.LANCE_TARGETS)
	rng.seed = 77
	_build()


func _mat(c: Color, spec: float = 0.0) -> ShaderMaterial:
	return HorseModel.mat(c, spec)


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, spec: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c, spec)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build() -> void:
	var wood: Color = Palette.WOOD
	# Base em cruz e o poste.
	for r: float in [0.0, PI * 0.5]:
		_add(self, HorseModel.box(Vector3(1.4, 0.18, 0.22)), Vector3(0, 0.09, 0), wood.darkened(0.15), Vector3(0, r, 0))
	_add(self, HorseModel.cylinder(0.11, 0.14, PIVOT_Y, 14), Vector3(0, PIVOT_Y * 0.5, 0), wood)
	_add(self, HorseModel.cylinder(0.15, 0.15, 0.08, 14), Vector3(0, 0.7, 0), Palette.TIMBER)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, PIVOT_Y, 0)
	add_child(_head)
	_add(_head, HorseModel.cylinder(0.13, 0.13, 0.16, 14), Vector3.ZERO, Color("#8C929B"), Vector3.ZERO, 0.6)
	# Braço: tábua comprida com ferragens.
	_add(_head, HorseModel.box(Vector3(0.12, 0.1, ARM * 2.0 + 0.1)), Vector3(0, 0.02, 0), wood.lightened(0.05))
	for z: float in [-ARM * 0.6, ARM * 0.6]:
		_add(_head, HorseModel.box(Vector3(0.14, 0.12, 0.04)), Vector3(0, 0.02, z), Color("#8C929B"), Vector3.ZERO, 0.6)
	# Escudo do lado +Z, de frente para quem vem por -X: alvo vermelho e branco.
	_shield_pivot = Node3D.new()
	_shield_pivot.position = Vector3(0, TARGET_Y - PIVOT_Y, ARM)
	_head.add_child(_shield_pivot)
	_add(_shield_pivot, HorseModel.box(Vector3(0.05, PIVOT_Y - TARGET_Y + 0.05, 0.05)), Vector3(0, (PIVOT_Y - TARGET_Y) * 0.5, 0), wood)
	var rings: Array[Color] = [Palette.FLOWER_RED, Color("#F4EEE4"), Palette.FLOWER_RED, Color("#F4EEE4")]
	for i: int in rings.size():
		var r: float = SHIELD_R * (1.0 - i * 0.24)
		_add(_shield_pivot, HorseModel.cylinder(r, r, 0.04, 28), Vector3(-0.02 - i * 0.006, 0, 0), rings[i],
				Vector3(0, 0, PI * 0.5))
	_add(_shield_pivot, HorseModel._torus(SHIELD_R - 0.015, SHIELD_R + 0.015), Vector3(-0.02, 0, 0), Palette.TIMBER,
			Vector3(0, 0, PI * 0.5))
	# Saco de areia pendurado na outra ponta.
	_add(_head, HorseModel.cylinder(0.008, 0.008, 0.4, 6), Vector3(0, -0.2, -ARM), Palette.ROPE)
	var bag: MeshInstance3D = _add(_head, HorseModel.sphere(0.2), Vector3(0, -0.5, -ARM), Color("#C9B58C"))
	bag.scale = Vector3(1.0, 1.3, 1.0)
	_add(_head, HorseModel.sphere(0.07), Vector3(0, -0.29, -ARM), Color("#B8A47C"))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.2
	cyl.height = 2.0
	shape.shape = cyl
	shape.position = Vector3(0, 1.0, 0)
	body.add_child(shape)
	add_child(body)


## Centro do escudo e do saco no mundo.
func shield_center() -> Vector3:
	return global_transform * (Basis(Vector3.UP, angle) * Vector3(0, TARGET_Y, ARM))


func bag_center() -> Vector3:
	return global_transform * (Basis(Vector3.UP, angle) * Vector3(0, TARGET_Y, -ARM))


## Escudo na posição (sobre a pista e parado): só então dá para acertar.
func ready_to_strike() -> bool:
	return absf(spin) < 0.3 and absf(wrapf(angle, -PI, PI)) < 0.35


## A ponta da lança foi de a até b (Player.check_lance).
func lance_contact(a: Vector3, b: Vector3, speed: float, rider: Player) -> Dictionary:
	if not ready_to_strike():
		return {}
	var s: Vector3 = shield_center()
	var closest: Vector3 = Geometry3D.get_closest_point_to_segment(s, a, b)
	if closest.distance_to(s) > SHIELD_R:
		return {}
	var move: Vector3 = b - a
	move.y = 0.0
	var side: Vector3 = Vector3(-move.z, 0.0, move.x).normalized() if move.length() > 0.001 else Vector3.RIGHT
	var offset: float = (closest - s).dot(side)
	var accuracy: float = clampf(1.0 - absf(offset) / SHIELD_R, 0.0, 1.0)
	hit(offset, speed, rider)
	return {"kind": "quintana", "accuracy": accuracy, "clean": absf(offset) <= HorseRules.QUINTAIN_CLEAN,
		"offset": offset, "solid": true}


## O braço leva o golpe: gira (sinal pelo lado do acerto).
func hit(offset: float, speed: float, rider: Player = null) -> void:
	var clean: bool = absf(offset) <= HorseRules.QUINTAIN_CLEAN
	spin = HorseRules.quintain_spin(offset, speed) * (1.0 if offset >= 0.0 else -1.0)
	_bag_armed = true
	_rider = rider
	struck.emit(clean, clampf(1.0 - absf(offset) / SHIELD_R, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if absf(spin) > 0.01:
		angle += spin * delta
		spin = move_toward(spin, 0.0, FRICTION * delta)
		_settle = 1.2
		_check_bag()
	else:
		spin = 0.0
		_settle = maxf(_settle - delta, 0.0)
		if _settle <= 0.0:
			# Volta sozinho para a pista (o contrapeso puxa).
			angle = lerp_angle(angle, 0.0, 1.0 - exp(-1.5 * delta))
		_bag_armed = false
	if _head != null:
		_head.rotation.y = angle


## O saco passou por quem ainda estava perto: acerta uma vez por giro.
func _check_bag() -> void:
	if not _bag_armed or _rider == null or not is_instance_valid(_rider) or absf(spin) < 1.2:
		return
	var bag: Vector3 = bag_center()
	var at: Vector3 = _rider.mount.seat_global() if _rider.is_mounted() else _rider.global_position + Vector3(0, 1.4, 0)
	if Vector2(bag.x - at.x, bag.z - at.z).length() > BAG_REACH:
		return
	_bag_armed = false
	var force: float = clampf(absf(spin) / 9.5, 0.0, 1.0)
	var f: Fighter = _rider.fighter
	f.health = maxf(f.health - (3.0 + 5.0 * force), 1.0)
	f.health_changed.emit(f.health, f.max_health)
	var fell: bool = false
	if _rider.is_mounted() and rng.randf() < HorseRules.fall_chance(force, _rider._montaria()):
		_rider.dismount(true)
		fell = true
	_rider.notice.emit("O saco da quintana te pegou nas costas!" if not fell else "O saco da quintana te jogou da sela!")
	bagged.emit(fell)
