class_name RegionStage
extends Node3D
## Região explorável do mapa de viagem (M8), gerada por código como o resto do
## cenário. Cada lugar fica longe dos outros na mesma cena (WorldMap.origin):
## o nó fica na origem do lugar e tudo aqui dentro é local a ela.
## - Vau Cinzento: vila de pescadores onde a estrada atravessa o rio no raso;
##   a peixeira Hanne (vende) e o Alcaide Brannoc (recebe ordens).
## - Pouso do Marco Velho: estalagem e posto de muda na mata, com o marco romano;
##   o estalajadeiro Corvin (vende e aluga cama) e o Cabo Ulf (recebe ordens).
## - Acampamento de Sorvale: exército na Marca do Leste, paliçada e tendas;
##   o Intendente Haskel (compra e vende) e o Escrivão Lenz (recebe ordens).
##   Tornemor cercada aparece no horizonte, com fumaça.
## - Estrada: um trecho de estrada na mata, onde os encontros viram luta.
## A estrada corre em z (sul +z, chegada; norte −z), como em Aldermarch.

signal sleep_requested(where: String, price: int)
## M9: E na mesa de guerra do Marechal (acampamento).
signal war_requested

const HALF: Vector2 = Vector2(55.0, 60.0)
const ROAD_AMP: float = 3.0
const USE_DISTANCE: float = 2.2
const WORLD_LAYER: int = 1

var place_id: StringName = &"vau_cinzento"
## Quem conversa (DialogueLibrary): id → {"node", "name"}.
var talkers: Dictionary[String, Dictionary] = {}
## Quem recebe as ordens aqui (sem conversa: E entrega).
var contact: PlayerModel
var contact_name: String = ""
var bed_spot: Vector3 = Vector3.INF
var bed_price: int = 0
var bed_kind: String = "relento"
var bed_label: String = ""
## M9: mesa de guerra (acampamento): onde se escolhe a batalha e a sua lança.
var war_spot: Vector3 = Vector3.INF
const WAR_LABEL: String = "[E] Mesa de guerra do Marechal Strand"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _no_grass: Array[Rect2] = []
var _models: Array[PlayerModel] = []
var _water: Array[MeshInstance3D] = []
var _t: float = 0.0


static func road_x(z: float) -> float:
	return sin(z * 0.035) * ROAD_AMP


## Onde o jogador chega (local): na estrada, no sul.
static func spawn_local() -> Vector3:
	return Vector3(road_x(44.0) + 1.2, 0.1, 44.0)


## Onde o cavalo próprio fica amarrado (local).
static func horse_local() -> Vector3:
	return Vector3(road_x(40.0) + 4.2, 0.0, 40.0)


func spawn_point() -> Vector3:
	return to_global(spawn_local())


func horse_point() -> Vector3:
	return to_global(horse_local())


func _ready() -> void:
	name = "Region_%s" % place_id
	_rng.seed = hash([String(place_id), 1187])
	_no_grass.append(Rect2(horse_local().x - 2.0, horse_local().z - 2.0, 4.0, 4.0))
	match place_id:
		&"vau_cinzento":
			_build_vau()
		&"marco_velho":
			_build_marco()
		&"acampamento":
			_build_acampamento()
		_:
			_build_estrada()
	_build_ground()
	_build_grass()
	_build_trees(30 if place_id == &"marco_velho" or place_id == WorldMap.ROAD else 16)
	_build_hills()
	_build_bounds()
	_hitching_post(horse_local())


func _physics_process(delta: float) -> void:
	_t += delta
	for m: PlayerModel in _models:
		m.animate(delta, 0.0, true)
	for w: MeshInstance3D in _water:
		w.position.y = 0.06 + sin(_t * 0.8) * 0.01


## E perto do contato ou da cama ("" = nada).
func prompt_text(player: Player) -> String:
	if player == null or player.fighter.is_down() or player.is_mounted():
		return ""
	if contact != null and _near(player, contact.global_position):
		var here: Array[Dictionary] = Orders.deliverable_at(place_id)
		if not here.is_empty():
			return "[E] Entregar a %s: %s" % [contact_name, here[0]["title"]]
		return "[E] Falar com %s" % contact_name
	if bed_spot != Vector3.INF and _near(player, to_global(bed_spot), 2.4):
		return bed_label
	if war_spot != Vector3.INF and _near(player, to_global(war_spot), 2.6):
		return WAR_LABEL
	return ""


## E aqui. Retorna o texto para a tela ("" = não fez nada).
func interact(player: Player) -> String:
	if player == null or player.fighter.is_down() or player.is_mounted():
		return ""
	if contact != null and _near(player, contact.global_position):
		var here: Array[Dictionary] = Orders.deliverable_at(place_id)
		if not here.is_empty():
			return Orders.deliver(String(here[0]["id"]))
		for o: Dictionary in Orders.active():
			if StringName(String(o["to"])) == place_id:
				return "%s: \"%s\"" % [contact_name, Orders.missing_text(o)]
		return "%s: \"Nada da Companhia para mim? Então circula, soldado.\"" % contact_name
	if bed_spot != Vector3.INF and _near(player, to_global(bed_spot), 2.4):
		sleep_requested.emit(bed_kind, bed_price)
		return "-"
	if war_spot != Vector3.INF and _near(player, to_global(war_spot), 2.6):
		war_requested.emit()
		return "-"
	return ""


func _near(player: Player, spot: Vector3, dist: float = USE_DISTANCE) -> bool:
	return Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length() <= dist


# ---------------------------------------------------------------- gente

func _person(id: String, display: String, sheet: CharacterSheet, spot: Vector3, yaw: float, talk: bool) -> PlayerModel:
	var m: PlayerModel = PlayerModel.new()
	m.name = display.replace(" ", "").replace(",", "")
	m.sheet = sheet
	m.position = spot + Vector3(0, 0.05, 0)
	m.rotation.y = yaw
	add_child(m)
	_models.append(m)
	_solid_capsule(spot)
	if talk:
		talkers[id] = {"node": m, "name": display}
	return m


static func npc(sex: StringName, age: int, height: float, build: StringName, face: StringName, eyes: StringName,
		skin: StringName, hair: StringName, hair_color: StringName, outfit: StringName, first: String) -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = sex
	s.age = age
	s.height = height
	s.build = build
	s.face_shape = face
	s.eye_color = eyes
	s.skin = skin
	s.hair_style = hair
	s.hair_color = hair_color
	s.social_class = outfit
	s.first_name = first
	return s


static func hanne_sheet() -> CharacterSheet:
	var s: CharacterSheet = npc(&"feminino", 38, -0.1, &"forte", &"quadrado", &"azul", &"clara", &"coque", &"loiro_palha", &"campones", "Hanne")
	s.brows = &"reta"
	s.marks = [&"sardas"]
	s.nose_width = 0.3
	return s


static func brannoc_sheet() -> CharacterSheet:
	var s: CharacterSheet = npc(&"masculino", 56, 0.2, &"medio", &"oval", &"cinza", &"rosada", &"careca", &"grisalho", &"mercador", "Brannoc")
	s.beard = &"cheia"
	s.nose_length = 0.5
	return s


static func corvin_sheet() -> CharacterSheet:
	var s: CharacterSheet = npc(&"masculino", 44, -0.2, &"atarracado", &"redondo", &"castanho", &"trigueira", &"curto", &"preto", &"ferreiro", "Corvin")
	s.beard = &"por_fazer"
	s.brows = &"grossa"
	s.nose_width = 0.8
	s.ear_size = 0.6
	return s


static func ulf_sheet() -> CharacterSheet:
	var s: CharacterSheet = npc(&"masculino", 33, 0.5, &"forte", &"quadrado", &"verde", &"clara", &"raspado", &"loiro_claro", &"soldado", "Ulf")
	s.beard = &"cheia"
	s.marks = [&"cicatriz_sobrancelha"]
	return s


static func haskel_sheet() -> CharacterSheet:
	var s: CharacterSheet = npc(&"masculino", 51, -0.3, &"magro", &"fino", &"castanho", &"clara", &"curto", &"grisalho", &"soldado", "Haskel")
	s.eye_shape = &"estreito"
	s.nose_length = 0.6
	s.mouth_width = -0.4
	return s


static func lenz_sheet() -> CharacterSheet:
	var s: CharacterSheet = npc(&"masculino", 24, 0.1, &"magro", &"oval", &"mel", &"morena", &"curto", &"castanho_escuro", &"clero", "Lenz")
	s.eye_shape = &"grande"
	s.ear_size = 0.5
	return s


# ---------------------------------------------------------------- Vau Cinzento

const RIVER_Z: float = -4.0
const RIVER_HALF: float = 5.5


func _build_vau() -> void:
	var g: Node3D = _group("Vila")
	# Rio de leste a oeste, raso na estrada (o vau): dá para atravessar a pé.
	var water: PlaneMesh = PlaneMesh.new()
	water.size = Vector2(HALF.x * 2.0 + 120.0, RIVER_HALF * 2.0)
	var wmi: MeshInstance3D = _mesh(g, water, Vector3(0, 0.06, RIVER_Z), Color("#5FA6C9"))
	wmi.name = "Rio"
	_water.append(wmi)
	for side: float in [-1.0, 1.0]:
		var bank: BoxMesh = BoxMesh.new()
		bank.size = Vector3(HALF.x * 2.0 + 120.0, 0.08, 0.9)
		_mesh(g, bank, Vector3(0, 0.04, RIVER_Z + side * (RIVER_HALF + 0.2)), Palette.DIRT_DARK)
	_no_grass.append(Rect2(-HALF.x - 60.0, RIVER_Z - RIVER_HALF - 1.0, HALF.x * 2.0 + 120.0, RIVER_HALF * 2.0 + 2.0))
	# Pedras de passo e postes com corda marcando o vau.
	for i: int in 7:
		var z: float = RIVER_Z - RIVER_HALF + 0.9 + i * 1.6
		for sx: float in [-1.9, 1.9]:
			_sphere(g, 0.32, Vector3(road_x(z) + sx, 0.08, z), Palette.STONE, Vector3(1.3, 0.45, 1.0))
	for sx: float in [-2.6, 2.6]:
		for z: float in [RIVER_Z - RIVER_HALF + 0.4, RIVER_Z, RIVER_Z + RIVER_HALF - 0.4]:
			_cylinder(g, 0.08, 0.1, 1.5, Vector3(road_x(z) + sx, 0.75, z), Palette.TIMBER)
		_box(g, Vector3(0.05, 0.05, RIVER_HALF * 2.0 - 0.8), Vector3(road_x(RIVER_Z) + sx, 1.3, RIVER_Z), Palette.ROPE)
	# Fora do vau o rio é fundo: parede invisível nas duas margens.
	for side: float in [-1.0, 1.0]:
		var x0: float = road_x(RIVER_Z) + side * 3.0
		var len: float = HALF.x - absf(x0) + 2.0
		_solid_box(g, Vector3(len, 3.0, RIVER_HALF * 2.0), Vector3(x0 + side * len * 0.5, 1.5, RIVER_Z))
	# A balsa encostada na margem, com a corda atravessando o rio.
	var raft: Vector3 = Vector3(-14.0, 0.0, RIVER_Z + RIVER_HALF - 1.6)
	_box(g, Vector3(5.0, 0.3, 2.6), raft + Vector3(0, 0.2, 0), Palette.WOOD)
	for x: float in [-2.2, 2.2]:
		_box(g, Vector3(0.12, 0.6, 2.6), raft + Vector3(x, 0.5, 0), Palette.TIMBER)
	_box(g, Vector3(0.05, 0.05, RIVER_HALF * 2.0 + 4.0), Vector3(raft.x, 1.6, RIVER_Z), Palette.ROPE.darkened(0.2))
	for z: float in [RIVER_Z - RIVER_HALF - 1.5, RIVER_Z + RIVER_HALF + 1.5]:
		_cylinder(g, 0.14, 0.16, 2.0, Vector3(raft.x, 1.0, z), Palette.TIMBER)
	# Barcos virados na margem e redes secando.
	for b: Vector3 in [Vector3(9.0, 0, RIVER_Z + RIVER_HALF + 2.0), Vector3(14.5, 0, RIVER_Z + RIVER_HALF + 2.6)]:
		_boat(g, b, _rng.randf_range(-0.4, 0.4))
	_net_rack(g, Vector3(-9.0, 0, 10.0), 0.2)
	_fish_rack(g, Vector3(10.0, 0, 13.0), -0.3)
	# Casas dos dois lados da estrada, ao norte e ao sul do rio.
	_house(g, Vector3(road_x(12.0) - 9.0, 0, 12.0), PI * 0.5, Palette.ROOF_RED, Vector2(6.0, 4.6))
	_house(g, Vector3(road_x(22.0) + 9.5, 0, 22.0), -PI * 0.5, Palette.ROOF_PURPLE, Vector2(5.5, 4.4))
	_house(g, Vector3(road_x(-18.0) - 9.0, 0, -18.0), PI * 0.5 + 0.1, Color("#7C8F6A"), Vector2(6.5, 5.0))
	_house(g, Vector3(road_x(-30.0) + 10.0, 0, -30.0), -PI * 0.5, Palette.ROOF_RED, Vector2(5.0, 4.2))
	# Casa do alcaide: maior, com a torre de Valdória na porta.
	var alc: Vector3 = Vector3(road_x(-20.0) + 10.5, 0, -20.0)
	_house(g, alc, -PI * 0.5, Palette.VALDORIA_BLUE.lightened(0.15), Vector2(8.0, 5.6))
	_banner_pole(g, alc + Vector3(-4.2, 0, 3.6))
	contact_name = "Alcaide Brannoc"
	contact = _person("brannoc", contact_name, brannoc_sheet(), alc + Vector3(-4.6, 0, 1.2), -PI * 0.5, false)
	# Banca da peixeira na beira da estrada, perto do vau.
	var stall: Vector3 = Vector3(road_x(8.0) + 5.4, 0, 8.0)
	_stall(g, stall, Color("#6FA8C9"))
	_person("hanne", "Hanne", hanne_sheet(), stall + Vector3(0.9, 0, 0), -PI * 0.5, true)
	# Pescadores mexendo nos barcos.
	_person("", "Pescador", npc(&"masculino", 29, 0.3, &"magro", &"fino", &"azul", &"rosada", &"curto", &"ruivo", &"campones", "Joos"),
		Vector3(11.5, 0, RIVER_Z + RIVER_HALF + 3.6), PI, false)
	_person("", "Pescador velho", npc(&"masculino", 63, -0.2, &"magro", &"redondo", &"cinza", &"clara", &"careca", &"branco", &"campones", "Ebbe"),
		Vector3(-8.0, 0, 11.4), PI * 0.3, false)
	# Palheiro atrás da banca: dorme no feno por 2 cobres.
	var hay: Vector3 = Vector3(road_x(18.0) - 7.6, 0, 18.0)
	_hay_barn(g, hay)
	bed_spot = hay + Vector3(1.6, 0, 0)
	bed_price = 2
	bed_kind = "palheiro"
	bed_label = "[E] Dormir no palheiro até de manhã (2 cobres)"
	_lantern_post(g, Vector3(road_x(4.0) + 2.6, 0, 4.0))
	_lantern_post(g, Vector3(road_x(-14.0) - 2.6, 0, -14.0))


# ---------------------------------------------------------------- Marco Velho

func _build_marco() -> void:
	var g: Node3D = _group("Pouso")
	# Estalagem de dois andares à esquerda da estrada, virada para ela.
	var inn: Vector3 = Vector3(road_x(-4.0) - 11.0, 0, -4.0)
	_inn(g, inn)
	# Estrebaria e cocho do posto de muda, do outro lado.
	var st: Vector3 = Vector3(road_x(2.0) + 10.0, 0, 2.0)
	_shed(g, st, 7.0, 4.0, Palette.ROOF_RED)
	_box(g, Vector3(2.0, 0.45, 0.6), st + Vector3(-1.0, 0.3, -3.0), Palette.WOOD.darkened(0.2))
	_box(g, Vector3(1.85, 0.05, 0.45), st + Vector3(-1.0, 0.5, -3.0), Color("#6FA8C9"))
	_solid_box(g, Vector3(2.0, 0.6, 0.6), st + Vector3(-1.0, 0.3, -3.0))
	contact_name = "Cabo Ulf"
	contact = _person("ulf", contact_name, ulf_sheet(), st + Vector3(-3.6, 0, -2.0), -PI * 0.5, false)
	# O marco romano: coluna de pedra velha, gasta, com a distância riscada.
	var m: Vector3 = Vector3(road_x(14.0) + 3.4, 0, 14.0)
	_cylinder(g, 0.42, 0.5, 2.6, m + Vector3(0, 1.3, 0), Palette.STONE.darkened(0.08))
	_cylinder(g, 0.55, 0.6, 0.3, m + Vector3(0, 0.15, 0), Palette.STONE_DARK)
	for y: float in [1.6, 1.9, 2.2]:
		_box(g, Vector3(0.5, 0.05, 0.05), m + Vector3(-0.38, y, 0), Palette.STONE_DARK, Vector3(0, PI * 0.5, 0))
	_sphere(g, 0.35, m + Vector3(0.2, 0.2, 0.5), Palette.GRASS_DARK, Vector3(1.2, 0.5, 1.0))
	_solid_cylinder(g, 0.55, 2.6, m + Vector3(0, 1.3, 0))
	# Poço e carroça de viajante.
	var well: Vector3 = Vector3(road_x(-14.0) + 6.0, 0, -14.0)
	_cylinder(g, 0.9, 0.95, 0.8, well + Vector3(0, 0.4, 0), Palette.STONE)
	_cylinder(g, 0.7, 0.7, 0.05, well + Vector3(0, 0.78, 0), Color("#2E4F66"))
	for x: float in [-0.8, 0.8]:
		_box(g, Vector3(0.12, 1.8, 0.12), well + Vector3(x, 1.2, 0), Palette.TIMBER)
	_box(g, Vector3(2.0, 0.6, 1.4), well + Vector3(0, 2.3, 0), Palette.ROOF_RED, Vector3(0, 0, 0))
	_solid_cylinder(g, 0.95, 1.0, well + Vector3(0, 0.5, 0))
	_cart(g, Vector3(road_x(-24.0) + 6.0, 0, -24.0), 0.3)
	_person("", "Viajante", npc(&"feminino", 31, 0.0, &"medio", &"oval", &"verde", &"morena", &"longo", &"preto", &"mercador", "Ilse"),
		Vector3(road_x(-24.0) + 4.4, 0, -22.6), PI * 0.8, false)
	# Corvin na porta da estalagem; a cama é lá dentro.
	var door: Vector3 = inn + Vector3(4.4, 0, 0)
	_person("corvin", "Corvin", corvin_sheet(), door + Vector3(0.8, 0, 1.4), PI * 0.5, true)
	bed_spot = door + Vector3(0.8, 0, -1.2)
	bed_price = 5
	bed_kind = "estalagem"
	bed_label = "[E] Alugar cama na estalagem até de manhã (5 cobres)"
	_torch(g, door + Vector3(0.6, 0, 2.6))
	_torch(g, door + Vector3(0.6, 0, -2.6))
	_lantern_post(g, Vector3(road_x(8.0) + 2.6, 0, 8.0))


func _inn(g: Node3D, at: Vector3) -> void:
	var h: Node3D = Node3D.new()
	h.name = "Estalagem"
	h.position = at
	g.add_child(h)
	var w: float = 9.0
	var d: float = 7.0
	_no_grass.append(Rect2(at.x - 7.0, at.z - 6.0, 14.0, 12.0))
	_box(h, Vector3(w + 0.3, 0.6, d + 0.3), Vector3(0, 0.3, 0), Palette.STONE_DARK)
	_box(h, Vector3(w, 3.2, d), Vector3(0, 2.2, 0), Palette.STONE)
	_box(h, Vector3(w + 0.6, 3.0, d + 0.6), Vector3(0, 5.3, 0), Palette.PLASTER)
	for z: float in [-d * 0.5 - 0.3, -d * 0.25, 0.0, d * 0.25, d * 0.5 + 0.3]:
		_box(h, Vector3(0.1, 3.0, 0.18), Vector3(w * 0.5 + 0.33, 5.3, z), Palette.TIMBER)
	for y: float in [3.9, 6.7]:
		_box(h, Vector3(0.1, 0.18, d + 0.6), Vector3(w * 0.5 + 0.33, y, 0), Palette.TIMBER)
	var roof: PrismMesh = PrismMesh.new()
	roof.size = Vector3(w + 1.6, 3.2, d + 1.4)
	_mesh(h, roof, Vector3(0, 8.4, 0), Color("#6B4F3A"))
	_box(h, Vector3(0.8, 2.6, 0.8), Vector3(-w * 0.25, 9.2, 0), Palette.STONE)
	# Porta, janelas e a placa pendurada (caneca e ferradura).
	_box(h, Vector3(0.12, 2.2, 1.4), Vector3(w * 0.5 + 0.07, 1.7, 0), Palette.TIMBER.darkened(0.2))
	for z: float in [-2.2, 2.2]:
		_box(h, Vector3(0.1, 0.8, 0.9), Vector3(w * 0.5 + 0.06, 2.4, z), Color("#F2C46B"))
		_box(h, Vector3(0.1, 0.8, 0.9), Vector3(w * 0.5 + 0.36, 5.3, z), Color("#F2C46B"))
	_box(h, Vector3(1.4, 0.08, 0.08), Vector3(w * 0.5 + 0.7, 4.3, 1.6), Palette.TIMBER, Vector3(0, PI * 0.5, 0))
	_box(h, Vector3(0.06, 0.8, 1.0), Vector3(w * 0.5 + 1.3, 3.75, 1.6), Palette.WOOD.lightened(0.1))
	_cylinder(h, 0.14, 0.14, 0.3, Vector3(w * 0.5 + 1.36, 3.8, 1.6), Color("#C9A24A"))
	_solid_box(h, Vector3(w + 0.6, 7.0, d + 0.6), Vector3(0, 3.5, 0))
	# Mesas e bancos na frente.
	for z: float in [-3.0, 3.6]:
		_box(h, Vector3(1.0, 0.08, 2.0), Vector3(w * 0.5 + 2.4, 0.78, z), Palette.WOOD)
		_box(h, Vector3(0.6, 0.76, 0.2), Vector3(w * 0.5 + 2.4, 0.38, z), Palette.TIMBER)
		_solid_box(h, Vector3(1.0, 0.8, 2.0), Vector3(w * 0.5 + 2.4, 0.4, z))
	_lantern(h, Vector3(w * 0.5 + 0.5, 3.4, -1.0), 2.2)


# ---------------------------------------------------------------- Acampamento

func _build_acampamento() -> void:
	var g: Node3D = _group("Acampamento")
	# Paliçada de estacas em volta, com portão na estrada (sul).
	var r: Vector2 = Vector2(26.0, 24.0)
	var c: Vector3 = Vector3(0, 0, -6.0)
	_palisade(g, c + Vector3(-r.x, 0, -r.y), c + Vector3(r.x, 0, -r.y))
	_palisade(g, c + Vector3(r.x, 0, -r.y), c + Vector3(r.x, 0, r.y))
	_palisade(g, c + Vector3(-r.x, 0, r.y), c + Vector3(-r.x, 0, -r.y))
	_palisade(g, c + Vector3(-r.x, 0, r.y), c + Vector3(road_x(c.z + r.y) - 3.5, 0, r.y))
	_palisade(g, c + Vector3(road_x(c.z + r.y) + 3.5, 0, r.y), c + Vector3(r.x, 0, r.y))
	for sx: float in [-3.5, 3.5]:
		var post: Vector3 = Vector3(road_x(c.z + r.y) + sx, 0, c.z + r.y)
		_box(g, Vector3(0.5, 4.2, 0.5), post + Vector3(0, 2.1, 0), Palette.TIMBER)
		_banner_pole(g, post + Vector3(0, 0, 1.0))
	# Tendas em fileiras dos dois lados da estrada.
	for row: int in 3:
		for k: int in 4:
			var z: float = c.z + r.y - 7.0 - k * 7.0
			var x: float = -9.0 - row * 5.0
			_tent(g, Vector3(road_x(z) + x, 0, z), PI * 0.5, row == 0 and k == 1)
			if not (row == 0 and k == 0):
				_tent(g, Vector3(road_x(z) - x, 0, z), -PI * 0.5, false)
	# Tenda do escrivão (maior, aberta) e mesa; carroças de suprimento.
	var desk: Vector3 = Vector3(road_x(c.z + r.y - 7.0) + 8.0, 0, c.z + r.y - 7.0)
	_pavilion(g, desk)
	contact_name = "Escrivão Lenz"
	contact = _person("lenz", contact_name, lenz_sheet(), desk + Vector3(0.9, 0, 0), -PI * 0.5, false)
	var wag: Vector3 = Vector3(road_x(-8.0) - 7.5, 0, -8.0)
	_cart(g, wag, PI * 0.5)
	_cart(g, wag + Vector3(-0.5, 0, -4.2), PI * 0.5 + 0.2)
	for i: int in 6:
		_sphere(g, 0.38, wag + Vector3(1.8 + (i % 3) * 0.6, 0.32 + (i / 3) * 0.5, -2.0 + (i % 2) * 0.3), Color("#C9B28A"), Vector3(1.0, 0.8, 1.3))
	_person("haskel", "Intendente Haskel", haskel_sheet(), wag + Vector3(2.6, 0, 1.6), PI * 0.5, true)
	# Fogueiras com soldados em volta.
	var fire: Vector3 = Vector3(road_x(-20.0) + 6.0, 0, -20.0)
	_campfire(g, fire)
	bed_spot = fire + Vector3(-1.8, 0, 0.6)
	bed_price = 0
	bed_kind = "relento"
	bed_label = "[E] Dormir ao relento, na fogueira, até de manhã"
	var looks: Array[CharacterSheet] = [
		npc(&"masculino", 27, 0.4, &"forte", &"quadrado", &"castanho", &"trigueira", &"curto", &"castanho", &"soldado", "Bram"),
		npc(&"masculino", 35, 0.0, &"medio", &"redondo", &"azul", &"rosada", &"raspado", &"ruivo", &"soldado", "Ott"),
		npc(&"masculino", 19, 0.2, &"magro", &"fino", &"verde", &"clara", &"curto", &"loiro_palha", &"soldado", "Pim"),
		npc(&"masculino", 42, -0.1, &"atarracado", &"oval", &"castanho_escuro", &"parda", &"careca", &"preto", &"soldado", "Dorn"),
	]
	looks[1].beard = &"cheia"
	looks[3].beard = &"por_fazer"
	for i: int in looks.size():
		var a: float = TAU * float(i) / float(looks.size()) + 0.4
		var spot: Vector3 = fire + Vector3(cos(a), 0, sin(a)) * 2.4
		_person("", "Soldado", looks[i], spot, atan2(fire.x - spot.x, fire.z - spot.z), false)
	_rack(g, Vector3(road_x(-30.0) - 5.0, 0, -30.0))
	# Tornemor no horizonte, para o leste: muralha, torres e colunas de fumaça.
	var t: Node3D = _group("Tornemor")
	t.position = Vector3(170.0, 0, -150.0)
	_sphere(t, 40.0, Vector3(0, -10, 0), Palette.HILL_FAR, Vector3(1.0, 0.45, 0.9))
	_box(t, Vector3(46, 10, 3), Vector3(0, 12, 14), Palette.STONE.darkened(0.15))
	for x: float in [-22.0, -7.0, 8.0, 23.0]:
		_cylinder(t, 3.0, 3.4, 18.0, Vector3(x, 15, 14), Palette.STONE.darkened(0.15))
		_cylinder(t, 0.0, 3.8, 5.0, Vector3(x, 26.5, 14), Palette.VALDORIA_BLUE.darkened(0.2))
	for k: int in 3:
		for j: int in 6:
			var sp: Vector3 = Vector3(-14.0 + k * 13.0 + j * 1.2, 20.0 + j * 7.0, 8.0 - j * 1.5)
			_sphere(t, 4.0 + j * 1.6, sp, Color("#5A5560").lerp(Color("#9A96A0"), j / 6.0), Vector3(1.0, 0.8, 1.0))
	_lantern_post(g, Vector3(road_x(c.z + r.y - 2.0) + 2.6, 0, c.z + r.y - 2.0))
	_torch(g, desk + Vector3(-1.8, 0, 2.2))
	_war_table(g, Vector3(road_x(-16.0) - 9.0, 0, -16.0))


## M9: tenda de comando com a mesa de guerra (mapa de Rocabrava e do campo,
## peças de madeira) e o Marechal Hartwin Strand.
func _war_table(g: Node3D, at: Vector3) -> void:
	_pavilion(g, at)
	_box(g, Vector3(1.6, 0.08, 1.1), at + Vector3(1.4, 0.95, 0), Palette.WOOD.lightened(0.05))
	_box(g, Vector3(1.4, 0.9, 0.9), at + Vector3(1.4, 0.45, 0), Palette.WOOD.darkened(0.2))
	_box(g, Vector3(1.3, 0.01, 0.85), at + Vector3(1.4, 1.0, 0), Color("#E9DCB9"))
	for i: int in 6:
		var blue: bool = i < 3
		_box(g, Vector3(0.08, 0.1, 0.05), at + Vector3(1.0 + (i % 3) * 0.3, 1.06, 0.25 if blue else -0.25),
			Palette.VALDORIA_BLUE if blue else Color("#2E2A2C"))
	_solid_box(g, Vector3(1.6, 1.0, 1.1), at + Vector3(1.4, 0.5, 0))
	var sheet: CharacterSheet = npc(&"masculino", 52, 0.5, &"forte", &"quadrado", &"cinza", &"clara", &"curto",
		&"grisalho", &"cavaleiro", "Hartwin")
	sheet.beard = &"cheia"
	sheet.marks.append(&"cicatriz_sobrancelha")
	_person("strand", "Marechal Strand", sheet, at + Vector3(2.6, 0, 0.2), -PI * 0.5, false)
	war_spot = at + Vector3(0.4, 0, 0.0)


# ---------------------------------------------------------------- Estrada

func _build_estrada() -> void:
	var g: Node3D = _group("Trecho")
	# Tronco caído, pedras e um marco de distância quebrado.
	var log_pos: Vector3 = Vector3(road_x(-16.0) - 4.5, 0, -16.0)
	var logm: MeshInstance3D = _cylinder(g, 0.35, 0.4, 6.0, log_pos + Vector3(0, 0.35, 0), Palette.WOOD.darkened(0.15))
	logm.rotation = Vector3(0, 0.4, PI * 0.5)
	for i: int in 9:
		var z: float = _rng.randf_range(-40.0, 40.0)
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		_sphere(g, _rng.randf_range(0.4, 1.1), Vector3(road_x(z) + side * _rng.randf_range(4.0, 12.0), 0.1, z),
			Palette.STONE.darkened(_rng.randf_range(0.0, 0.2)), Vector3(1.3, 0.6, 1.0))
	var stone: Vector3 = Vector3(road_x(6.0) + 3.0, 0, 6.0)
	_cylinder(g, 0.3, 0.35, 1.2, stone + Vector3(0, 0.6, 0), Palette.STONE)
	_solid_cylinder(g, 0.35, 1.2, stone + Vector3(0, 0.6, 0))


# ---------------------------------------------------------------- partes

func _house(parent: Node3D, pos: Vector3, yaw: float, roof_color: Color, footprint: Vector2) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	h.add_to_group(&"house")
	parent.add_child(h)
	var w: float = footprint.x
	var d: float = footprint.y
	var wall_h: float = 3.2
	var r: float = maxf(w, d) * 0.5 + 1.2
	_no_grass.append(Rect2(pos.x - r, pos.z - r, r * 2.0, r * 2.0))
	_box(h, Vector3(w + 0.2, 0.6, d + 0.2), Vector3(0, 0.3, 0), Palette.STONE_DARK)
	_box(h, Vector3(w, wall_h, d), Vector3(0, 0.6 + wall_h * 0.5, 0), Palette.PLASTER)
	var top: float = 0.6 + wall_h
	for face: float in [-1.0, 1.0]:
		var zf: float = face * (d * 0.5 + 0.03)
		for x: float in [-w * 0.5 + 0.1, 0.0, w * 0.5 - 0.1]:
			_box(h, Vector3(0.18, wall_h, 0.08), Vector3(x, 0.6 + wall_h * 0.5, zf), Palette.TIMBER)
		for y: float in [0.7, top - 0.1]:
			_box(h, Vector3(w, 0.18, 0.08), Vector3(0, y, zf), Palette.TIMBER)
		var xf: float = face * (w * 0.5 + 0.03)
		for z: float in [-d * 0.5 + 0.1, d * 0.5 - 0.1]:
			_box(h, Vector3(0.08, wall_h, 0.18), Vector3(xf, 0.6 + wall_h * 0.5, z), Palette.TIMBER)
	_box(h, Vector3(1.1, 2.0, 0.12), Vector3(0, 1.6, d * 0.5 + 0.06), Palette.TIMBER)
	for wx: float in [-w * 0.32, w * 0.32]:
		_box(h, Vector3(0.8, 0.7, 0.1), Vector3(wx, 2.6, d * 0.5 + 0.06), Palette.VALDORIA_BLUE.lightened(0.1))
	var roof: PrismMesh = PrismMesh.new()
	roof.size = Vector3(d + 1.2, 2.4, w + 1.0)
	_mesh(h, roof, Vector3(0, top + 1.2, 0), roof_color, Vector3(0, PI * 0.5, 0))
	_box(h, Vector3(0.6, 1.8, 0.6), Vector3(w * 0.28, top + 1.8, -d * 0.18), Palette.STONE)
	_solid_box(h, Vector3(w + 0.2, top, d + 0.2), Vector3(0, top * 0.5, 0))
	_solid_box(h, Vector3(w + 1.0, 2.4, d + 1.2), Vector3(0, top + 1.2, 0))


func _shed(parent: Node3D, pos: Vector3, w: float, d: float, roof_color: Color) -> void:
	_no_grass.append(Rect2(pos.x - w * 0.5 - 1.0, pos.z - d * 0.5 - 1.0, w + 2.0, d + 2.0))
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			_box(parent, Vector3(0.22, 2.6, 0.22), pos + Vector3(x, 1.3, z), Palette.TIMBER)
	_box(parent, Vector3(0.12, 2.2, d), pos + Vector3(w * 0.5, 1.1, 0), Palette.WOOD.darkened(0.08))
	for side: float in [1.0, -1.0]:
		_box(parent, Vector3(w + 0.8, 0.12, d * 0.62), pos + Vector3(0, 3.0, side * d * 0.26), roof_color, Vector3(side * 0.45, 0, 0))
	for i: int in 3:
		_box(parent, Vector3(1.0, 0.5, 0.6), pos + Vector3(w * 0.25 - i * 0.4, 0.25 + (0.5 if i == 1 else 0.0), 1.0), Palette.WHEAT.darkened(0.05 * i))
	_solid_box(parent, Vector3(0.3, 2.4, d), pos + Vector3(w * 0.5, 1.2, 0))


func _hay_barn(parent: Node3D, pos: Vector3) -> void:
	_shed(parent, pos, 5.0, 3.6, Color("#8A6A48"))
	for i: int in 5:
		_box(parent, Vector3(1.1, 0.55, 0.7), pos + Vector3(-1.2 + (i % 3) * 1.1, 0.28 + (i / 3) * 0.55, -0.6), Palette.WHEAT.darkened(0.04 * i))


func _stall(parent: Node3D, pos: Vector3, awning: Color) -> void:
	_no_grass.append(Rect2(pos.x - 2.5, pos.z - 2.5, 5.0, 5.0))
	for c: Vector3 in [Vector3(-1.0, 0, -1.4), Vector3(1.4, 0, -1.4), Vector3(-1.0, 0, 1.4), Vector3(1.4, 0, 1.4)]:
		_cylinder(parent, 0.05, 0.06, 2.4, pos + c + Vector3(0, 1.2, 0), Palette.TIMBER)
	_box(parent, Vector3(2.8, 0.06, 3.2), pos + Vector3(0.2, 2.42, 0), awning, Vector3(0, 0, 0.1))
	_box(parent, Vector3(0.9, 0.08, 2.6), pos + Vector3(-0.6, 0.85, 0), Palette.WOOD)
	_box(parent, Vector3(0.8, 0.8, 2.4), pos + Vector3(-0.6, 0.42, 0), Palette.WOOD.darkened(0.15))
	for i: int in 5:
		_fish(parent, pos + Vector3(-0.6, 0.93, -1.0 + i * 0.5), _rng.randf_range(-0.3, 0.3))
	_solid_box(parent, Vector3(1.0, 0.9, 2.6), pos + Vector3(-0.6, 0.45, 0))


func _fish(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var f: MeshInstance3D = _sphere(parent, 0.12, pos, Color("#A9B3B8"), Vector3(2.2, 0.6, 0.9))
	f.rotation.y = yaw
	var tail: MeshInstance3D = _box(parent, Vector3(0.12, 0.1, 0.02), pos + Vector3(cos(yaw) * -0.3, 0, sin(yaw) * 0.3), Color("#8A949A"))
	tail.rotation.y = yaw


func _fish_rack(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)
	_no_grass.append(Rect2(pos.x - 2.0, pos.z - 2.0, 4.0, 4.0))
	for x: float in [-1.4, 1.4]:
		_box(g, Vector3(0.1, 1.8, 0.1), Vector3(x, 0.9, 0), Palette.TIMBER)
	_box(g, Vector3(3.0, 0.06, 0.06), Vector3(0, 1.75, 0), Palette.TIMBER)
	for i: int in 7:
		var f: MeshInstance3D = _sphere(g, 0.1, Vector3(-1.2 + i * 0.4, 1.45, 0), Color("#C8B07A"), Vector3(0.7, 2.4, 0.5))
		f.rotation.z = 0.05 * (i % 3 - 1)
	_solid_box(g, Vector3(3.0, 1.8, 0.3), Vector3(0, 0.9, 0))


func _net_rack(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)
	_no_grass.append(Rect2(pos.x - 2.0, pos.z - 2.0, 4.0, 4.0))
	for x: float in [-1.5, 1.5]:
		_box(g, Vector3(0.1, 2.0, 0.1), Vector3(x, 1.0, 0), Palette.TIMBER)
	_box(g, Vector3(3.2, 0.06, 0.06), Vector3(0, 1.95, 0), Palette.TIMBER)
	var net: MeshInstance3D = _box(g, Vector3(2.9, 1.4, 0.03), Vector3(0, 1.2, 0), Color("#8E9A8A"))
	net.transparency = 0.35
	for i: int in 4:
		_sphere(g, 0.08, Vector3(-1.2 + i * 0.8, 0.5, 0), Color("#C9A24A"))
	_solid_box(g, Vector3(3.2, 2.0, 0.3), Vector3(0, 1.0, 0))


func _boat(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)
	_no_grass.append(Rect2(pos.x - 2.5, pos.z - 2.5, 5.0, 5.0))
	var hull: MeshInstance3D = _sphere(g, 0.8, Vector3(0, 0.3, 0), Palette.WOOD.darkened(0.1), Vector3(1.0, 0.45, 2.6))
	hull.rotation.z = PI
	_box(g, Vector3(0.9, 0.05, 0.2), Vector3(0, 0.62, 0.6), Palette.WOOD)
	_box(g, Vector3(0.06, 0.05, 2.4), Vector3(0.3, 0.68, 0), Palette.TIMBER, Vector3(0, 0.2, 0))
	_solid_box(g, Vector3(1.5, 0.7, 4.0), Vector3(0, 0.35, 0))


func _cart(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var c: Node3D = Node3D.new()
	c.position = pos
	c.rotation.y = yaw
	parent.add_child(c)
	_no_grass.append(Rect2(pos.x - 2.2, pos.z - 2.2, 4.4, 4.4))
	_box(c, Vector3(1.6, 0.5, 2.6), Vector3(0, 0.95, 0), Palette.WOOD)
	for sx: float in [-0.9, 0.9]:
		var wheel: MeshInstance3D = _cylinder(c, 0.55, 0.55, 0.15, Vector3(sx, 0.55, 0.3), Palette.TIMBER)
		wheel.rotation.z = PI * 0.5
	_box(c, Vector3(0.1, 0.1, 2.2), Vector3(-0.4, 0.8, 2.2), Palette.WOOD)
	_box(c, Vector3(0.1, 0.1, 2.2), Vector3(0.4, 0.8, 2.2), Palette.WOOD)
	var cover: MeshInstance3D = _cylinder(c, 0.85, 0.85, 2.4, Vector3(0, 1.3, 0), Color("#E6DCC4"))
	cover.rotation.x = PI * 0.5
	cover.scale = Vector3(1.0, 1.0, 0.8)
	_solid_box(c, Vector3(1.8, 2.0, 2.8), Vector3(0, 1.0, 0))


func _tent(parent: Node3D, pos: Vector3, yaw: float, flag: bool) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)
	_no_grass.append(Rect2(pos.x - 2.4, pos.z - 2.4, 4.8, 4.8))
	var canvas: Color = Color("#E3D8BE").darkened(_rng.randf_range(0.0, 0.12))
	var p: PrismMesh = PrismMesh.new()
	p.size = Vector3(3.0, 2.2, 3.6)
	_mesh(g, p, Vector3(0, 1.1, 0), canvas)
	_box(g, Vector3(0.9, 1.5, 0.04), Vector3(0, 0.75, 1.81), canvas.darkened(0.35))
	_box(g, Vector3(0.08, 0.08, 3.8), Vector3(0, 2.2, 0), Palette.TIMBER)
	if flag:
		_box(g, Vector3(0.05, 1.2, 0.05), Vector3(0, 2.8, 1.6), Palette.TIMBER)
		_box(g, Vector3(0.6, 0.4, 0.03), Vector3(0.3, 3.2, 1.6), Palette.VALDORIA_BLUE)
	_solid_box(g, Vector3(3.0, 2.0, 3.6), Vector3(0, 1.0, 0))


func _pavilion(parent: Node3D, pos: Vector3) -> void:
	_no_grass.append(Rect2(pos.x - 3.0, pos.z - 3.0, 6.0, 6.0))
	for c: Vector3 in [Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(-2, 0, 2), Vector3(2, 0, 2)]:
		_cylinder(parent, 0.06, 0.07, 2.6, pos + c + Vector3(0, 1.3, 0), Palette.TIMBER)
	var top: CylinderMesh = CylinderMesh.new()
	top.top_radius = 0.0
	top.bottom_radius = 3.4
	top.height = 1.6
	top.radial_segments = 4
	var roof: MeshInstance3D = _mesh(parent, top, pos + Vector3(0, 3.4, 0), Palette.VALDORIA_BLUE.lightened(0.2), Vector3(0, PI * 0.25, 0))
	roof.name = "Pavilhao"
	_box(parent, Vector3(0.9, 0.08, 1.8), pos + Vector3(-0.2, 0.8, 0), Palette.WOOD)
	_box(parent, Vector3(0.8, 0.76, 1.6), pos + Vector3(-0.2, 0.38, 0), Palette.WOOD.darkened(0.15))
	_box(parent, Vector3(0.4, 0.04, 0.55), pos + Vector3(-0.2, 0.86, -0.3), Color("#F4E7C9"), Vector3(0, 0.2, 0))
	_box(parent, Vector3(0.3, 0.2, 0.2), pos + Vector3(-0.3, 0.94, 0.5), Color("#7A2E2E"))
	_solid_box(parent, Vector3(1.0, 0.9, 1.9), pos + Vector3(-0.2, 0.45, 0))


func _palisade(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var n: int = maxi(2, int(length / 0.45))
	var stake: CylinderMesh = CylinderMesh.new()
	stake.top_radius = 0.02
	stake.bottom_radius = 0.2
	stake.height = 3.4
	stake.radial_segments = 6
	var xf: Array[Transform3D] = []
	for i: int in n:
		var p: Vector3 = a.lerp(b, (float(i) + 0.5) / float(n))
		var h: float = _rng.randf_range(0.9, 1.1)
		xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, h, 1.0)), p + Vector3(0, 1.7 * h, 0)))
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stake
	mm.instance_count = xf.size()
	for i: int in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Toon.material(Palette.WOOD.darkened(0.1))
	parent.add_child(mmi)
	var dir: Vector3 = (b - a).normalized()
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = (a + b) * 0.5 + Vector3(0, 1.7, 0)
	body.rotation.y = atan2(dir.x, dir.z)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.4, 3.4, length)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


func _campfire(parent: Node3D, pos: Vector3) -> void:
	_no_grass.append(Rect2(pos.x - 3.5, pos.z - 3.5, 7.0, 7.0))
	for i: int in 8:
		var a: float = TAU * i / 8.0
		_sphere(parent, 0.2, pos + Vector3(cos(a) * 0.7, 0.1, sin(a) * 0.7), Palette.STONE_DARK, Vector3(1.2, 0.7, 1.0))
	for i: int in 3:
		var l: MeshInstance3D = _cylinder(parent, 0.07, 0.08, 1.2, pos + Vector3(0, 0.2, 0), Palette.TIMBER.darkened(0.3))
		l.rotation = Vector3(PI * 0.5, i * 1.05, 0)
	_flame(parent, pos + Vector3(0, 0.45, 0), 0.35, 0.8, Color("#FF9A3C"))
	_flame(parent, pos + Vector3(0, 0.4, 0), 0.22, 1.1, Color("#FFD36B"))
	_light(parent, pos + Vector3(0, 1.0, 0), Color("#FF9E52"), 2.6, 9.0, 0.25, true)
	_solid_cylinder(parent, 0.8, 0.6, pos + Vector3(0, 0.3, 0))


func _rack(parent: Node3D, pos: Vector3) -> void:
	_box(parent, Vector3(2.4, 0.1, 0.1), pos + Vector3(0, 1.4, 0), Palette.TIMBER)
	for x: float in [-1.1, 1.1]:
		_box(parent, Vector3(0.1, 1.5, 0.5), pos + Vector3(x, 0.75, 0), Palette.TIMBER)
	for i: int in 5:
		var sp: MeshInstance3D = _cylinder(parent, 0.025, 0.03, 2.6, pos + Vector3(-0.9 + i * 0.45, 1.3, 0.1), Palette.WOOD)
		sp.rotation.x = -0.25
		_box(parent, Vector3(0.06, 0.25, 0.02), pos + Vector3(-0.9 + i * 0.45, 2.55, -0.22), Color("#9EA6AE"), Vector3(-0.25, 0, 0))
	_solid_box(parent, Vector3(2.4, 1.6, 0.6), pos + Vector3(0, 0.8, 0))


func _banner_pole(parent: Node3D, pos: Vector3) -> void:
	_cylinder(parent, 0.05, 0.06, 4.6, pos + Vector3(0, 2.3, 0), Palette.TIMBER)
	_box(parent, Vector3(0.05, 1.3, 0.8), pos + Vector3(0, 3.7, 0.45), Palette.VALDORIA_BLUE)
	_box(parent, Vector3(0.06, 0.45, 0.22), pos + Vector3(0, 3.75, 0.45), Palette.VALDORIA_SILVER)
	_box(parent, Vector3(0.06, 0.12, 0.4), pos + Vector3(0, 4.0, 0.45), Palette.VALDORIA_SILVER)
	_solid_cylinder(parent, 0.1, 4.6, pos + Vector3(0, 2.3, 0))


func _hitching_post(local: Vector3) -> void:
	var g: Node3D = _group("Amarra")
	var rail: Vector3 = local + Vector3(1.4, 0, 0)
	for z: float in [-1.0, 1.0]:
		_box(g, Vector3(0.16, 1.1, 0.16), rail + Vector3(0, 0.55, z), Palette.TIMBER)
	_box(g, Vector3(0.1, 0.1, 2.2), rail + Vector3(0, 1.0, 0), Palette.WOOD)
	_solid_box(g, Vector3(0.2, 1.1, 2.2), rail + Vector3(0, 0.55, 0))


func _lantern_post(parent: Node3D, base: Vector3) -> void:
	_cylinder(parent, 0.04, 0.05, 2.2, base + Vector3(0, 1.1, 0), Palette.TIMBER)
	_box(parent, Vector3(0.4, 0.05, 0.05), base + Vector3(0.18, 2.15, 0), Palette.TIMBER)
	_lantern(parent, base + Vector3(0.34, 1.98, 0), 1.8)


func _lantern(parent: Node3D, pos: Vector3, energy: float) -> void:
	_box(parent, Vector3(0.14, 0.2, 0.14), pos, Color("#3A2C22"))
	_flame(parent, pos + Vector3(0, -0.02, 0), 0.05, 0.12, Color("#FFD36B"))
	_light(parent, pos + Vector3(0, 0.1, 0), Color("#FFC277"), energy, 6.0, 0.0, true)


func _torch(parent: Node3D, base: Vector3) -> void:
	_cylinder(parent, 0.04, 0.05, 1.9, base + Vector3(0, 0.95, 0), Palette.TIMBER)
	_flame(parent, base + Vector3(0, 2.05, 0), 0.1, 0.3, Color("#FF9A3C"))
	_light(parent, base + Vector3(0, 2.3, 0), Color("#FF9E52"), 1.8, 7.0, 0.0, true)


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


# ---------------------------------------------------------------- chão, grama, árvores

const GROUND_SHADER: Shader = preload("res://shaders/ground.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://shaders/foliage.gdshader")


func _build_ground() -> void:
	var g: Node3D = _group("Ground")
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(320, 320)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter(&"shadow_tint", Palette.SHADOW_TINT)
	var grass: Color = Palette.GRASS
	var grass_dark: Color = Palette.GRASS_DARK
	if place_id == &"acampamento":
		# Terra pisada de exército: grama mais seca e amarelada.
		grass = Palette.GRASS.lerp(Palette.DIRT, 0.35)
		grass_dark = Palette.GRASS_DARK.lerp(Palette.DIRT_DARK, 0.35)
	elif place_id == &"marco_velho" or place_id == WorldMap.ROAD:
		grass = Palette.GRASS.darkened(0.08)
		grass_dark = Palette.GRASS_DARK.darkened(0.1)
	mat.set_shader_parameter(&"grass", grass)
	mat.set_shader_parameter(&"grass_dark", grass_dark)
	mat.set_shader_parameter(&"grass_light", Palette.GRASS_LIGHT)
	mat.set_shader_parameter(&"dirt", Palette.DIRT)
	mat.set_shader_parameter(&"dirt_dark", Palette.DIRT_DARK)
	mat.set_shader_parameter(&"road_amp", ROAD_AMP)
	mat.set_shader_parameter(&"road_z_min", -HALF.y - 40.0)
	mat.set_shader_parameter(&"road_z_max", HALF.y + 40.0)
	mat.set_shader_parameter(&"road_origin", Vector2(position.x, position.z))
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "GroundMesh"
	ground.mesh = plane
	ground.material_override = mat
	g.add_child(ground)
	_solid_box(g, Vector3(320, 2, 320), Vector3(0, -1, 0))


func _grass_ok(p: Vector3, road_gap: float) -> bool:
	if absf(p.x - road_x(p.z)) < road_gap:
		return false
	for r: Rect2 in _no_grass:
		if r.has_point(Vector2(p.x, p.z)):
			return false
	return true


func _build_grass() -> void:
	var g: Node3D = _group("Grass")
	var blade: PrismMesh = PrismMesh.new()
	blade.size = Vector3(0.16, 0.55, 0.03)
	blade.material = _foliage_material(0.55, 0.07)
	var xf: Array[Transform3D] = []
	var cols: PackedColorArray = PackedColorArray()
	var tones: Array[Color] = [Palette.GRASS, Palette.GRASS_DARK, Palette.GRASS_LIGHT, Palette.LEAF]
	var tries: int = 0
	var want: int = 2400 if place_id == &"acampamento" else 5400
	while xf.size() < want and tries < 20000:
		tries += 1
		var p: Vector3 = Vector3(_rng.randf_range(-HALF.x, HALF.x), 0, _rng.randf_range(-HALF.y, HALF.y))
		if not _grass_ok(p, 2.4):
			continue
		var tone: Color = tones[_rng.randi() % tones.size()]
		var yaw: float = _rng.randf() * TAU
		var hgt: float = _rng.randf_range(0.6, 1.3)
		for k: int in 3:
			var b: Basis = Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), yaw + k * 2.1, _rng.randf_range(-0.35, 0.35)))
			b = b.scaled(Vector3(1, hgt, 1))
			xf.append(Transform3D(b, p + Vector3(_rng.randf_range(-0.12, 0.12), 0.27 * hgt, _rng.randf_range(-0.12, 0.12))))
			cols.append(tone.lerp(Color.WHITE, _rng.randf_range(0.0, 0.08)))
	_multimesh(g, "Blades", blade, xf, cols)
	var flower: SphereMesh = SphereMesh.new()
	flower.radius = 0.09
	flower.height = 0.12
	flower.radial_segments = 8
	flower.rings = 4
	flower.material = _foliage_material(0.12, 0.05)
	var fxf: Array[Transform3D] = []
	var fcols: PackedColorArray = PackedColorArray()
	var petals: Array[Color] = [Palette.FLOWER_WHITE, Palette.FLOWER_YELLOW, Palette.FLOWER_LILAC, Palette.FLOWER_RED]
	for patch: int in 30:
		var c: Vector3 = Vector3(_rng.randf_range(-HALF.x, HALF.x), 0, _rng.randf_range(-HALF.y, HALF.y))
		var col: Color = petals[_rng.randi() % petals.size()]
		for k: int in 12:
			var p: Vector3 = c + Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.6, 1.6))
			if _grass_ok(p, 2.6):
				fxf.append(Transform3D(Basis.IDENTITY, p + Vector3(0, _rng.randf_range(0.18, 0.35), 0)))
				fcols.append(col)
	_multimesh(g, "Flowers", flower, fxf, fcols)


func _foliage_material(blade_height: float, sway: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter(&"shadow_tint", Palette.SHADOW_TINT)
	mat.set_shader_parameter(&"blade_height", blade_height)
	mat.set_shader_parameter(&"sway", sway)
	return mat


func _multimesh(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D], colors: PackedColorArray) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i].srgb_to_linear())
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Árvores dentro da área (com colisão) e uma cortina delas fora (só vista).
func _build_trees(count: int) -> void:
	var g: Node3D = _group("Trees")
	var season: StringName = GameState.season()
	var placed: int = 0
	var tries: int = 0
	while placed < count and tries < 600:
		tries += 1
		var p: Vector3 = Vector3(_rng.randf_range(-HALF.x + 3.0, HALF.x - 3.0), 0, _rng.randf_range(-HALF.y + 3.0, HALF.y - 3.0))
		if not _grass_ok(p, 6.0) or Vector2(p.x, p.z).distance_to(Vector2(spawn_local().x, spawn_local().z)) < 8.0:
			continue
		if place_id == &"acampamento" and absf(p.x) < 30.0 and p.z > -34.0 and p.z < 22.0:
			continue
		_tree(g, p, _rng.randf_range(0.8, 1.3), season, true)
		placed += 1
	for i: int in 46:
		var a: float = TAU * float(i) / 46.0 + _rng.randf_range(-0.05, 0.05)
		var p2: Vector3 = Vector3(cos(a) * (HALF.x + 12.0), 0, sin(a) * (HALF.y + 12.0)) * _rng.randf_range(1.0, 1.25)
		if absf(p2.x - road_x(p2.z)) < 7.0:
			continue
		_tree(g, p2, _rng.randf_range(1.1, 1.6), season, false)


func _tree(g: Node3D, p: Vector3, s: float, season: StringName, solid: bool) -> void:
	var leaf: Color = Palette.LEAF.lerp(Palette.GRASS_LIGHT, _rng.randf_range(0.0, 0.4))
	if season == &"outono":
		leaf = [Color("#E0892F"), Color("#D9A13B"), Color("#B8452E"), Palette.LEAF][_rng.randi() % 4]
	elif season == &"inverno":
		leaf = Color("#7E7466")
	if place_id == &"marco_velho" or place_id == WorldMap.ROAD:
		leaf = leaf.darkened(0.1)
	var trunk: MeshInstance3D = _cylinder(g, 0.2 * s, 0.38 * s, 2.8 * s, p + Vector3(0, 1.4 * s, 0), Palette.WOOD)
	trunk.rotation.z = _rng.randf_range(-0.06, 0.06)
	_sphere(g, 1.7 * s, p + Vector3(0, 3.4 * s, 0), leaf.darkened(0.12))
	for k: int in 4:
		var a: float = k * TAU / 4.0 + _rng.randf() * 0.5
		var off: Vector3 = Vector3(cos(a) * 1.1, _rng.randf_range(0.0, 0.9), sin(a) * 1.1) * s
		_sphere(g, _rng.randf_range(0.85, 1.15) * s, p + Vector3(0, 3.5 * s, 0) + off, leaf)
	_sphere(g, 1.0 * s, p + Vector3(0.1, 4.6 * s, 0.1), leaf.lightened(0.08))
	if solid:
		_solid_cylinder(g, 0.4 * s, 3.0 * s, p + Vector3(0, 1.5 * s, 0))


func _build_hills() -> void:
	var g: Node3D = _group("Hills")
	for k: int in 7:
		var x: float = lerpf(-200.0, 200.0, float(k) / 6.0) + _rng.randf_range(-15, 15)
		_sphere(g, _rng.randf_range(45.0, 70.0), Vector3(x, 0, -170.0 + _rng.randf_range(-15, 15)),
			Palette.HILL_FAR, Vector3(1.0, 0.4, 0.8))
	for side: float in [-1.0, 1.0]:
		for k: int in 3:
			_sphere(g, 34.0, Vector3(side * 120.0, 0, 50.0 - k * 60.0), Palette.GRASS_DARK, Vector3(0.8, 0.35, 1.0))


func _build_bounds() -> void:
	var g: Node3D = _group("Bounds")
	_solid_box(g, Vector3(1, 20, HALF.y * 2.0), Vector3(-HALF.x, 10, 0))
	_solid_box(g, Vector3(1, 20, HALF.y * 2.0), Vector3(HALF.x, 10, 0))
	_solid_box(g, Vector3(HALF.x * 2.0, 20, 1), Vector3(0, 10, HALF.y))
	_solid_box(g, Vector3(HALF.x * 2.0, 20, 1), Vector3(0, 10, -HALF.y))


# ---------------------------------------------------------------- blocos

func _group(node_name: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	add_child(n)
	return n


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
	m.radial_segments = 16
	m.rings = 1
	return _mesh(parent, m, pos, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 20
	m.rings = 10
	var mi: MeshInstance3D = _mesh(parent, m, pos, color)
	mi.scale = squash
	return mi


func _solid_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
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
