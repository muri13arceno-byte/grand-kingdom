class_name LevasCamp
extends Node3D
## Acampamento das levas, em volta do Pátio das Levas (M5): mesa do Frei Odo sob
## o toldo azul, o Sargento Gamell, Sir Edric com o estandarte, o barracão do
## Cabo Tibald com os irmãos Pell, o Wim, o Ansel e a forca.
## Cuida de:
## - conversas: E perto de alguém pede a conversa (a cena principal abre a caixa);
## - brigas pedidas pelas falas ("pell": você contra os dois Pell, de porrete;
##   "ansel": no soco). Perder para os Pell custa a bolsa.
## Posições em coordenadas do mundo (o nó fica na origem). Gerado por código.

enum Phase { IDLE, FIGHT, OUTRO }

const TALK_DISTANCE: float = 2.4
const LEAVE_DISTANCE: float = 14.0
const OUTRO_TIME: float = 3.5
const FISTS: WeaponData = preload("res://data/weapons/punhos.tres")
const CLUB: WeaponData = preload("res://data/weapons/porrete.tres")

## Lugares (mundo). O pátio fica em x −20, z 12, com a entrada virada para a estrada (+x).
const ODO_SPOT: Vector3 = Vector3(-5.8, 0.0, 16.2)
const TABLE_SPOT: Vector3 = Vector3(-4.7, 0.0, 16.2)
const GAMELL_SPOT: Vector3 = Vector3(-7.8, 0.0, 12.4)
const EDRIC_SPOT: Vector3 = Vector3(-8.8, 0.0, 9.4)
const ANSEL_SPOT: Vector3 = Vector3(-9.8, 0.1, 18.8)
const BARRACKS_SPOT: Vector3 = Vector3(-20.0, 0.0, 26.8)
const TIBALD_SPOT: Vector3 = Vector3(-17.0, 0.0, 22.8)
const HOB_SPOT: Vector3 = Vector3(-18.4, 0.1, 23.4)
const DICK_SPOT: Vector3 = Vector3(-15.6, 0.1, 23.4)
const WIM_SPOT: Vector3 = Vector3(-23.6, 0.0, 22.6)
const GALLOWS_SPOT: Vector3 = Vector3(-2.2, 0.0, 26.0)

## Brigas que as falas podem pedir.
const FIGHTS: Dictionary[String, Dictionary] = {
	"pell": {"title": "Irmãos Pell", "foes": ["hob", "dick"]},
	"ansel": {"title": "Ansel de Morvo", "foes": ["ansel"], "fists": true},
}

## Legenda (quem fala, texto, segundos).
signal line(speaker: String, text: String, seconds: float)
signal prompt_changed(text: String)
## E perto de alguém: id da conversa (DialogueLibrary).
signal talk_requested(dialogue_id: String)
signal fight_started(title: String, foes: Array[Fighter])
signal fight_count(standing: int, total: int)
## result: "venceu", "perdeu" ou "fugiu".
signal fight_finished(id: String, result: String)

var player: Player
var phase: Phase = Phase.IDLE
## Quem fala: id da conversa → {"node": Node3D, "name": String}.
var talkers: Dictionary[String, Dictionary] = {}
var hob: NpcFighter
var dick: NpcFighter
var ansel: NpcFighter
var fight_id: String = ""
var foes: Array[NpcFighter] = []

var _models: Array[PlayerModel] = []
var _timer: float = 0.0
var _prompt: String = ""
var _fight_center: Vector3 = Vector3.ZERO
var _home: Dictionary = {}


func _ready() -> void:
	_build_props()
	_talker_model("frei_odo", "Frei Odo", odo_sheet(), ODO_SPOT, PI * 0.5)
	_talker_model("gamell", "Sargento Gamell", gamell_sheet(), GAMELL_SPOT, PI * 0.5)
	_talker_model("edric", "Sir Edric", edric_sheet(), EDRIC_SPOT, PI * 0.5)
	_talker_model("tibald", "Cabo Tibald", tibald_sheet(), TIBALD_SPOT, 0.0)
	_talker_model("wim", "Wim", wim_sheet(), WIM_SPOT, PI * 0.25)
	hob = _fighter("Hob", pell_sheet(22, 0.4), HOB_SPOT, CLUB, 6, 6, 8, 11)
	dick = _fighter("Dick", pell_sheet(20, -0.3), DICK_SPOT, CLUB, 5, 5, 6, 12)
	ansel = _fighter("Ansel", ansel_sheet(), ANSEL_SPOT, FISTS, 5, 6, 30, 13)
	ansel.read_chance = 0.45
	talkers["ansel"] = {"node": ansel, "name": "Ansel"}


func setup(p: Player) -> void:
	player = p
	p.fighter.downed.connect(_on_player_down)


func is_busy() -> bool:
	return phase != Phase.IDLE


# ---------------------------------------------------------------- fichas

static func odo_sheet() -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", 34, 0.35, &"magro", &"fino", &"azul", &"clara", &"raspado", &"castanho", &"clero")
	s.nose_length = -0.3
	s.mouth_width = -0.4
	s.ear_size = 0.5
	s.first_name = "Odo"
	return s


static func gamell_sheet() -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", 48, 0.25, &"atarracado", &"quadrado", &"castanho", &"rosada", &"raspado", &"ruivo", &"soldado")
	s.beard = &"cheia"
	s.nose_width = 0.6
	s.brows = &"grossa"
	s.first_name = "Hroth"
	s.family_name = "Gamell"
	return s


static func edric_sheet() -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", 35, 0.95, &"medio", &"fino", &"cinza", &"clara", &"curto", &"castanho_escuro", &"cavaleiro")
	s.marks = [&"cicatriz_bochecha"]
	s.brows = &"reta"
	s.first_name = "Edric"
	s.family_name = "Vane"
	return s


static func tibald_sheet() -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", 30, 0.05, &"magro", &"fino", &"castanho", &"trigueira", &"curto", &"castanho", &"soldado")
	s.beard = &"por_fazer"
	s.nose_length = 0.7
	s.nose_width = -0.5
	s.mouth_width = -0.5
	s.ear_size = 0.6
	s.eye_shape = &"estreito"
	s.first_name = "Tibald"
	return s


static func pell_sheet(age: int, face: float) -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", age, 0.9, &"forte", &"redondo", &"castanho", &"rosada", &"raspado", &"castanho", &"campones")
	s.nose_width = 0.4 + face * 0.3
	s.mouth_width = face
	s.ear_size = 0.3
	s.brows = &"grossa"
	s.first_name = "Pell"
	return s


static func wim_sheet() -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", 15, 0.0, &"magro", &"redondo", &"azul", &"clara", &"curto", &"loiro_palha", &"campones")
	s.eye_shape = &"grande"
	s.ear_size = 1.0
	s.marks = [&"sardas"]
	s.first_name = "Wim"
	return s


static func ansel_sheet() -> CharacterSheet:
	var s: CharacterSheet = _sheet(&"masculino", 17, 0.7, &"medio", &"oval", &"verde", &"clara", &"curto", &"preto", &"nobre")
	s.brows = &"arqueada"
	s.nose_width = -0.4
	s.first_name = "Ansel"
	s.family_name = "de Morvo"
	return s


static func _sheet(sex: StringName, age: int, height: float, build: StringName, face: StringName, eyes: StringName,
		skin: StringName, hair: StringName, hair_color: StringName, outfit: StringName) -> CharacterSheet:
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
	return s


# ---------------------------------------------------------------- gente

## Põe mais alguém para conversar (M6: a vivandeira e o guarda, feitos fora daqui).
func add_talker(id: String, display: String, node: Node3D) -> void:
	talkers[id] = {"node": node, "name": display}
	if node is PlayerModel and not _models.has(node):
		_models.append(node as PlayerModel)


## Tira alguém da lista (M8: gente de outra região, ao sair dela).
func remove_talker(id: String) -> void:
	if not talkers.has(id):
		return
	var node: Node3D = talkers[id]["node"]
	talkers.erase(id)
	if node is PlayerModel:
		_models.erase(node)


func _talker_model(id: String, display: String, sheet: CharacterSheet, spot: Vector3, yaw: float) -> void:
	var m: PlayerModel = PlayerModel.new()
	m.name = display.replace(" ", "")
	m.sheet = sheet
	m.position = spot + Vector3(0.0, 0.05, 0.0)
	m.rotation.y = yaw
	add_child(m)
	_models.append(m)
	_solid_capsule(spot)
	talkers[id] = {"node": m, "name": display}


func _fighter(display: String, sheet: CharacterSheet, spot: Vector3, weapon: WeaponData,
		forca: int, vigor: int, esgrima: int, ai_seed: int) -> NpcFighter:
	var n: NpcFighter = NpcFighter.new()
	n.name = display
	n.sheet = sheet
	n.display_name = display
	n.weapon = weapon
	n.forca = forca
	n.vigor = vigor
	n.esgrima = esgrima
	n.read_chance = 0.3
	n.react_min = 0.24
	n.react_max = 0.5
	n.move_speed = 2.1
	n.position = spot
	add_child(n)
	n.seed_ai(ai_seed)
	n.face(spot + Vector3(0, 0, -1), 0.0)
	_home[n] = spot
	return n


## Quem está perto para conversar ("" = ninguém).
func nearest_talker() -> String:
	if player == null or phase != Phase.IDLE or player.fighter.is_down() or player.is_mounted():
		return ""
	var best: String = ""
	var best_d: float = TALK_DISTANCE
	for id: String in talkers:
		var node: Node3D = talkers[id]["node"]
		var d: float = player.global_position.distance_to(node.global_position)
		if d <= best_d:
			best = id
			best_d = d
	return best


## Outras coisas para fazer com E no acampamento (M6: furtar, dormir), sem
## brigar com o aviso de conversa: quem fala tem a vez.
## extra_prompt() -> String ("" = nada); extra_interact() -> bool (true = usou o E).
var extra_prompt: Callable = Callable()
var extra_interact: Callable = Callable()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact"):
		return
	var id: String = nearest_talker()
	if id.is_empty():
		if phase == Phase.IDLE and extra_interact.is_valid() and extra_interact.call():
			get_viewport().set_input_as_handled()
		return
	talk_requested.emit(id)
	get_viewport().set_input_as_handled()


## Vira quem está falando para o jogador (chamado ao abrir a conversa).
func face_player(id: String) -> void:
	if not talkers.has(id) or player == null:
		return
	var node: Node3D = talkers[id]["node"]
	if node is NpcFighter:
		(node as NpcFighter).face(player.global_position, 0.0)
	else:
		var to: Vector3 = player.global_position - node.global_position
		node.rotation.y = atan2(to.x, to.z)


# ---------------------------------------------------------------- brigas

func start_fight(id: String) -> bool:
	if not FIGHTS.has(id) or phase != Phase.IDLE or player == null:
		return false
	var spec: Dictionary = FIGHTS[id]
	fight_id = id
	foes.clear()
	for who: String in spec["foes"]:
		foes.append(get(who) as NpcFighter)
	var fs: Array[Fighter] = []
	_fight_center = Vector3.ZERO
	for n: NpcFighter in foes:
		n.recover(true)
		n.set_enemies([player.fighter])
		n.active = true
		fs.append(n.fighter)
		_fight_center += n.global_position
	_fight_center /= float(foes.size())
	player.recover()
	player.fighter.opponents = fs
	player.in_fight = true
	if spec.get("fists", false):
		player.forced_weapon = FISTS
		player.apply_gear()
	phase = Phase.FIGHT
	_timer = 0.0
	fight_started.emit(String(spec["title"]), fs)
	_emit_count()
	return true


func _standing() -> int:
	var c: int = 0
	for n: NpcFighter in foes:
		if not n.fighter.is_down():
			c += 1
	return c


func _emit_count() -> void:
	fight_count.emit(_standing(), foes.size())


func _on_player_down() -> void:
	if phase == Phase.FIGHT:
		_finish("perdeu")


func _finish(result: String) -> void:
	player.fighter.cancel_attack()
	for n: NpcFighter in foes:
		n.fighter.cancel_attack()
		n.active = false
		n.set_enemies([])
	player.fighter.opponents = []
	player.in_fight = false
	if player.forced_weapon != null:
		player.forced_weapon = null
		player.apply_gear()
	var text: String = _apply_result(fight_id, result)
	line.emit("", text, OUTRO_TIME + 1.0)
	phase = Phase.OUTRO
	_timer = 0.0
	fight_finished.emit(fight_id, result)


## O que a briga muda no mundo. Retorna a frase para a tela.
func _apply_result(id: String, result: String) -> String:
	var gs: Node = get_node_or_null(^"/root/GameState")
	if gs == null:
		return ""
	match id:
		"pell":
			match result:
				"venceu":
					gs.call(&"finish_quest", "taxa_de_cama", true, "Os irmãos Pell ficaram na lama. O Tibald sumiu da porta do barracão. Ninguém mais fala em taxa de cama.")
					# Só a primeira vitória conta para o mérito e para o Wim.
					if not gs.call(&"get_flag", &"pell_vencidos", false):
						gs.call(&"add_merit", 1)
						gs.call(&"change_relation", &"wim", 2)
						Factions.change(&"companhia", 6)
					gs.call(&"remember", &"tibald", "bateu_nos_pell")
					gs.call(&"set_flag", &"depois_vinganca_tibald", true)
					gs.call(&"set_flag", &"pell_vencidos", true)
					return "Hob e Dick no chão. O Tibald recua, rindo sem graça. O pátio inteiro viu."
				"perdeu":
					gs.call(&"set_quest_stage", "taxa_de_cama", "apanhou")
					gs.call(&"remember", &"tibald", "apanhou")
					var lost: int = int(gs.get(&"coins"))
					gs.call(&"add_coins", -lost)
					return "Você acorda na lama. A taxa foi paga: com a bolsa inteira." if lost > 0 \
							else "Você acorda na lama. Nem bolsa tinha para levarem."
				_:
					gs.call(&"remember", &"tibald", "apanhou")
					Factions.change(&"companhia", -3)
					return "Você corre. Atrás, o Tibald ri alto."
		"ansel":
			match result:
				"venceu":
					gs.call(&"remember", &"ansel", "apanhou")
					return "Ansel no chão, com sangue no nariz bonito. Ele não vai esquecer."
				"perdeu":
					gs.call(&"remember", &"ansel", "bateu")
					return "Você cai. Ansel ajeita o gibão e cospe do lado. \"Enxada.\""
				_:
					gs.call(&"remember", &"ansel", "bateu")
					return "Você foge. Ansel ri para todo mundo ouvir."
	return ""


func _physics_process(delta: float) -> void:
	_timer += delta
	for m: PlayerModel in _models:
		m.animate(delta, 0.0, true)
	match phase:
		Phase.IDLE:
			_update_prompt()
		Phase.FIGHT:
			if player.global_position.distance_to(_fight_center) > LEAVE_DISTANCE:
				_finish("fugiu")
			elif _standing() == 0:
				_finish("venceu")
			else:
				_emit_count()
		Phase.OUTRO:
			if _timer >= OUTRO_TIME:
				_end_fight()


## Todos de pé e de volta ao lugar. Quem perdeu acorda ferido, mas de pé.
func _end_fight() -> void:
	if player.fighter.is_down():
		player.recover()
		player.fighter.health = player.fighter.max_health * 0.3
	for n: NpcFighter in foes:
		n.recover(true)
		n.global_position = _home[n]
		n.velocity = Vector3.ZERO
		n.face(n.global_position + Vector3(0, 0, -1), 0.0)
	foes.clear()
	fight_id = ""
	phase = Phase.IDLE
	fight_started.emit("", [] as Array[Fighter])


func _update_prompt() -> void:
	var id: String = nearest_talker()
	if id.is_empty():
		var extra: String = String(extra_prompt.call()) if extra_prompt.is_valid() and player != null else ""
		_set_prompt(extra)
		return
	_set_prompt("[E] Falar com %s" % talkers[id]["name"])


## Depois de uma conversa o HUD limpou o aviso: manda de novo no próximo quadro.
func invalidate_prompt() -> void:
	_prompt = "<atualizar>"


func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


# ---------------------------------------------------------------- cenário

func _build_props() -> void:
	var g: Node3D = Node3D.new()
	g.name = "Props"
	add_child(g)
	# Mesa do escrivão sob o toldo azul desbotado.
	var awning: Color = Palette.VALDORIA_BLUE.lightened(0.35)
	for c: Vector3 in [Vector3(-1.6, 0, -1.6), Vector3(1.4, 0, -1.6), Vector3(-1.6, 0, 1.6), Vector3(1.4, 0, 1.6)]:
		_cylinder(g, 0.05, 0.06, 2.4, ODO_SPOT + Vector3(0.6, 0, 0) + c + Vector3(0, 1.2, 0), Palette.TIMBER)
	_box(g, Vector3(3.4, 0.06, 3.6), ODO_SPOT + Vector3(0.5, 2.42, 0), awning, Vector3(0, 0, -0.1))
	# Franja na frente do toldo, em listras.
	for i: int in 6:
		_box(g, Vector3(0.05, 0.28, 0.6), ODO_SPOT + Vector3(2.2, 2.12, -1.5 + i * 0.6), awning if i % 2 == 0 else Palette.VALDORIA_SILVER)
	_box(g, Vector3(0.9, 0.08, 2.0), TABLE_SPOT + Vector3(0, 0.78, 0), Palette.WOOD)
	for c: Vector3 in [Vector3(-0.35, 0, -0.85), Vector3(0.35, 0, -0.85), Vector3(-0.35, 0, 0.85), Vector3(0.35, 0, 0.85)]:
		_box(g, Vector3(0.08, 0.76, 0.08), TABLE_SPOT + c + Vector3(0, 0.38, 0), Palette.TIMBER)
	_box(g, Vector3(0.5, 0.06, 0.7), TABLE_SPOT + Vector3(0, 0.85, -0.2), Palette.PLASTER, Vector3(0, 0.15, 0))
	_box(g, Vector3(0.42, 0.04, 0.55), TABLE_SPOT + Vector3(0.02, 0.89, -0.2), Color("#F4E7C9"), Vector3(0, 0.15, 0))
	_cylinder(g, 0.05, 0.06, 0.1, TABLE_SPOT + Vector3(0.1, 0.87, 0.5), Palette.HAIR_BLACK)
	_box(g, Vector3(0.02, 0.3, 0.02), TABLE_SPOT + Vector3(0.1, 1.0, 0.5), Palette.PLASTER, Vector3(0.3, 0, 0.2))
	_box(g, Vector3(0.5, 0.45, 0.5), ODO_SPOT + Vector3(-0.4, 0.22, 0), Palette.WOOD.darkened(0.1))
	_solid_box(g, Vector3(1.0, 0.9, 2.1), TABLE_SPOT + Vector3(0, 0.45, 0))
	# Estandarte da companhia ao lado de Sir Edric.
	var pole: Vector3 = EDRIC_SPOT + Vector3(-0.9, 0, -0.9)
	_cylinder(g, 0.05, 0.06, 4.6, pole + Vector3(0, 2.3, 0), Palette.TIMBER)
	_box(g, Vector3(0.05, 1.3, 0.8), pole + Vector3(0, 3.7, 0.45), Palette.VALDORIA_BLUE)
	_box(g, Vector3(0.06, 0.45, 0.22), pole + Vector3(0, 3.75, 0.45), Palette.VALDORIA_SILVER)
	_box(g, Vector3(0.06, 0.12, 0.4), pole + Vector3(0, 4.0, 0.45), Palette.VALDORIA_SILVER)
	_solid_cylinder(g, 0.1, 4.6, pole + Vector3(0, 2.3, 0))
	# Barracão de madeira com porta virada para o pátio.
	var b: Vector3 = BARRACKS_SPOT
	var w: float = 11.0
	var d: float = 4.6
	_box(g, Vector3(w, 0.2, d), b + Vector3(0, 0.1, 0), Palette.WOOD.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		_box(g, Vector3(w, 2.4, 0.16), b + Vector3(0, 1.3, side * d * 0.5), Palette.WOOD)
	for side: float in [-1.0, 1.0]:
		_box(g, Vector3(0.16, 2.4, d), b + Vector3(side * w * 0.5, 1.3, 0), Palette.WOOD)
	for i: int in 8:
		var x: float = -w * 0.5 + 0.7 + i * (w - 1.4) / 7.0
		_box(g, Vector3(0.18, 2.6, 0.22), b + Vector3(x, 1.3, -d * 0.5 - 0.04), Palette.TIMBER)
	_box(g, Vector3(1.2, 2.0, 0.08), b + Vector3(0, 1.1, -d * 0.5 - 0.1), Palette.TIMBER.darkened(0.25))
	var roof_l: BoxMesh = BoxMesh.new()
	roof_l.size = Vector3(w + 0.8, 0.14, d * 0.62)
	_mesh(g, roof_l, b + Vector3(0, 2.95, -d * 0.24), Palette.TIMBER.lightened(0.1), Vector3(-0.42, 0, 0))
	_mesh(g, roof_l, b + Vector3(0, 2.95, d * 0.24), Palette.TIMBER.lightened(0.1), Vector3(0.42, 0, 0))
	_solid_box(g, Vector3(w + 0.2, 3.2, d + 0.2), b + Vector3(0, 1.6, 0))
	# Banco e barril de cerveja na porta (onde o Tibald cobra).
	_box(g, Vector3(1.8, 0.1, 0.4), b + Vector3(3.2, 0.48, -d * 0.5 - 0.7), Palette.WOOD)
	for x: float in [2.5, 3.9]:
		_box(g, Vector3(0.1, 0.45, 0.35), b + Vector3(x, 0.22, -d * 0.5 - 0.7), Palette.TIMBER)
	_cylinder(g, 0.36, 0.32, 0.9, b + Vector3(-3.6, 0.45, -d * 0.5 - 0.7), Palette.WOOD)
	_solid_cylinder(g, 0.38, 0.9, b + Vector3(-3.6, 0.45, -d * 0.5 - 0.7))
	# Forca na beira da estrada: viga, cordas e corvos.
	var f: Vector3 = GALLOWS_SPOT
	_box(g, Vector3(3.2, 0.5, 2.0), f + Vector3(0, 0.25, 0), Palette.WOOD.darkened(0.15))
	for x: float in [-1.3, 1.3]:
		_box(g, Vector3(0.22, 3.8, 0.22), f + Vector3(x, 2.2, 0), Palette.TIMBER)
		_solid_box(g, Vector3(0.3, 4.0, 0.3), f + Vector3(x, 2.0, 0))
	_box(g, Vector3(3.2, 0.24, 0.24), f + Vector3(0, 4.05, 0), Palette.TIMBER)
	for x: float in [-0.6, 0.6]:
		_box(g, Vector3(0.04, 1.1, 0.04), f + Vector3(x, 3.4, 0), Palette.ROPE.darkened(0.2))
		var noose: TorusMesh = TorusMesh.new()
		noose.inner_radius = 0.09
		noose.outer_radius = 0.13
		_mesh(g, noose, f + Vector3(x, 2.78, 0), Palette.ROPE.darkened(0.2), Vector3(PI * 0.5, 0, 0))
	for x: float in [-1.0, 0.2, 1.1]:
		_crow(g, f + Vector3(x, 4.22, 0))
	_solid_box(g, Vector3(3.2, 0.5, 2.0), f + Vector3(0, 0.25, 0))


func _crow(parent: Node3D, at: Vector3) -> void:
	var black: Color = Color("#1E1A22")
	_sphere(parent, 0.11, at + Vector3(0, 0.1, 0), black)
	_sphere(parent, 0.07, at + Vector3(0.1, 0.2, 0), black)
	_box(parent, Vector3(0.08, 0.03, 0.03), at + Vector3(0.18, 0.2, 0), Color("#3A3236"))
	_box(parent, Vector3(0.16, 0.04, 0.1), at + Vector3(-0.13, 0.1, 0), black, Vector3(0, 0, 0.4))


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
	m.radial_segments = 12
	return _mesh(parent, m, pos, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return _mesh(parent, m, pos, color)


func _solid_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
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
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	parent.add_child(body)


## Quem conversa não é atravessado (camada "npc").
func _solid_capsule(spot: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 4
	body.position = spot + Vector3(0, 0.95, 0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	shape.shape = cap
	body.add_child(shape)
	add_child(body)
