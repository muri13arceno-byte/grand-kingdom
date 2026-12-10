extends Node3D
## Cena de estilo do M1: estrada de terra, vila de enxaimel (3 casas),
## campo de trigo, colinas em camadas e o castelo da Torre Branca ao fundo.
## Tudo é gerado por código com primitivas + shader toon (sem assets externos).
## Coordenadas: o jogador nasce perto da origem olhando para -Z (o castelo).

const WORLD_LAYER: int = 1
const PLAY_HALF_WIDTH: float = 70.0
const PLAY_NEAR_Z: float = 40.0
const PLAY_FAR_Z: float = -110.0
const SEED: int = 1187

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = SEED
	_build_ground()
	_build_road()
	_build_village()
	_build_field()
	_no_grass.append(Rect2(-28.5, 3.5, 17.0, 17.0))  # pátio de treino (training_yard.gd)
	_no_grass.append(Rect2(-26.5, 23.5, 13.0, 6.5))  # barracão (levas_camp.gd)
	_no_grass.append(Rect2(-7.2, 14.4, 4.4, 3.8))  # mesa do frei (levas_camp.gd)
	_no_grass.append(Rect2(7.0, 17.5, 9.0, 8.0))  # banca da Gunilde (camp_life.gd)
	_no_grass.append(Rect2(-13.0, 27.0, 4.0, 4.0))  # fogueira (camp_life.gd)
	_no_grass.append(Rect2(-54.0, 6.0, 19.0, 12.5))  # curral do Yesun (horse_corral.gd)
	_no_grass.append(Rect2(8.0, 32.0, 4.0, 4.0))  # amarra do cavalo próprio (journey.gd)
	_build_grass()
	_build_trees()
	_build_hills()
	_build_castle()
	_build_clouds()
	_build_bounds()


# ---------------------------------------------------------------- blocos

func _group(node_name: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	add_child(n)
	return n


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return _mesh(parent, m, pos, color, rot)


func _cylinder(parent: Node3D, radius_top: float, radius_bottom: float, height: float,
		pos: Vector3, color: Color, segments: int = 16) -> MeshInstance3D:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = radius_top
	m.bottom_radius = radius_bottom
	m.height = height
	m.radial_segments = maxi(segments, 20)
	m.rings = 1
	return _mesh(parent, m, pos, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color,
		squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 24
	m.rings = 12
	var mi: MeshInstance3D = _mesh(parent, m, pos, color)
	mi.scale = squash
	return mi


func _solid_box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = pos
	body.rotation = rot
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


func _solid_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	parent.add_child(body)
	return body


# ---------------------------------------------------------------- chão e estrada

const GROUND_SHADER: Shader = preload("res://shaders/ground.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://shaders/foliage.gdshader")

## Áreas sem grama alta (casas e campo), como retângulos em XZ.
var _no_grass: Array[Rect2] = []


func _build_ground() -> void:
	var g: Node3D = _group("Ground")
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(600, 600)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter(&"shadow_tint", Palette.SHADOW_TINT)
	mat.set_shader_parameter(&"grass", Palette.GRASS)
	mat.set_shader_parameter(&"grass_dark", Palette.GRASS_DARK)
	mat.set_shader_parameter(&"grass_light", Palette.GRASS_LIGHT)
	mat.set_shader_parameter(&"dirt", Palette.DIRT)
	mat.set_shader_parameter(&"dirt_dark", Palette.DIRT_DARK)
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "GroundMesh"
	ground.mesh = plane
	ground.material_override = mat
	g.add_child(ground)
	_solid_box(g, Vector3(600, 2, 600), Vector3(0, -1, 0))


## Curva suave da estrada: x em função de z (igual em shaders/ground.gdshader).
func _road_x(z: float) -> float:
	return sin(z * 0.035) * 6.0


func _foliage_material(blade_height: float, sway: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter(&"shadow_tint", Palette.SHADOW_TINT)
	mat.set_shader_parameter(&"blade_height", blade_height)
	mat.set_shader_parameter(&"sway", sway)
	return mat


func _multimesh(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D],
		colors: PackedColorArray) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		# COLOR chega ao shader sem conversão: passar já em linear.
		mm.set_instance_color(i, colors[i].srgb_to_linear())
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


func _grass_ok(p: Vector3, road_gap: float) -> bool:
	if absf(p.x - _road_x(p.z)) < road_gap:
		return false
	for r: Rect2 in _no_grass:
		if r.has_point(Vector2(p.x, p.z)):
			return false
	return true


func _build_grass() -> void:
	# Tufos de grama, flores e pedrinhas espalhados (MultiMesh: barato).
	var g: Node3D = _group("Grass")
	var blade: PrismMesh = PrismMesh.new()
	blade.size = Vector3(0.16, 0.55, 0.03)
	blade.material = _foliage_material(0.55, 0.07)
	var xf: Array[Transform3D] = []
	var cols: PackedColorArray = PackedColorArray()
	var tones: Array[Color] = [Palette.GRASS, Palette.GRASS_DARK, Palette.GRASS_LIGHT, Palette.LEAF]
	var tries: int = 0
	while xf.size() < 9000 and tries < 30000:
		tries += 1
		# Mais grama perto do caminho do jogador, menos longe.
		var p: Vector3 = Vector3(_rng.randf_range(-68, 68), 0, _rng.randf_range(-108, 38))
		if absf(p.x) > 30.0 and _rng.randf() < 0.5:
			continue
		if not _grass_ok(p, 2.4):
			continue
		# Cada tufo = 3 folhas abertas em leque.
		var tone: Color = tones[_rng.randi() % tones.size()]
		var yaw: float = _rng.randf() * TAU
		var hgt: float = _rng.randf_range(0.6, 1.3)
		for k: int in 3:
			var b: Basis = Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), yaw + k * 2.1, _rng.randf_range(-0.35, 0.35)))
			b = b.scaled(Vector3(1, hgt, 1))
			xf.append(Transform3D(b, p + Vector3(_rng.randf_range(-0.12, 0.12), 0.27 * hgt, _rng.randf_range(-0.12, 0.12))))
			cols.append(tone.lerp(Color.WHITE, _rng.randf_range(0.0, 0.08)))
	_multimesh(g, "Blades", blade, xf, cols)
	# Flores pequenas (branco, amarelo, lilás e vermelho-suave).
	var flower: SphereMesh = SphereMesh.new()
	flower.radius = 0.09
	flower.height = 0.12
	flower.radial_segments = 8
	flower.rings = 4
	flower.material = _foliage_material(0.12, 0.05)
	var fxf: Array[Transform3D] = []
	var fcols: PackedColorArray = PackedColorArray()
	var petals: Array[Color] = [Palette.FLOWER_WHITE, Palette.FLOWER_YELLOW, Palette.FLOWER_LILAC, Palette.FLOWER_RED]
	for patch: int in 70:
		var c: Vector3 = Vector3(_rng.randf_range(-60, 60), 0, _rng.randf_range(-100, 34))
		var col: Color = petals[_rng.randi() % petals.size()]
		for k: int in 14:
			var p: Vector3 = c + Vector3(_rng.randf_range(-1.8, 1.8), 0, _rng.randf_range(-1.8, 1.8))
			if not _grass_ok(p, 2.6):
				continue
			fxf.append(Transform3D(Basis.IDENTITY, p + Vector3(0, _rng.randf_range(0.18, 0.35), 0)))
			fcols.append(col)
	_multimesh(g, "Flowers", flower, fxf, fcols)


func _build_road() -> void:
	# A estrada em si é pintada pelo shader do chão; aqui ficam as pedrinhas da beira.
	var g: Node3D = _group("Road")
	var pebble: SphereMesh = SphereMesh.new()
	pebble.radius = 0.5
	pebble.height = 0.6
	pebble.radial_segments = 8
	pebble.rings = 4
	pebble.material = Toon.material(Palette.STONE)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pebble
	var xf: Array[Transform3D] = []
	var z: float = PLAY_NEAR_Z
	while z > PLAY_FAR_Z - 20.0:
		z -= _rng.randf_range(1.5, 4.0)
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		var p: Vector3 = Vector3(_road_x(z) + side * _rng.randf_range(2.2, 2.8), 0.02, z)
		var s: float = _rng.randf_range(0.25, 0.6)
		var b: Basis = Basis.from_euler(Vector3(0, _rng.randf() * TAU, 0)).scaled(Vector3(s * 1.3, s * 0.6, s))
		xf.append(Transform3D(b, p))
	mm.instance_count = xf.size()
	for i: int in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Pebbles"
	mmi.multimesh = mm
	g.add_child(mmi)


# ---------------------------------------------------------------- vila

func _build_village() -> void:
	var g: Node3D = _group("Village")
	# Três casas de enxaimel na beira da estrada.
	_house(g, Vector3(_road_x(-14) - 9.0, 0, -14), PI * 0.5 + 0.15, Palette.ROOF_RED, Vector2(6.5, 5.0))
	_house(g, Vector3(_road_x(-24) + 9.5, 0, -24), -PI * 0.5 - 0.2, Palette.ROOF_PURPLE, Vector2(7.5, 5.5))
	_house(g, Vector3(_road_x(-38) - 10.0, 0, -38), PI * 0.5 - 0.1, Palette.ROOF_RED, Vector2(5.5, 4.5))
	# Carroça parada na frente da segunda casa.
	_cart(g, Vector3(_road_x(-20) + 4.2, 0, -19), 0.4)


func _house(parent: Node3D, pos: Vector3, yaw: float, roof_color: Color, footprint: Vector2) -> void:
	var h: Node3D = Node3D.new()
	h.name = "House%d" % (parent.get_child_count() + 1)
	h.position = pos
	h.rotation.y = yaw
	h.add_to_group(&"house")
	parent.add_child(h)
	var w: float = footprint.x
	var d: float = footprint.y
	var wall_h: float = 3.6
	var r: float = maxf(w, d) * 0.5 + 1.2
	_no_grass.append(Rect2(pos.x - r, pos.z - r, r * 2.0, r * 2.0))
	# Base de pedra e parede de reboco.
	_box(h, Vector3(w + 0.2, 0.6, d + 0.2), Vector3(0, 0.3, 0), Palette.STONE_DARK)
	_box(h, Vector3(w, wall_h, d), Vector3(0, 0.6 + wall_h * 0.5, 0), Palette.PLASTER)
	# Vigas do enxaimel (frente e fundos: face Z; laterais: face X).
	var top: float = 0.6 + wall_h
	var t: float = 0.18
	for face: float in [-1.0, 1.0]:
		var zf: float = face * (d * 0.5 + 0.03)
		for x: float in [-w * 0.5 + 0.1, -w / 6.0, w / 6.0, w * 0.5 - 0.1]:
			_box(h, Vector3(t, wall_h, 0.08), Vector3(x, 0.6 + wall_h * 0.5, zf), Palette.TIMBER)
		for y: float in [0.7, 0.6 + wall_h * 0.5, top - 0.1]:
			_box(h, Vector3(w, t, 0.08), Vector3(0, y, zf), Palette.TIMBER)
		# Mãos-francesas em X nos painéis das pontas.
		var brace_len: float = sqrt(pow(w / 3.0 - 0.2, 2) + pow(wall_h * 0.5, 2))
		var ang: float = atan2(wall_h * 0.5, w / 3.0 - 0.2)
		for px: float in [-w / 3.0, w / 3.0]:
			_box(h, Vector3(brace_len, t * 0.8, 0.06), Vector3(px, 0.6 + wall_h * 0.25, zf), Palette.TIMBER, Vector3(0, 0, ang))
			_box(h, Vector3(brace_len, t * 0.8, 0.06), Vector3(px, 0.6 + wall_h * 0.25, zf), Palette.TIMBER, Vector3(0, 0, -ang))
		var xf: float = face * (w * 0.5 + 0.03)
		for z: float in [-d * 0.5 + 0.1, 0.0, d * 0.5 - 0.1]:
			_box(h, Vector3(0.08, wall_h, t), Vector3(xf, 0.6 + wall_h * 0.5, z), Palette.TIMBER)
		for y: float in [0.7, 0.6 + wall_h * 0.5, top - 0.1]:
			_box(h, Vector3(0.08, t, d), Vector3(xf, y, 0), Palette.TIMBER)
	# Porta e janelas na frente (+Z local; o yaw vira a frente para a estrada).
	_box(h, Vector3(1.1, 2.0, 0.12), Vector3(0, 1.6, d * 0.5 + 0.06), Palette.TIMBER)
	for wx: float in [-w * 0.33, w * 0.33]:
		_box(h, Vector3(0.9, 0.8, 0.1), Vector3(wx, 3.2, d * 0.5 + 0.06), Palette.VALDORIA_BLUE)
		_box(h, Vector3(1.1, 0.12, 0.2), Vector3(wx, 2.75, d * 0.5 + 0.1), Palette.WOOD)
	# Telhado de duas águas (cumeeira ao longo de X).
	var roof: PrismMesh = PrismMesh.new()
	roof.size = Vector3(d + 1.2, 2.8, w + 1.0)
	_mesh(h, roof, Vector3(0, top + 1.4, 0), roof_color, Vector3(0, PI * 0.5, 0))
	# Chaminé.
	_box(h, Vector3(0.7, 2.0, 0.7), Vector3(w * 0.28, top + 2.0, -d * 0.18), Palette.STONE)
	# Colisão: corpo da casa + telhado aproximado.
	_solid_box(h, Vector3(w + 0.2, top, d + 0.2), Vector3(0, top * 0.5, 0))
	_solid_box(h, Vector3(w + 1.0, 2.8, d + 1.2), Vector3(0, top + 1.4, 0))


func _cart(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var c: Node3D = Node3D.new()
	c.name = "Cart"
	c.position = pos
	c.rotation.y = yaw
	parent.add_child(c)
	_no_grass.append(Rect2(pos.x - 2.0, pos.z - 2.0, 4.0, 4.0))
	_box(c, Vector3(1.6, 0.5, 2.6), Vector3(0, 0.95, 0), Palette.WOOD)
	for sx: float in [-0.9, 0.9]:
		var wheel: MeshInstance3D = _cylinder(c, 0.55, 0.55, 0.15, Vector3(sx, 0.55, 0.3), Palette.TIMBER)
		wheel.rotation.z = PI * 0.5
	_box(c, Vector3(0.1, 0.1, 2.2), Vector3(-0.4, 0.8, 2.2), Palette.WOOD)
	_box(c, Vector3(0.1, 0.1, 2.2), Vector3(0.4, 0.8, 2.2), Palette.WOOD)
	_solid_box(c, Vector3(1.8, 1.4, 2.8), Vector3(0, 0.7, 0))


# ---------------------------------------------------------------- campo

func _build_field() -> void:
	var g: Node3D = _group("Field")
	var origin: Vector3 = Vector3(20, 0, -2)
	var size: Vector2 = Vector2(26, 26)
	var soil: BoxMesh = BoxMesh.new()
	soil.size = Vector3(size.x, 0.06, size.y)
	_mesh(g, soil, origin + Vector3(0, 0.02, 0), Palette.DIRT_DARK)
	_no_grass.append(Rect2(origin.x - size.x * 0.5 - 1.0, origin.z - size.y * 0.5 - 1.0, size.x + 2.0, size.y + 2.0))
	# Trigo: um MultiMesh só (barato mesmo com milhares de hastes), com balanço do vento.
	var stalk: PrismMesh = PrismMesh.new()
	stalk.size = Vector3(0.14, 1.0, 0.05)
	stalk.material = _foliage_material(1.0, 0.1)
	var xf: Array[Transform3D] = []
	var cols: PackedColorArray = PackedColorArray()
	var rows: int = 40
	var per_row: int = 60
	for r: int in rows:
		for k: int in per_row:
			var x: float = -size.x * 0.5 + (r + 0.5) * size.x / rows + _rng.randf_range(-0.1, 0.1)
			var z: float = -size.y * 0.5 + (k + 0.5) * size.y / per_row + _rng.randf_range(-0.1, 0.1)
			var hgt: float = _rng.randf_range(0.8, 1.15)
			for leaf: int in 2:
				var basis: Basis = Basis.from_euler(Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12)))
				basis = basis.scaled(Vector3(1, hgt, 1))
				xf.append(Transform3D(basis, origin + Vector3(x, hgt * 0.5, z)))
				cols.append(Palette.WHEAT.lerp(Palette.WHEAT_DARK, _rng.randf_range(0.0, 0.5)))
	_multimesh(g, "Wheat", stalk, xf, cols)
	# Cerca em volta (com abertura do lado da estrada).
	var hx: float = size.x * 0.5 + 0.8
	var hz: float = size.y * 0.5 + 0.8
	_fence(g, origin + Vector3(-hx, 0, -hz), origin + Vector3(hx, 0, -hz))
	_fence(g, origin + Vector3(hx, 0, -hz), origin + Vector3(hx, 0, hz))
	_fence(g, origin + Vector3(hx, 0, hz), origin + Vector3(-hx, 0, hz))
	_fence(g, origin + Vector3(-hx, 0, hz), origin + Vector3(-hx, 0, 3))
	_fence(g, origin + Vector3(-hx, 0, -3), origin + Vector3(-hx, 0, -hz))


func _fence(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var dir: Vector3 = (b - a).normalized()
	var yaw: float = atan2(dir.x, dir.z)
	var posts: int = maxi(2, int(length / 2.5) + 1)
	for p: int in posts:
		var at: Vector3 = a.lerp(b, float(p) / float(posts - 1))
		_box(parent, Vector3(0.2, 1.2, 0.2), at + Vector3(0, 0.6, 0), Palette.WOOD)
	var mid: Vector3 = (a + b) * 0.5
	for y: float in [0.5, 0.95]:
		_box(parent, Vector3(0.08, 0.12, length), mid + Vector3(0, y, 0), Palette.WOOD, Vector3(0, yaw, 0))
	_solid_box(parent, Vector3(0.3, 1.2, length), mid + Vector3(0, 0.6, 0), Vector3(0, yaw, 0))


# ---------------------------------------------------------------- árvores e colinas

## Copas das árvores, para a cor mudar com a estação (M6).
var leaf_meshes: Array[MeshInstance3D] = []
const AUTUMN_LEAVES: Array[Color] = [Color("#E0892F"), Color("#D9A13B"), Color("#B8452E"), Color("#E3C04A")]
const WINTER_LEAF: Color = Color("#7E7466")


func _leaf(mi: MeshInstance3D, turn: float) -> void:
	mi.set_meta(&"leaf_base", (mi.material_override as ShaderMaterial).get_shader_parameter(&"albedo"))
	mi.set_meta(&"leaf_turn", turn)
	leaf_meshes.append(mi)


## Copas pela estação. t (0..1) = quanto da estação já passou: no começo do
## outono só algumas árvores amarelam; no fim, quase todas.
func apply_season(season: StringName, t: float) -> void:
	for mi: MeshInstance3D in leaf_meshes:
		var base: Color = mi.get_meta(&"leaf_base")
		var turn: float = mi.get_meta(&"leaf_turn")
		var c: Color = base
		match season:
			&"primavera":
				c = base.lightened(0.1)
			&"verao":
				c = base.darkened(0.06)
			&"outono":
				if turn < 0.25 + t * 0.7:
					c = AUTUMN_LEAVES[int(turn * 97.0) % AUTUMN_LEAVES.size()].lerp(base, 0.12)
			&"inverno":
				c = WINTER_LEAF.lerp(base, turn * 0.2)
		mi.material_override = Toon.material(c)

func _build_trees() -> void:
	var g: Node3D = _group("Trees")
	var placed: int = 0
	var tries: int = 0
	while placed < 28 and tries < 400:
		tries += 1
		var p: Vector3 = Vector3(_rng.randf_range(-62, 62), 0, _rng.randf_range(-100, 32))
		if absf(p.x - _road_x(p.z)) < 6.0:
			continue
		if p.x > 4.0 and p.x < 36.0 and p.z > -18.0 and p.z < 14.0:
			continue  # campo de trigo
		if absf(p.x) < 22.0 and p.z < -6.0 and p.z > -46.0:
			continue  # casas
		if p.x > -32.0 and p.x < -8.0 and p.z > 0.0 and p.z < 24.0:
			continue  # pátio de treino (training_yard.gd)
		if p.x > -30.0 and p.x < 0.0 and p.z > 4.0 and p.z < 34.0:
			continue  # acampamento das levas (levas_camp.gd)
		if p.x > 4.0 and p.x < 18.0 and p.z > 15.0 and p.z < 32.0:
			continue  # banca da Gunilde e posto do guarda (camp_life.gd)
		if p.x > -58.0 and p.x < -32.0 and p.z > 2.0 and p.z < 22.0:
			continue  # curral do Yesun (horse_corral.gd)
		var s: float = _rng.randf_range(0.8, 1.3)
		var leaf: Color = Palette.LEAF.lerp(Palette.GRASS_LIGHT, _rng.randf_range(0.0, 0.4))
		var trunk: MeshInstance3D = _cylinder(g, 0.2 * s, 0.38 * s, 2.8 * s, p + Vector3(0, 1.4 * s, 0), Palette.WOOD, 10)
		trunk.rotation.z = _rng.randf_range(-0.06, 0.06)
		# Copa feita de várias bolas sobrepostas (forma de nuvem, mais viva).
		var turn: float = _rng.randf()
		_leaf(_sphere(g, 1.7 * s, p + Vector3(0, 3.4 * s, 0), leaf.darkened(0.12)), turn)
		for k: int in 5:
			var a: float = k * TAU / 5.0 + _rng.randf() * 0.5
			var off: Vector3 = Vector3(cos(a) * 1.15, _rng.randf_range(0.0, 0.9), sin(a) * 1.15) * s
			_leaf(_sphere(g, _rng.randf_range(0.85, 1.15) * s, p + Vector3(0, 3.5 * s, 0) + off, leaf), turn)
		_leaf(_sphere(g, 1.1 * s, p + Vector3(0.1, 4.7 * s, 0.1), leaf.lightened(0.08)), turn)
		_solid_cylinder(g, 0.4 * s, 3.0 * s, p + Vector3(0, 1.5 * s, 0))
		placed += 1


func _build_hills() -> void:
	var g: Node3D = _group("Hills")
	# Três camadas: perto (verde), meio, longe (azulado pela névoa).
	var layers: Array[Dictionary] = [
		{"z": -140.0, "color": Palette.GRASS, "r": 28.0, "h": 0.35, "count": 7},
		{"z": -175.0, "color": Palette.GRASS_DARK, "r": 40.0, "h": 0.4, "count": 6},
		{"z": -240.0, "color": Palette.HILL_FAR, "r": 60.0, "h": 0.45, "count": 6},
	]
	for layer: Dictionary in layers:
		var n: int = layer["count"]
		for k: int in n:
			var x: float = lerpf(-170.0, 170.0, float(k) / float(n - 1)) + _rng.randf_range(-12, 12)
			var r: float = layer["r"] * _rng.randf_range(0.8, 1.2)
			_sphere(g, r, Vector3(x, 0, layer["z"] + _rng.randf_range(-10, 10)), layer["color"],
					Vector3(1.0, layer["h"], 0.8))
	# Colinas laterais fechando o vale.
	for side: float in [-1.0, 1.0]:
		for k: int in 4:
			_sphere(g, 30.0, Vector3(side * 105.0, 0, 20.0 - k * 45.0), Palette.GRASS_DARK, Vector3(0.8, 0.35, 1.0))


func _build_castle() -> void:
	# Castelo da Torre Branca (Aldermarch) no alto de uma colina, ao fundo.
	var c: Node3D = _group("Castle")
	c.position = Vector3(18, 0, -165)
	_sphere(c, 38.0, Vector3(0, -6, 0), Palette.GRASS, Vector3(1.0, 0.42, 0.9))
	var base_y: float = 9.0
	var wall_h: float = 9.0
	var half: float = 16.0
	# Muralhas.
	for side: Vector3 in [Vector3(0, 0, half), Vector3(0, 0, -half)]:
		_box(c, Vector3(half * 2.0, wall_h, 2.0), side + Vector3(0, base_y + wall_h * 0.5, 0), Palette.STONE)
	for side: Vector3 in [Vector3(half, 0, 0), Vector3(-half, 0, 0)]:
		_box(c, Vector3(2.0, wall_h, half * 2.0), side + Vector3(0, base_y + wall_h * 0.5, 0), Palette.STONE)
	# Ameias na muralha da frente.
	for k: int in 11:
		_box(c, Vector3(1.2, 1.2, 2.2), Vector3(-half + 1.5 + k * 2.9, base_y + wall_h + 0.6, half), Palette.STONE)
	# Portão.
	_box(c, Vector3(4.0, 5.0, 0.4), Vector3(0, base_y + 2.5, half + 1.05), Palette.TIMBER)
	# Torres redondas com telhado cônico azul de Valdória.
	for corner: Vector3 in [Vector3(half, 0, half), Vector3(-half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]:
		_cylinder(c, 3.2, 3.6, 14.0, corner + Vector3(0, base_y + 7.0, 0), Palette.STONE)
		_cylinder(c, 0.0, 4.2, 6.0, corner + Vector3(0, base_y + 17.0, 0), Palette.VALDORIA_BLUE)
		_flag(c, corner + Vector3(0, base_y + 20.0, 0))
	# A Torre Branca (torre de menagem).
	_cylinder(c, 4.2, 4.8, 26.0, Vector3(0, base_y + 13.0, -3), Palette.TOWER_WHITE)
	_cylinder(c, 0.0, 5.6, 9.0, Vector3(0, base_y + 30.5, -3), Palette.VALDORIA_BLUE)
	_flag(c, Vector3(0, base_y + 35.0, -3), 1.6)


func _flag(parent: Node3D, base: Vector3, scale_f: float = 1.0) -> void:
	_box(parent, Vector3(0.2, 4.0, 0.2) * scale_f, base + Vector3(0, 2.0, 0) * scale_f, Palette.TIMBER)
	_box(parent, Vector3(2.6, 1.6, 0.08) * scale_f, base + Vector3(1.4, 3.1, 0) * scale_f, Palette.VALDORIA_BLUE)
	_box(parent, Vector3(0.7, 0.7, 0.1) * scale_f, base + Vector3(1.4, 3.1, 0) * scale_f, Palette.VALDORIA_SILVER)


func _build_clouds() -> void:
	var g: Node3D = _group("Clouds")
	for k: int in 9:
		var center: Vector3 = Vector3(_rng.randf_range(-200, 200), _rng.randf_range(55, 80), _rng.randf_range(-320, -120))
		for b: int in 4:
			var r: float = _rng.randf_range(6.0, 11.0)
			_sphere(g, r, center + Vector3(b * 8.0 - 12.0, _rng.randf_range(-2, 3), _rng.randf_range(-3, 3)),
					Color.WHITE, Vector3(1.0, 0.6, 0.8))


func _build_bounds() -> void:
	# Paredes invisíveis da área jogável do M1.
	var g: Node3D = _group("Bounds")
	var depth: float = PLAY_NEAR_Z - PLAY_FAR_Z
	var mid_z: float = (PLAY_NEAR_Z + PLAY_FAR_Z) * 0.5
	_solid_box(g, Vector3(1, 20, depth), Vector3(-PLAY_HALF_WIDTH, 10, mid_z))
	_solid_box(g, Vector3(1, 20, depth), Vector3(PLAY_HALF_WIDTH, 10, mid_z))
	_solid_box(g, Vector3(PLAY_HALF_WIDTH * 2.0, 20, 1), Vector3(0, 10, PLAY_NEAR_Z))
	_solid_box(g, Vector3(PLAY_HALF_WIDTH * 2.0, 20, 1), Vector3(0, 10, PLAY_FAR_Z))
