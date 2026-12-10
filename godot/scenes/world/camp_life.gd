class_name CampLife
extends Node3D
## Vida do acampamento com o tempo (M6): a banca da Gunilde (vivandeira) do
## outro lado da estrada, com carroça e caixotes; o Guarda Orrin no posto,
## olhando em volta; a fogueira para dormir ao relento; a porta do barracão
## para quem tem cama; lanternas e tochas que acendem à noite.
## E perto dos caixotes: furtar (crime, com testemunhas). E na fogueira ou no
## barracão: dormir até de manhã (a cena principal faz o tempo passar).
## Posições em coordenadas do mundo (o nó fica na origem). Gerado por código.

## Pedido para dormir: "relento" (fogueira) ou "barracao".
signal sleep_requested(where: String)
## Furto: resultado para a tela (pego ou não).
signal theft_done(caught: bool, text: String)

const USE_DISTANCE: float = 2.0
const STALL_SPOT: Vector3 = Vector3(9.4, 0.0, 21.5)
const GUNILDE_SPOT: Vector3 = Vector3(10.4, 0.0, 21.5)
const CART_SPOT: Vector3 = Vector3(13.6, 0.0, 21.8)
## Onde a Gunilde fica de noite (dentro da carroça, só a voz).
const GUNILDE_NIGHT: Vector3 = Vector3(12.0, 0.0, 22.6)
const CRATES_SPOT: Vector3 = Vector3(11.9, 0.0, 19.0)
const ORRIN_SPOT: Vector3 = Vector3(6.4, 0.0, 27.6)
const FIRE_SPOT: Vector3 = Vector3(-11.0, 0.0, 29.0)
const BED_SPOT: Vector3 = Vector3(-20.0, 0.0, 23.7)
## Para onde o Orrin vira (graus; 0 = +Z) e quanto fica olhando.
const ORRIN_LOOKS: Array[float] = [-150.0, 160.0, -60.0, 100.0, -110.0, 30.0]
const ORRIN_LOOK_TIME: Vector2 = Vector2(2.5, 5.0)

var player: Player
var camp: LevasCamp
var gunilde: PlayerModel
var orrin: PlayerModel
## Quem pode ver um furto: {"id", "node"} (a cena principal junta o pessoal do acampamento).
var observers: Array[Dictionary] = []

## Corpo da Gunilde na banca (some de noite junto com ela).
var _gunilde_body: StaticBody3D
var _look_i: int = 0
var _look_timer: float = 3.0
var _orrin_yaw: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 6061
	_build()
	gunilde = _person("Gunilde", gunilde_sheet(), GUNILDE_SPOT, -PI * 0.5)
	orrin = _person("Orrin", orrin_sheet(), ORRIN_SPOT, deg_to_rad(ORRIN_LOOKS[0]))
	orrin.set_gear(ItemCatalog.get_item(&"elmo_amassado"), ItemCatalog.get_item(&"gambeson_velho"))
	_orrin_yaw = orrin.rotation.y
	_lantern(orrin, Vector3(0.32, 0.95, 0.18), 1.6)


func setup(p: Player, levas: LevasCamp) -> void:
	player = p
	camp = levas
	levas.add_talker("gunilde", "Gunilde", gunilde)
	levas.add_talker("orrin", "Guarda Orrin", orrin)
	levas.extra_prompt = prompt_text
	levas.extra_interact = interact
	observers.clear()
	observers.append({"id": "gunilde", "node": gunilde})
	observers.append({"id": "orrin", "node": orrin})
	for id: String in levas.talkers:
		if id != "gunilde" and id != "orrin":
			observers.append({"id": id, "node": levas.talkers[id]["node"]})


# ---------------------------------------------------------------- fichas

static func gunilde_sheet() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"feminino"
	s.age = 47
	s.height = 0.1
	s.build = &"atarracado"
	s.face_shape = &"redondo"
	s.eye_color = &"cinza"
	s.skin = &"rosada"
	s.hair_style = &"coque"
	s.hair_color = &"ruivo"
	s.brows = &"grossa"
	s.nose_width = 0.4
	s.marks = [&"sardas"]
	s.social_class = &"mercador"
	s.first_name = "Gunilde"
	CharacterOptions.fix(s)
	return s


static func orrin_sheet() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"masculino"
	s.age = 44
	s.height = 0.6
	s.build = &"medio"
	s.face_shape = &"quadrado"
	s.eye_color = &"castanho"
	s.skin = &"trigueira"
	s.hair_style = &"curto"
	s.hair_color = &"grisalho"
	s.beard = &"cheia"
	s.nose_length = 0.4
	s.social_class = &"soldado"
	s.first_name = "Orrin"
	CharacterOptions.fix(s)
	return s


# ---------------------------------------------------------------- tempo

func _physics_process(delta: float) -> void:
	_update_schedule()
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_i = (_look_i + 1) % ORRIN_LOOKS.size()
		_orrin_yaw = deg_to_rad(ORRIN_LOOKS[_look_i])
		_look_timer = _rng.randf_range(ORRIN_LOOK_TIME.x, ORRIN_LOOK_TIME.y)
	orrin.rotation.y = lerp_angle(orrin.rotation.y, _orrin_yaw, 1.0 - exp(-delta * 3.0))


## A banca abre de dia; de noite a Gunilde dorme na carroça (fala lá de dentro).
func _update_schedule() -> void:
	var open: bool = Market.is_open(&"gunilde", GameState.minute)
	if open != gunilde.visible:
		gunilde.visible = open
		gunilde.position = GUNILDE_SPOT if open else GUNILDE_NIGHT
		_gunilde_body.collision_layer = 4 if open else 0
		if camp != null and camp.talkers.has("gunilde"):
			camp.talkers["gunilde"]["name"] = "Gunilde" if open else "Gunilde (bater na carroça)"


## O que dá para fazer com E aqui ("" = nada).
func prompt_text() -> String:
	if player == null or player.fighter.is_down():
		return ""
	if near(CRATES_SPOT):
		var seen: Array[String] = theft_witnesses()
		if seen.is_empty():
			return "[E] Furtar dos caixotes da Gunilde (crime) · ninguém olhando"
		return "[E] Furtar dos caixotes da Gunilde (crime) · %s vendo" % _names(seen)
	if near(FIRE_SPOT, 2.6):
		return "[E] Dormir ao relento, na fogueira, até de manhã"
	if near(BED_SPOT):
		if GameState.has_bed():
			return "[E] Dormir no barracão até de manhã"
		return "Sem cama no barracão: a taxa é com o Cabo Tibald"
	return ""


## E aqui. true = fez alguma coisa.
func interact() -> bool:
	if player == null or player.fighter.is_down():
		return false
	if near(CRATES_SPOT):
		steal()
		return true
	if near(FIRE_SPOT, 2.6):
		sleep_requested.emit("relento")
		return true
	if near(BED_SPOT) and GameState.has_bed():
		sleep_requested.emit("barracao")
		return true
	return false


func near(spot: Vector3, dist: float = USE_DISTANCE) -> bool:
	return player != null and Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length() <= dist


func theft_witnesses() -> Array[String]:
	return Crime.witnesses(observers, player.global_position, player.crouching)


## Tenta levar algo dos caixotes. Visto: a pena (multa ou chibata). Não visto:
## leva uma coisa do estoque dela, e ela vai dar falta amanhã.
func steal() -> Dictionary:
	var seen: Array[String] = theft_witnesses()
	var item_id: StringName = _pick_loot()
	if item_id == &"":
		var t: String = "Os caixotes estão vazios."
		theft_done.emit(false, t)
		return {"caught": false, "text": t, "item": ""}
	var value: int = ItemCatalog.get_item(item_id).value
	if not seen.is_empty():
		var res: Dictionary = Crime.punish(seen, value, player.fighter)
		var text: String = "%s viu. %s" % [_names(seen).capitalize() if seen.size() > 1 else _names(seen), res["text"]]
		GameState.train_skill(&"furtividade", 1.0)
		theft_done.emit(true, text)
		return {"caught": true, "text": text, "item": ""}
	if player.inventory.add(item_id) < 0:
		var t2: String = "Não cabe mais nada na mochila."
		theft_done.emit(false, t2)
		return {"caught": false, "text": t2, "item": ""}
	var st: Dictionary = Market.state(&"gunilde")
	st["stock"][String(item_id)] = maxi(Market.stock(&"gunilde", item_id) - 1, 0)
	# Ela só dá falta no dia seguinte.
	GameState.set_flag(&"furto_pendente", true)
	GameState.train_skill(&"furtividade", 2.0)
	var text2: String = "Ninguém viu. Você leva %s." % ItemCatalog.get_item(item_id).display_name.to_lower()
	theft_done.emit(false, text2)
	return {"caught": false, "text": text2, "item": String(item_id)}


## O que dá para pegar sem olhar: comida, quase sempre.
func _pick_loot() -> StringName:
	var options: Array[StringName] = []
	for id: StringName in [&"pao", &"carne_seca", &"cerveja", &"ataduras"]:
		if Market.stock(&"gunilde", id) > 0:
			options.append(id)
	if options.is_empty():
		return &""
	return options[_rng.randi() % options.size()]


func _names(ids: Array[String]) -> String:
	var names: PackedStringArray = []
	for id: String in ids:
		names.append(DialogueEffects.npc_name(id))
	if names.size() == 1:
		return names[0]
	return ", ".join(names.slice(0, names.size() - 1)) + " e " + names[names.size() - 1]


# ---------------------------------------------------------------- cenário

func _person(display: String, sheet: CharacterSheet, spot: Vector3, yaw: float) -> PlayerModel:
	var m: PlayerModel = PlayerModel.new()
	m.name = display
	m.sheet = sheet
	m.position = spot + Vector3(0.0, 0.05, 0.0)
	m.rotation.y = yaw
	add_child(m)
	return m


func _build() -> void:
	var g: Node3D = Node3D.new()
	g.name = "Props"
	add_child(g)
	# Banca: balcão de tábuas com toldo listrado de verde e creme, virada para a estrada.
	var s: Vector3 = STALL_SPOT
	var cloth: Color = Color("#6E8B3D")
	var cream: Color = Palette.PLASTER
	_box(g, Vector3(0.7, 0.95, 2.6), s + Vector3(0, 0.48, 0), Palette.WOOD)
	_box(g, Vector3(0.9, 0.08, 2.8), s + Vector3(0, 0.98, 0), Palette.WOOD.lightened(0.1))
	for c: Vector3 in [Vector3(-0.4, 0, -1.4), Vector3(-0.4, 0, 1.4), Vector3(1.6, 0, -1.4), Vector3(1.6, 0, 1.4)]:
		_cylinder(g, 0.05, 0.06, 2.5, s + c + Vector3(0, 1.25, 0), Palette.TIMBER)
	for i: int in 6:
		_box(g, Vector3(2.4, 0.06, 0.5), s + Vector3(0.6, 2.48 - absf(i - 2.5) * 0.04, -1.25 + i * 0.5),
				cloth if i % 2 == 0 else cream, Vector3(0, 0, 0.12))
	# Mercadoria no balcão: pães, cerveja, carne pendurada, ataduras.
	for i: int in 4:
		_sphere(g, 0.13, s + Vector3(-0.1 + (i % 2) * 0.18, 1.1, -1.0 + i * 0.16), Color("#8C5A30"), Vector3(1.3, 0.8, 1.0))
	for i: int in 3:
		_cylinder(g, 0.07, 0.07, 0.18, s + Vector3(0.0, 1.11, 0.3 + i * 0.2), Color("#9C6B3C"))
	for i: int in 4:
		_box(g, Vector3(0.05, 0.4, 0.09), s + Vector3(-0.45, 2.0, -0.9 + i * 0.32), Color("#7A3328"))
	_cylinder(g, 0.08, 0.08, 0.2, s + Vector3(0.05, 1.12, 1.0), Color("#E9E1CF"))
	_solid_box(g, Vector3(0.9, 1.1, 2.8), s + Vector3(0, 0.55, 0))
	# Lanterna da banca.
	_lantern_post(g, s + Vector3(-0.5, 0, 1.6))
	# Carroça coberta da vivandeira.
	var c2: Vector3 = CART_SPOT
	_box(g, Vector3(1.8, 0.18, 3.2), c2 + Vector3(0, 0.8, 0), Palette.WOOD)
	for side: float in [-1.0, 1.0]:
		_box(g, Vector3(0.08, 0.45, 3.2), c2 + Vector3(side * 0.88, 1.1, 0), Palette.WOOD.darkened(0.1))
		for z: float in [-1.0, 1.0]:
			var wheel: CylinderMesh = CylinderMesh.new()
			wheel.top_radius = 0.55
			wheel.bottom_radius = 0.55
			wheel.height = 0.1
			wheel.radial_segments = 20
			_mesh(g, wheel, c2 + Vector3(side * 0.98, 0.55, z * 1.0), Palette.TIMBER, Vector3(0, 0, PI * 0.5))
	var cover: CylinderMesh = CylinderMesh.new()
	cover.top_radius = 1.0
	cover.bottom_radius = 1.0
	cover.height = 3.0
	cover.radial_segments = 24
	_mesh(g, cover, c2 + Vector3(0, 1.3, 0), cream.darkened(0.05), Vector3(PI * 0.5, 0, 0)).scale = Vector3(0.95, 1.0, 1.1)
	_box(g, Vector3(0.1, 0.1, 1.6), c2 + Vector3(0, 0.75, -2.3), Palette.TIMBER, Vector3(0.15, 0, 0))
	_solid_box(g, Vector3(2.0, 2.4, 3.4), c2 + Vector3(0, 1.2, 0))
	# Caixotes atrás da banca (de onde dá para furtar).
	var k: Vector3 = CRATES_SPOT
	_box(g, Vector3(0.7, 0.6, 0.7), k + Vector3(0, 0.3, 0), Palette.WOOD.lightened(0.05), Vector3(0, 0.2, 0))
	_box(g, Vector3(0.6, 0.5, 0.6), k + Vector3(0.75, 0.25, 0.2), Palette.WOOD, Vector3(0, -0.3, 0))
	_box(g, Vector3(0.55, 0.45, 0.55), k + Vector3(0.2, 0.83, 0.05), Palette.WOOD.darkened(0.08), Vector3(0, 0.6, 0))
	_sphere(g, 0.22, k + Vector3(-0.55, 0.2, 0.3), Color("#C9B48A"), Vector3(1.0, 0.85, 1.0))
	_solid_box(g, Vector3(1.4, 0.8, 0.9), k + Vector3(0.35, 0.4, 0.1))
	# Posto do guarda: um banquinho e a lança encostada.
	_box(g, Vector3(0.4, 0.45, 0.4), ORRIN_SPOT + Vector3(0.7, 0.22, 0.6), Palette.WOOD)
	_cylinder(g, 0.03, 0.03, 2.6, ORRIN_SPOT + Vector3(0.9, 1.3, 0.9), Palette.TIMBER)
	_cylinder(g, 0.0, 0.05, 0.3, ORRIN_SPOT + Vector3(0.9, 2.75, 0.9), Palette.STONE_DARK)
	_solid_capsule(ORRIN_SPOT)
	_gunilde_body = _solid_capsule(GUNILDE_SPOT)
	# Fogueira das levas: pedras, lenha e fogo.
	var f: Vector3 = FIRE_SPOT
	for i: int in 9:
		var a: float = i * TAU / 9.0
		_sphere(g, 0.2, f + Vector3(cos(a) * 0.75, 0.1, sin(a) * 0.75), Palette.STONE_DARK, Vector3(1.0, 0.7, 1.0))
	for i: int in 3:
		_box(g, Vector3(1.1, 0.14, 0.14), f + Vector3(0, 0.15, 0), Palette.TIMBER, Vector3(0, i * PI / 3.0, 0.15))
	var flame: Color = Color("#FF9A3C")
	_flame(g, f + Vector3(0, 0.45, 0), 0.34, 0.7, flame)
	_flame(g, f + Vector3(0.08, 0.5, 0.05), 0.2, 0.9, Color("#FFD36B"))
	_light(g, f + Vector3(0, 1.0, 0), Color("#FF9E52"), 2.6, 9.0, 0.35, true)
	for i: int in 3:
		var a2: float = 0.6 + i * 2.1
		_box(g, Vector3(0.8, 0.12, 1.6), f + Vector3(cos(a2) * 2.0, 0.06, sin(a2) * 2.0), Color("#8E7C5E"), Vector3(0, -a2, 0))
	_solid_cylinder(g, 0.9, 0.5, f + Vector3(0, 0.25, 0))
	# Tocha na porta do barracão e lanterna na mesa do frei.
	_torch(g, BED_SPOT + Vector3(1.0, 0, 0.3))
	_lantern_post(g, LevasCamp.TABLE_SPOT + Vector3(0.9, 0, -1.4))


func _flame(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> void:
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = 12
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cone
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)


## Luz que acende à noite (DayNight). day_energy: quanto fica acesa de dia.
func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float,
		day_energy: float = 0.0, flicker: bool = false) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.position = pos
	l.set_meta(&"base_energy", energy)
	l.set_meta(&"day_energy", day_energy)
	l.set_meta(&"flicker", flicker)
	l.add_to_group(DayNight.NIGHT_LIGHTS)
	parent.add_child(l)
	return l


func _lantern(parent: Node3D, pos: Vector3, energy: float) -> void:
	_box(parent, Vector3(0.14, 0.2, 0.14), pos, Color("#3A2C22"))
	_flame(parent, pos + Vector3(0, -0.02, 0), 0.05, 0.12, Color("#FFD36B"))
	_light(parent, pos + Vector3(0, 0.1, 0), Color("#FFC277"), energy, 6.0, 0.0, true)


func _lantern_post(parent: Node3D, base: Vector3) -> void:
	_cylinder(parent, 0.04, 0.05, 2.2, base + Vector3(0, 1.1, 0), Palette.TIMBER)
	_box(parent, Vector3(0.4, 0.05, 0.05), base + Vector3(0.18, 2.15, 0), Palette.TIMBER)
	_lantern(parent, base + Vector3(0.34, 1.98, 0), 1.8)


func _torch(parent: Node3D, base: Vector3) -> void:
	_cylinder(parent, 0.04, 0.05, 1.9, base + Vector3(0, 0.95, 0), Palette.TIMBER)
	_flame(parent, base + Vector3(0, 2.05, 0), 0.1, 0.3, Color("#FF9A3C"))
	_light(parent, base + Vector3(0, 2.3, 0), Color("#FF9E52"), 1.8, 7.0, 0.0, true)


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


func _cylinder(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 20
	return _mesh(parent, m, pos, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	var mi: MeshInstance3D = _mesh(parent, m, pos, color)
	mi.scale = squash
	return mi


func _solid_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


func _solid_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3) -> void:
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


func _solid_capsule(spot: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.position = spot + Vector3(0, 0.9, 0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	body.add_child(shape)
	add_child(body)
	return body
