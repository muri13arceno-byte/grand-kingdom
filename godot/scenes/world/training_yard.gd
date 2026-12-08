class_name TrainingYard
extends Node3D
## Pátio das Levas (canto de treino): chão de terra batida, cerca, postes de
## treino, armeiro com espadas de madeira e o Mestre Dagan.
## Também cuida do duelo de treino: E perto do Dagan começa; melhor de 3
## rodadas; perder não acaba o jogo, mas ele lembra (flags no GameState).
## Gerado por código, como o resto do cenário (village_stage.gd).

enum Phase { IDLE, INTRO, FIGHT, ROUND_END, OUTRO }

const HALF: float = 8.0
const TALK_DISTANCE: float = 2.8
## Sair deste raio no meio da luta = fugir (perde o duelo).
const LEAVE_DISTANCE: float = 11.0
const ROUNDS_TO_WIN: int = 2
const INTRO_TIME: float = 3.2
const ROUND_PAUSE: float = 2.6
const OUTRO_TIME: float = 4.5
const START_GAP: float = 2.2

## Legenda (quem fala, texto, segundos).
signal line(speaker: String, text: String, seconds: float)
## Placar mudou (vitórias do jogador e do Dagan).
signal score_changed(player_wins: int, dagan_wins: int)
signal duel_started
## result: "venceu", "perdeu" ou "fugiu".
signal duel_finished(result: String)
## Texto do aviso de interação (vazio = esconder).
signal prompt_changed(text: String)

var player: Player
var dagan: Dagan
var phase: Phase = Phase.IDLE
var player_wins: int = 0
var dagan_wins: int = 0

var _timer: float = 0.0
var _prompt: String = ""
var _round_winner: String = ""


func _ready() -> void:
	_build()
	dagan = Dagan.new()
	dagan.position = Vector3(0.0, 0.1, -2.5)
	add_child(dagan)
	dagan.said.connect(func(t: String) -> void: line.emit("Mestre Dagan", t, 2.6))


## Liga o pátio ao jogador (feito pela cena principal).
func setup(p: Player) -> void:
	player = p
	dagan.opponent = p.fighter
	p.fighter.downed.connect(_on_downed.bind(false))
	dagan.fighter.downed.connect(_on_downed.bind(true))


func is_dueling() -> bool:
	return phase != Phase.IDLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and can_challenge():
		start_duel()
		get_viewport().set_input_as_handled()


## Perto do Dagan, sem duelo e de pé.
func can_challenge() -> bool:
	if player == null or phase != Phase.IDLE or player.fighter.is_down():
		return false
	return player.global_position.distance_to(dagan.global_position) <= TALK_DISTANCE


func start_duel() -> void:
	player_wins = 0
	dagan_wins = 0
	_set_prompt("")
	var count: int = int(_state_flag(&"dagan_duelos", 0))
	var intro: String = "Pega a espada. Madeira não corta, mas quebra dente. Três rodadas: quem cair duas vezes perde."
	if count > 0:
		intro = "De novo? Bom. Quem volta aprende."
	_line("Mestre Dagan", intro, INTRO_TIME)
	_place_fighters()
	player.set_lock_target(dagan)
	_enter(Phase.INTRO)
	duel_started.emit()
	# Depois do duel_started: o HUD limpa o placar ao mostrar o adversário.
	score_changed.emit(0, 0)


func _place_fighters() -> void:
	player.recover()
	dagan.recover()
	player.global_position = global_transform * Vector3(0.0, 0.1, START_GAP)
	dagan.global_position = global_transform * Vector3(0.0, 0.1, -START_GAP)
	player.velocity = Vector3.ZERO
	dagan.velocity = Vector3.ZERO
	dagan.face(player.global_position, 0.0)
	player.frozen = true
	dagan.active = false


func _enter(p: Phase) -> void:
	phase = p
	_timer = 0.0


func _physics_process(delta: float) -> void:
	_timer += delta
	match phase:
		Phase.IDLE:
			_update_prompt()
			if player != null and player.global_position.distance_to(dagan.global_position) < 6.0:
				dagan.face(player.global_position, delta, 3.0)
		Phase.INTRO:
			if _timer >= INTRO_TIME:
				_line("", "Lute!", 1.0)
				player.frozen = false
				dagan.active = true
				_enter(Phase.FIGHT)
		Phase.FIGHT:
			if player.global_position.distance_to(global_position) > LEAVE_DISTANCE:
				_finish("fugiu")
		Phase.ROUND_END:
			if _timer >= ROUND_PAUSE:
				if player_wins >= ROUNDS_TO_WIN or dagan_wins >= ROUNDS_TO_WIN:
					_finish("venceu" if player_wins > dagan_wins else "perdeu")
				else:
					_place_fighters()
					_line("Mestre Dagan", "De pé. Próxima.", 1.6)
					_enter(Phase.INTRO)
					_timer = INTRO_TIME - 1.6
		Phase.OUTRO:
			if _timer >= OUTRO_TIME:
				player.recover()
				dagan.recover()
				_enter(Phase.IDLE)


func _on_downed(dagan_fell: bool) -> void:
	if phase != Phase.FIGHT:
		return
	if dagan_fell:
		player_wins += 1
		_line("", "Você derrubou o Dagan.", 2.0)
	else:
		dagan_wins += 1
		_line("", "Você caiu.", 2.0)
	score_changed.emit(player_wins, dagan_wins)
	player.frozen = true
	dagan.active = false
	_enter(Phase.ROUND_END)


## Fim do duelo: o Dagan comenta e lembra do resultado.
func _finish(result: String) -> void:
	player.frozen = false
	player.set_lock_target(null)
	dagan.active = false
	var count: int = int(_state_flag(&"dagan_duelos", 0)) + 1
	_set_state_flag(&"dagan_duelos", count)
	_set_state_flag(&"dagan_duelo", result)
	if result == "venceu":
		_set_state_flag(&"dagan_vitorias", int(_state_flag(&"dagan_vitorias", 0)) + 1)
	var text: String
	match result:
		"venceu":
			text = "Ganhou de um velho de um olho só, com espada de pau. Na frente ninguém vai te dar três rodadas."
		"perdeu":
			text = "Morreu duas vezes antes do almoço. O herói é o primeiro a morrer. Volta amanhã."
		_:
			text = "Fugiu. Lá no vau, quem foge leva a lança nas costas. Vou lembrar."
	_line("Mestre Dagan", text, OUTRO_TIME)
	_enter(Phase.OUTRO)
	duel_finished.emit(result)


func _update_prompt() -> void:
	_set_prompt("[E] Pedir um duelo de treino ao Mestre Dagan" if can_challenge() else "")


func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _line(speaker: String, text: String, seconds: float) -> void:
	line.emit(speaker, text, seconds)


# Sem referência direta ao autoload (a cena também roda em ferramentas -s).
func _state_flag(flag: StringName, default: Variant) -> Variant:
	var gs: Node = get_node_or_null(^"/root/GameState")
	return gs.call(&"get_flag", flag, default) if gs != null else default


func _set_state_flag(flag: StringName, value: Variant) -> void:
	var gs: Node = get_node_or_null(^"/root/GameState")
	if gs != null:
		gs.call(&"set_flag", flag, value)


# ---------------------------------------------------------------- cenário

func _build() -> void:
	var g: Node3D = Node3D.new()
	g.name = "Props"
	add_child(g)
	# Terra batida (um pouco acima do chão para não piscar).
	_box(g, Vector3(HALF * 2.0, 0.04, HALF * 2.0), Vector3(0, 0.02, 0), Palette.DIRT)
	_box(g, Vector3(HALF * 1.2, 0.045, HALF * 1.2), Vector3(0, 0.025, 0), Palette.DIRT.lerp(Palette.DIRT_DARK, 0.35))
	# Cerca com a entrada virada para a estrada (+X).
	var h: float = HALF
	_fence(g, Vector3(-h, 0, -h), Vector3(h, 0, -h))
	_fence(g, Vector3(-h, 0, h), Vector3(h, 0, h))
	_fence(g, Vector3(-h, 0, -h), Vector3(-h, 0, h))
	_fence(g, Vector3(h, 0, -h), Vector3(h, 0, -2.0))
	_fence(g, Vector3(h, 0, 2.0), Vector3(h, 0, h))
	# Postes de treino (pells) com marcas de golpe.
	for p: Vector3 in [Vector3(-5.5, 0, -5.5), Vector3(-5.5, 0, 5.5), Vector3(5.0, 0, -5.8)]:
		_cylinder(g, 0.16, 0.2, 1.8, p + Vector3(0, 0.9, 0), Palette.WOOD)
		_box(g, Vector3(0.34, 0.06, 0.34), p + Vector3(0, 1.82, 0), Palette.TIMBER)
		for y: float in [0.9, 1.25]:
			_box(g, Vector3(0.36, 0.05, 0.05), p + Vector3(0, y, 0.17), Palette.TIMBER.lightened(0.15), Vector3(0, 0, 0.4))
		_solid_cylinder(g, 0.2, 1.8, p + Vector3(0, 0.9, 0))
	# Boneco de palha.
	var d: Vector3 = Vector3(-5.8, 0, 0.0)
	_cylinder(g, 0.05, 0.05, 1.7, d + Vector3(0, 0.85, 0), Palette.TIMBER)
	_cylinder(g, 0.26, 0.3, 0.7, d + Vector3(0, 1.2, 0), Palette.WHEAT)
	_box(g, Vector3(1.0, 0.1, 0.1), d + Vector3(0, 1.4, 0), Palette.TIMBER)
	_sphere(g, 0.2, d + Vector3(0, 1.75, 0), Palette.WHEAT_DARK)
	_solid_cylinder(g, 0.3, 1.8, d + Vector3(0, 0.9, 0))
	# Armeiro com espadas de madeira e lanças sem ponta.
	var r: Vector3 = Vector3(0.0, 0, -7.2)
	_box(g, Vector3(2.4, 0.1, 0.3), r + Vector3(0, 1.4, 0), Palette.TIMBER)
	_box(g, Vector3(2.4, 0.1, 0.3), r + Vector3(0, 0.3, 0), Palette.TIMBER)
	for x: float in [-1.15, 1.15]:
		_box(g, Vector3(0.12, 1.6, 0.12), r + Vector3(x, 0.8, 0), Palette.TIMBER)
	for i: int in 6:
		var x: float = -0.9 + i * 0.36
		var tall: bool = i % 3 == 2
		_box(g, Vector3(0.06, 2.2 if tall else 1.15, 0.03), r + Vector3(x, 1.1 if tall else 0.85, 0.08),
				Palette.WOOD.lightened(0.12), Vector3(0.08, 0, 0))
	_solid_box(g, Vector3(2.5, 1.6, 0.4), r + Vector3(0, 0.8, 0))
	# Banco e barril de água.
	_box(g, Vector3(2.0, 0.1, 0.4), Vector3(5.2, 0.48, 5.8), Palette.WOOD)
	for x: float in [4.4, 6.0]:
		_box(g, Vector3(0.1, 0.45, 0.35), Vector3(x, 0.22, 5.8), Palette.TIMBER)
	_cylinder(g, 0.34, 0.3, 0.9, Vector3(6.6, 0.45, 4.6), Palette.WOOD)
	_cylinder(g, 0.3, 0.3, 0.02, Vector3(6.6, 0.89, 4.6), Palette.VALDORIA_BLUE.lightened(0.3))
	_solid_cylinder(g, 0.36, 0.9, Vector3(6.6, 0.45, 4.6))
	# Bandeira de Valdória num mastro.
	_cylinder(g, 0.05, 0.06, 4.2, Vector3(-7.2, 2.1, -7.2), Palette.TIMBER)
	_box(g, Vector3(0.9, 0.6, 0.03), Vector3(-6.7, 3.75, -7.2), Palette.VALDORIA_BLUE)
	_box(g, Vector3(0.3, 0.3, 0.035), Vector3(-6.7, 3.75, -7.2), Palette.VALDORIA_SILVER)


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


func _solid_box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.position = pos
	body.rotation = rot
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


func _fence(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var posts: int = maxi(int(length / 2.0), 1)
	for i: int in posts + 1:
		var at: Vector3 = a.lerp(b, float(i) / posts)
		_box(parent, Vector3(0.18, 1.1, 0.18), at + Vector3(0, 0.55, 0), Palette.WOOD)
	var mid: Vector3 = (a + b) * 0.5
	var yaw: float = atan2(b.x - a.x, b.z - a.z)
	for y: float in [0.45, 0.85]:
		_box(parent, Vector3(0.07, 0.11, length), mid + Vector3(0, y, 0), Palette.WOOD, Vector3(0, yaw, 0))
	_solid_box(parent, Vector3(0.3, 1.1, length), mid + Vector3(0, 0.55, 0), Vector3(0, yaw, 0))
