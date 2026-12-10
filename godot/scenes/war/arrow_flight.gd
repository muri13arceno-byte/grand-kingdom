class_name ArrowFlight
extends MultiMeshInstance3D
## Flechas no ar (M9): todas numa MultiMesh só (um desenho para centenas).
## Cada flecha voa em arco com gravidade; perto do chão, a Battle vê se pegou
## em alguém. Flecha que cai fica espetada no chão um tempo.

const MAX: int = 320
const STUCK_TIME: float = 25.0
## Acima disso não há ninguém (muralha de 7 m + um homem de pé).
const HIT_CEILING: float = 10.0

## Cada flecha: {"pos", "vel", "shooter" (Fighter), "from", "side", "life", "stuck"}.
var arrows: Array[Dictionary] = []
var _next: int = 0


func _ready() -> void:
	name = "Arrows"
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = 0.012
	shaft.bottom_radius = 0.012
	shaft.height = 0.8
	shaft.radial_segments = 4
	shaft.rings = 1
	shaft.material = Toon.material(Color("#8C6A44"))
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shaft
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY


func clear() -> void:
	arrows.clear()
	_next = 0
	multimesh.visible_instance_count = 0


func launch(from: Vector3, vel: Vector3, shooter: Fighter, side: int) -> void:
	var a: Dictionary = {"pos": from, "vel": vel, "shooter": shooter, "from": from, "side": side,
		"life": 0.0, "stuck": false}
	if arrows.size() < MAX:
		arrows.append(a)
	else:
		# Reaproveita a mais velha.
		arrows[_next] = a
		_next = (_next + 1) % MAX


func in_flight() -> int:
	var n: int = 0
	for a: Dictionary in arrows:
		if not a["stuck"]:
			n += 1
	return n


## Anda todas. hit_test(a) -> true se pegou em alguém (a flecha some).
func advance(delta: float, hit_test: Callable, ground: Callable) -> void:
	var i: int = 0
	while i < arrows.size():
		var a: Dictionary = arrows[i]
		a["life"] = float(a["life"]) + delta
		if a["stuck"]:
			if float(a["life"]) > STUCK_TIME:
				arrows.remove_at(i)
				continue
			i += 1
			continue
		var v: Vector3 = a["vel"]
		v.y -= WarRules.ARROW_GRAVITY * delta
		a["vel"] = v
		var p: Vector3 = (a["pos"] as Vector3) + v * delta
		a["pos"] = p
		# Só perto da altura de alguém (no chão ou em cima da muralha).
		if p.y < HIT_CEILING and hit_test.call(a):
			arrows.remove_at(i)
			continue
		var g: float = float(ground.call(p))
		if p.y <= g + 0.05 or float(a["life"]) > 6.0:
			a["pos"] = Vector3(p.x, g + 0.25, p.z)
			a["stuck"] = true
			a["life"] = 0.0
		i += 1
	_draw()


func _draw() -> void:
	var mm: MultiMesh = multimesh
	var n: int = mini(arrows.size(), MAX)
	for i: int in n:
		var a: Dictionary = arrows[i]
		var v: Vector3 = a["vel"]
		var dir: Vector3 = v.normalized() if v.length_squared() > 0.01 else Vector3.DOWN
		var b: Basis = _basis_along(dir)
		mm.set_instance_transform(i, Transform3D(b, a["pos"]))
	mm.visible_instance_count = n


static func _basis_along(dir: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)
