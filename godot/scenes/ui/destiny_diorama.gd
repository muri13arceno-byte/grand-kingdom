class_name DestinyDiorama
extends Node3D
## Cena 3D de cada destino (M10), montada por código num mundo próprio e
## desenhada como gravura (shaders/engraving.gdshader) pela DestinyScreen.
## O protagonista é o corpo da ficha de quem jogou; o resto (castelo, banca,
## túmulo, mata...) são peças simples que a gravura transforma em traço.

const SWORD: WeaponData = preload("res://data/weapons/espada_curta.tres")
const LANCE: WeaponData = preload("res://data/weapons/lanca_freixo.tres")

var scene_id: StringName = &"arado"
var camera: Camera3D
var hero: PlayerModel
var _models: Array[PlayerModel] = []
var _horses: Array[HorseModel] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1187


## Monta a cena do destino (apaga a anterior).
func build(id: StringName, sheet: CharacterSheet) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_models.clear()
	_horses.clear()
	scene_id = id
	_rng.seed = hash([String(id), 1187])
	_light_and_sky()
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 38.0
	add_child(camera)
	camera.add_child(ScreenOutline.new())
	_ground(Color("#8A8A62"))
	match id:
		&"castelo": _scene_castle(sheet)
		&"cavaleiro": _scene_knight(sheet)
		&"mercenario": _scene_mercenary(sheet)
		&"banca": _scene_stall(sheet)
		&"aldeia": _scene_village(sheet)
		&"tumulo": _scene_grave(sheet)
		&"vala": _scene_mud(sheet)
		&"mata": _scene_forest(sheet)
		_: _scene_plough(sheet)


func _process(delta: float) -> void:
	for m: PlayerModel in _models:
		if is_instance_valid(m):
			m.animate(delta, 0.0, true)
	for h: HorseModel in _horses:
		if is_instance_valid(h):
			h.animate(delta, 0.0, HorseRules.Gait.HALT)


func _look(from: Vector3, at: Vector3, fov: float = 38.0) -> void:
	camera.position = from
	camera.fov = fov
	camera.look_at_from_position(from, at, Vector3.UP)


# ---------------------------------------------------------------- luz e chão

func _light_and_sky() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(-48.0), 0.0)
	add_child(sun)
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.97, 0.95, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.82)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.96, 0.94, 0.9)
	env.fog_density = 0.009
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)


func _ground(color: Color) -> void:
	var g: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(240, 240)
	g.mesh = plane
	g.material_override = _mat(color)
	add_child(g)


func _mat(color: Color) -> Material:
	return PlayerModel.material(color)


func _mesh(mesh: Mesh, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = sc
	mi.material_override = _mat(color)
	add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return _mesh(b, pos, color, rot)


func _cyl(top: float, bottom: float, h: float, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, seg: int = 20) -> MeshInstance3D:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return _mesh(c, pos, color, rot)


func _ball(r: float, pos: Vector3, color: Color, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return _mesh(s, pos, color, Vector3.ZERO, squash)


func _hill(pos: Vector3, r: float, h: float, color: Color = Color("#7C8456")) -> void:
	_ball(r, pos, color, Vector3(1.0, h / r, 0.8))


func _tree(pos: Vector3, s: float = 1.0, pine: bool = false) -> void:
	_cyl(0.12 * s, 0.18 * s, 1.6 * s, pos + Vector3(0, 0.8 * s, 0), Color("#5A3E2A"))
	if pine:
		for k: int in 3:
			_cyl(0.0, (1.3 - k * 0.32) * s, 1.5 * s, pos + Vector3(0, (1.6 + k * 0.85) * s, 0), Color("#3E5A34"))
	else:
		_ball(1.1 * s, pos + Vector3(0, 2.3 * s, 0), Color("#4F6B3A"), Vector3(1.0, 0.9, 1.0))
		_ball(0.8 * s, pos + Vector3(0.6 * s, 2.0 * s, 0.3 * s), Color("#58773F"))


func _banner(pos: Vector3, h: float = 4.0, color: Color = Palette.VALDORIA_BLUE, droop: bool = false) -> void:
	_cyl(0.05, 0.06, h, pos + Vector3(0, h * 0.5, 0), Color("#5A3E2A"), Vector3.ZERO, 8)
	var cloth_h: float = 1.4
	var at: Vector3 = pos + Vector3(0.45, h - cloth_h * 0.5 - 0.1, 0) if not droop else pos + Vector3(0.12, h * 0.55, 0)
	_box(Vector3(0.85, cloth_h, 0.04), at, color, Vector3(0, 0, -0.1 if not droop else 0.0))
	_box(Vector3(0.85, 0.12, 0.05), at + Vector3(0, cloth_h * 0.35, 0.01), Palette.VALDORIA_SILVER)


func _house(pos: Vector3, yaw: float, w: float = 4.0, d: float = 3.4) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	add_child(g)
	var wall: MeshInstance3D = _box(Vector3(w, 2.6, d), Vector3(0, 1.3, 0), Color("#E9DFC8"))
	wall.reparent(g, false)
	for x: float in [-w * 0.5 + 0.1, 0.0, w * 0.5 - 0.1]:
		_box(Vector3(0.16, 2.6, 0.06), Vector3(x, 1.3, d * 0.5 + 0.02), Color("#5A3E2A")).reparent(g, false)
	_box(Vector3(w, 0.16, 0.06), Vector3(0, 1.4, d * 0.5 + 0.02), Color("#5A3E2A")).reparent(g, false)
	_box(Vector3(0.9, 1.6, 0.08), Vector3(-w * 0.22, 0.8, d * 0.5 + 0.04), Color("#4A3322")).reparent(g, false)
	var roof: PrismMesh = PrismMesh.new()
	roof.size = Vector3(w + 0.6, 1.8, d + 0.6)
	_mesh(roof, Vector3(0, 3.5, 0), Color("#8E5B3C")).reparent(g, false)


func _tent(pos: Vector3, yaw: float, color: Color = Color("#D9CDB2")) -> void:
	var p: PrismMesh = PrismMesh.new()
	p.size = Vector3(3.0, 2.2, 3.6)
	_mesh(p, pos + Vector3(0, 1.1, 0), color, Vector3(0, yaw, 0))


func _crate(pos: Vector3, s: float = 0.7) -> void:
	_box(Vector3(s, s, s), pos + Vector3(0, s * 0.5, 0), Color("#8C6A44"), Vector3(0, _rng.randf_range(-0.4, 0.4), 0))


func _barrel(pos: Vector3) -> void:
	_cyl(0.34, 0.34, 0.9, pos + Vector3(0, 0.45, 0), Color("#7A5636"))
	_cyl(0.36, 0.36, 0.06, pos + Vector3(0, 0.2, 0), Color("#3A3330"))
	_cyl(0.36, 0.36, 0.06, pos + Vector3(0, 0.7, 0), Color("#3A3330"))


func _coins(pos: Vector3, n: int) -> void:
	for i: int in n:
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf() * 0.35
		_cyl(0.06, 0.06, 0.02, pos + Vector3(cos(a) * r, 0.02 + (i % 4) * 0.022, sin(a) * r), Color("#D9A13B"),
			Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2)), 10)


func _cross(pos: Vector3, h: float = 1.6) -> void:
	_box(Vector3(0.22, h, 0.18), pos + Vector3(0, h * 0.5, 0), Color("#6E6A62"))
	_box(Vector3(0.9, 0.2, 0.18), pos + Vector3(0, h * 0.72, 0), Color("#6E6A62"))


func _sword_in_ground(pos: Vector3, tilt: float = 0.08) -> void:
	_box(Vector3(0.08, 1.0, 0.02), pos + Vector3(0, 0.5, 0), Color("#C9CCD2"), Vector3(0, 0, tilt))
	_box(Vector3(0.42, 0.06, 0.06), pos + Vector3(-tilt * 1.0, 1.02, 0), Color("#5A4632"), Vector3(0, 0, tilt))
	_cyl(0.03, 0.03, 0.26, pos + Vector3(-tilt * 1.15, 1.17, 0), Color("#4A3322"), Vector3(0, 0, tilt), 8)
	_ball(0.05, pos + Vector3(-tilt * 1.3, 1.32, 0), Color("#8E7A4A"))


func _castle(pos: Vector3, s: float = 1.0) -> void:
	var stone: Color = Color("#8E887C")
	_box(Vector3(12, 4.5, 3) * s, pos + Vector3(0, 2.25, 0) * s, stone)
	for i: int in 7:
		_box(Vector3(0.9, 0.8, 3.1) * s, pos + Vector3(-5.4 + i * 1.8, 4.9, 0) * s, stone)
	for x: float in [-6.5, 6.5]:
		_cyl(1.5 * s, 1.7 * s, 7.5 * s, pos + Vector3(x, 3.75, 0) * s, stone)
		_cyl(0.0, 1.9 * s, 2.6 * s, pos + Vector3(x, 8.8, 0) * s, Color("#6E4A3A"))
	_cyl(2.0 * s, 2.2 * s, 10.0 * s, pos + Vector3(0, 5.0, -3.5) * s, stone)
	_cyl(0.0, 2.5 * s, 3.2 * s, pos + Vector3(0, 11.6, -3.5) * s, Color("#6E4A3A"))
	_box(Vector3(2.2, 3.0, 0.3) * s, pos + Vector3(0, 1.5, 1.55) * s, Color("#3A2A20"))
	_banner(pos + Vector3(0, 13.0, -3.5) * s, 2.5 * s)


## Gente: o protagonista (sheet) ou um figurante.
func _person(sheet: CharacterSheet, pos: Vector3, yaw: float, gear: bool = false) -> PlayerModel:
	var m: PlayerModel = PlayerModel.new()
	m.sheet = sheet
	m.position = pos
	m.rotation.y = yaw
	if gear:
		m.head_gear = Battle._helmet(0)
		m.body_gear = Battle._gambeson(0)
	add_child(m)
	_models.append(m)
	return m


## Arma na mão (pose de guarda por IK, a arma do jogo).
func _arm(m: PlayerModel, weapon: WeaponData, shield: bool, stance: float = 1.0) -> void:
	var f: Fighter = Fighter.new()
	f.name = "Fighter"
	f.weapon = weapon
	if shield:
		f.shield = ItemCatalog.get_item(&"escudo_redondo")
	m.add_child(f)
	f.remove_from_group(Fighter.GROUP)
	var poser: CombatPoser = m.enable_combat(f)
	poser.stance_target = stance
	m.set_stance(stance)


func _extra(i: int, soldier: bool) -> CharacterSheet:
	var hair: Array[StringName] = [&"castanho", &"preto", &"ruivo", &"loiro_claro", &"grisalho"]
	var skin: Array[StringName] = [&"clara", &"rosada", &"trigueira", &"morena", &"parda"]
	var styles: Array[StringName] = [&"curto", &"raspado", &"longo", &"careca", &"curto"]
	var s: CharacterSheet = RegionStage.npc(&"masculino" if i % 3 != 2 else &"feminino", 20 + (i * 7) % 30,
		0.2 - (i % 3) * 0.2, [&"forte", &"medio", &"magro"][i % 3], [&"quadrado", &"oval", &"redondo"][i % 3],
		&"castanho", skin[i % 5], styles[i % 5] if i % 3 != 2 else &"coque", hair[i % 5],
		&"soldado" if soldier else &"campones", "")
	if i % 3 != 2:
		s.beard = [&"cheia", &"por_fazer", &"nenhuma"][i % 3]
	return s


func _horse(pos: Vector3, yaw: float, coat: Color = Color("#6B4A33")) -> HorseModel:
	var h: HorseModel = HorseModel.new()
	h.hoof_sounds = false
	h.coat = coat
	h.position = pos
	h.rotation.y = yaw
	add_child(h)
	_horses.append(h)
	return h


# ---------------------------------------------------------------- os destinos

func _scene_castle(sheet: CharacterSheet) -> void:
	_hill(Vector3(0, -2, -26), 22.0, 8.0)
	_castle(Vector3(0, 5.2, -26), 1.0)
	_hill(Vector3(-30, -3, -40), 20.0, 9.0, Color("#8C9364"))
	_hill(Vector3(32, -3, -38), 22.0, 8.0, Color("#8C9364"))
	hero = _person(sheet, Vector3(0, 0, 0), 0.0, true)
	_arm(hero, SWORD, true, 1.0)
	for i: int in 4:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var row: float = float(i / 2)
		var p: PlayerModel = _person(_extra(i, false), Vector3(side * (1.7 + row * 1.1), 0, 1.6 + row * 0.9), side * 0.5 + PI, false)
		p.set_crouch(true)
	_banner(Vector3(-2.6, 0, -1.2), 4.4)
	_banner(Vector3(2.6, 0, -1.2), 4.4)
	_tree(Vector3(-9, 0, -6), 1.2)
	_tree(Vector3(9.5, 0, -7), 1.4)
	_look(Vector3(0.8, 1.5, 4.8), Vector3(0, 2.8, -6.0), 50.0)


func _scene_knight(sheet: CharacterSheet) -> void:
	_hill(Vector3(-24, -3, -34), 22.0, 9.0)
	_hill(Vector3(26, -3, -40), 24.0, 10.0, Color("#8C9364"))
	var h: HorseModel = _horse(Vector3(0, 0, 0), 0.5, Color("#E6E0D4"))
	hero = _person(sheet, Vector3.ZERO, 0.5, true)
	hero.set_riding(true)
	_arm(hero, LANCE, true, 1.0)
	_seat_later(hero, h)
	_tent(Vector3(-5.5, 0, -6), 0.3, Color("#E7DCC4"))
	_tent(Vector3(5.0, 0, -8), -0.4, Color("#D4C29E"))
	_banner(Vector3(-2.8, 0, -3.5), 5.0)
	_banner(Vector3(3.2, 0, -3.0), 5.0, Color("#7A2E2E"))
	for i: int in 3:
		_person(_extra(i + 3, true), Vector3(-3.6 + i * 3.4, 0, -1.6 - (i % 2) * 0.8), PI * 0.08, true)
	_look(Vector3(1.4, 1.9, 6.6), Vector3(0, 1.8, 0.0), 40.0)


## O cavaleiro senta na sela depois que os dois montaram o esqueleto.


func _seat_later(m: PlayerModel, h: HorseModel) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(m) or not is_instance_valid(h):
		return
	m.animate(0.0, 0.0, true)  # delta 0: a pose montada entra inteira antes de medir
	await get_tree().process_frame
	if not is_instance_valid(m) or not is_instance_valid(h):
		return
	var pelvis: Vector3 = m.basis * m.pelvis_local()
	m.position = h.seat_global() - global_position - pelvis


func _scene_mercenary(sheet: CharacterSheet) -> void:
	_hill(Vector3(0, -1.2, -2), 6.0, 1.6, Color("#8A8A62"))
	_hill(Vector3(-26, -3, -38), 22.0, 9.0)
	_hill(Vector3(22, -3, -36), 20.0, 8.0, Color("#8C9364"))
	hero = _person(sheet, Vector3(0, 0.25, 0), -0.25, true)
	_arm(hero, SWORD, false, 1.0)
	_crate(Vector3(1.4, 0.1, 0.6), 0.8)
	_coins(Vector3(1.4, 0.92, 0.6), 18)
	_coins(Vector3(0.9, 0.12, 1.4), 10)
	for i: int in 4:
		var p: PlayerModel = _person(_extra(i, true), Vector3(-2.6 + i * 1.6, 0, -2.4 - (i % 2) * 0.9), 0.0, true)
		if i % 2 == 0:
			_arm(p, SWORD, true, 1.0)
	_tent(Vector3(-6.5, 0, -7), 0.5, Color("#8E7A62"))
	_tent(Vector3(6.5, 0, -8), -0.6, Color("#7A6A58"))
	_banner(Vector3(0.0, 0, -5.0), 5.0, Color("#3A3330"))
	_look(Vector3(-0.6, 1.6, 5.4), Vector3(0, 1.4, -0.5), 42.0)


func _scene_stall(sheet: CharacterSheet) -> void:
	_house(Vector3(-6.0, 0, -7.0), 0.3)
	_house(Vector3(6.5, 0, -8.0), -0.3, 4.6, 3.6)
	# Banca: balcão, toldo listrado, caixotes e barris.
	_box(Vector3(3.6, 1.0, 0.9), Vector3(0, 0.5, 0.9), Color("#8C6A44"))
	for x: float in [-1.7, 1.7]:
		_cyl(0.07, 0.07, 2.6, Vector3(x, 1.3, 0.5), Color("#5A3E2A"), Vector3.ZERO, 8)
		_cyl(0.07, 0.07, 2.3, Vector3(x, 1.15, -0.8), Color("#5A3E2A"), Vector3.ZERO, 8)
	for i: int in 6:
		_box(Vector3(0.62, 0.06, 1.8), Vector3(-1.55 + i * 0.62, 2.55, -0.15), Color("#9E3A32") if i % 2 == 0 else Color("#F0E6D0"), Vector3(0.22, 0, 0))
	_coins(Vector3(0.6, 1.02, 0.9), 12)
	# Balança.
	_cyl(0.03, 0.03, 0.6, Vector3(-0.8, 1.3, 0.9), Color("#8E7A4A"), Vector3.ZERO, 8)
	_box(Vector3(0.7, 0.03, 0.03), Vector3(-0.8, 1.6, 0.9), Color("#8E7A4A"))
	_cyl(0.16, 0.12, 0.05, Vector3(-1.12, 1.4, 0.9), Color("#8E7A4A"))
	_cyl(0.16, 0.12, 0.05, Vector3(-0.48, 1.45, 0.9), Color("#8E7A4A"))
	_crate(Vector3(2.4, 0, 1.0))
	_crate(Vector3(2.6, 0.7, 1.1), 0.5)
	_barrel(Vector3(-2.5, 0, 1.0))
	_barrel(Vector3(-2.9, 0, 0.2))
	hero = _person(sheet, Vector3(0, 0, -0.2), 0.0, false)
	var buyer: PlayerModel = _person(_extra(1, true), Vector3(1.4, 0, 2.6), PI + 0.4, true)
	buyer.scale = Vector3.ONE
	_person(_extra(2, false), Vector3(-2.0, 0, 3.0), PI - 0.5, false)
	_look(Vector3(0.6, 1.9, 6.2), Vector3(0, 1.3, 0.0), 42.0)


func _scene_village(sheet: CharacterSheet) -> void:
	_house(Vector3(-6.0, 0, -6.0), 0.4)
	_house(Vector3(6.0, 0, -7.0), -0.35, 4.4, 3.4)
	_house(Vector3(0.5, 0, -12.0), 0.05, 5.0, 3.6)
	_tree(Vector3(-10, 0, -3), 1.2)
	_tree(Vector3(10, 0, -2), 1.0)
	_hill(Vector3(0, -3, -40), 30.0, 9.0, Color("#8C9364"))
	hero = _person(sheet, Vector3(0, 0, 0), 0.0, false)
	_sword_in_ground(Vector3(0.75, 0, 0.35), -0.1)
	for i: int in 6:
		var a: float = lerpf(-1.2, 1.2, i / 5.0)
		var r: float = 2.3 + (i % 2) * 0.8
		var p: PlayerModel = _person(_extra(i, false), Vector3(sin(a) * r, 0, cos(a) * r * 0.7 - 0.6), a + PI, false)
		if i == 1 or i == 4:
			p.scale = Vector3.ONE * 0.62  # crianças
	_look(Vector3(0.3, 1.7, 6.2), Vector3(0, 1.3, -0.5), 44.0)


func _scene_plough(sheet: CharacterSheet) -> void:
	# Campo arado: sulcos em faixas até o horizonte.
	for i: int in 22:
		_box(Vector3(30.0, 0.18, 0.35), Vector3(0, 0.07, 3.0 - i * 1.1), Color("#6E5A3E"), Vector3(0, 0.05, 0))
	_hill(Vector3(-20, -3, -40), 22.0, 9.0)
	_hill(Vector3(20, -3, -44), 24.0, 10.0, Color("#8C9364"))
	_house(Vector3(-9.0, 0, -14.0), 0.5, 4.0, 3.2)
	_tree(Vector3(8, 0, -10), 1.3)
	var h: HorseModel = _horse(Vector3(-1.2, 0, -1.6), 1.45, Color("#6B4A33"))
	h.scale = Vector3.ONE * 0.95
	# Arado de madeira atrás do cavalo.
	_box(Vector3(1.6, 0.08, 0.08), Vector3(0.6, 0.55, -1.6), Color("#5A3E2A"), Vector3(0, 0, -0.35))
	_box(Vector3(0.08, 0.7, 0.08), Vector3(1.3, 0.35, -1.6), Color("#5A3E2A"), Vector3(0, 0, 0.3))
	hero = _person(sheet, Vector3(1.9, 0, -1.3), -1.5, false)
	_sword_in_ground(Vector3(3.2, 0, 0.6), 0.25)
	_look(Vector3(1.8, 1.7, 5.6), Vector3(0.8, 1.1, -1.4), 42.0)


func _scene_grave(_sheet: CharacterSheet) -> void:
	_hill(Vector3(0, -2.2, -18), 16.0, 4.0)
	_hill(Vector3(-24, -3, -40), 22.0, 9.0, Color("#8C9364"))
	# Túmulo: monte de terra, cruz de pedra, a espada fincada e o elmo em cima.
	_ball(1.1, Vector3(0, -0.25, -0.2), Color("#7A6448"), Vector3(0.9, 0.4, 1.5))
	_cross(Vector3(0, 0, -1.9), 1.9)
	_sword_in_ground(Vector3(0.0, 0.25, 0.6), 0.0)
	var helm: MeshInstance3D = _ball(0.2, Vector3(0.0, 0.5, -0.4), Color("#8E97A3"), Vector3(1.0, 0.9, 1.05))
	helm.rotation.z = 0.4
	_banner(Vector3(-2.4, 0, -2.4), 4.0, Palette.VALDORIA_BLUE, true)
	_banner(Vector3(2.4, 0, -2.4), 4.0, Palette.VALDORIA_BLUE, true)
	for i: int in 4:
		var side: float = -1.0 if i < 2 else 1.0
		var p: PlayerModel = _person(_extra(i, true), Vector3(side * (1.8 + (i % 2) * 1.2), 0, 1.0 + (i % 2) * 0.9), side * -1.1, true)
		if i % 2 == 0:
			p.set_crouch(true)
	_tree(Vector3(-7, 0, -6), 1.3)
	_tree(Vector3(7.5, 0, -8), 1.5)
	_look(Vector3(0.0, 2.0, 6.5), Vector3(0, 0.9, -0.6), 42.0)


func _scene_mud(sheet: CharacterSheet) -> void:
	_ground(Color("#5E5040"))
	# Lanças quebradas fincadas, escudos no chão e o corpo caído.
	for i: int in 9:
		var p: Vector3 = Vector3(_rng.randf_range(-7, 7), 0, _rng.randf_range(-12, 1))
		_cyl(0.035, 0.04, _rng.randf_range(1.2, 2.6), p + Vector3(0, 0.6, 0), Color("#5A3E2A"),
			Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)), 6)
	for i: int in 3:
		_cyl(0.5, 0.5, 0.06, Vector3(-2.5 + i * 2.6, 0.06, -1.5 - i * 1.4), Color("#6E5A3E"), Vector3(0.1, 0, 0.15))
	hero = _person(sheet, Vector3(0.3, 0, 0.6), 1.2, true)
	hero.set_down(true)
	_sword_in_ground(Vector3(-1.4, 0, 0.9), 0.5)
	# Corvos.
	for i: int in 5:
		var at: Vector3 = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(4.5, 7.5), _rng.randf_range(-10, -4))
		_box(Vector3(0.7, 0.05, 0.18), at, Color("#1E1A18"), Vector3(0, _rng.randf(), _rng.randf_range(-0.3, 0.3)))
		_ball(0.12, at, Color("#1E1A18"))
	_hill(Vector3(0, -3, -40), 30.0, 7.0, Color("#6E6A58"))
	_look(Vector3(1.2, 2.2, 5.0), Vector3(0, 0.4, 0.3), 44.0)


func _scene_forest(sheet: CharacterSheet) -> void:
	_ground(Color("#55603E"))
	for i: int in 26:
		var x: float = _rng.randf_range(-14, 14)
		var z: float = _rng.randf_range(-22, -2.5)
		if absf(x) < 2.2 and z > -9.0:
			continue
		_tree(Vector3(x, 0, z), _rng.randf_range(1.0, 1.7), _rng.randf() < 0.6)
	# Cartaz de procurado pregado na árvore da frente.
	_tree(Vector3(-2.8, 0, -1.5), 1.4)
	_box(Vector3(0.55, 0.7, 0.03), Vector3(-2.8, 1.6, -1.25), Color("#EFE3C6"))
	_box(Vector3(0.4, 0.08, 0.035), Vector3(-2.8, 1.82, -1.23), Color("#3A2A20"))
	hero = _person(sheet, Vector3(0.4, 0, 0.2), -0.3, false)
	_arm(hero, SWORD, false, 1.0)
	for i: int in 3:
		var p: PlayerModel = _person(_extra(i + 1, false), Vector3(1.8 + i * 1.1, 0, -1.6 - i * 0.6), -0.4, false)
		if i == 0:
			_arm(p, SWORD, false, 1.0)
	# Fogueira.
	for k: int in 5:
		_cyl(0.05, 0.06, 0.9, Vector3(-0.9, 0.1, 1.3), Color("#4A3322"), Vector3(1.3, k * 0.6, 0), 6)
	_ball(0.22, Vector3(-0.9, 0.25, 1.3), Color("#F2B950"), Vector3(1.0, 1.4, 1.0))
	_look(Vector3(0.4, 1.7, 5.6), Vector3(0.5, 1.3, -1.0), 44.0)

