class_name TrainingYard
extends Node3D
## Pátio das Levas (canto de treino): chão de terra batida, cerca, postes de
## treino, armeiro com espadas de madeira, a curandeira, os recrutas e o Mestre Dagan.
## Cuida de:
## - duelo de treino (E perto do Dagan): melhor de 3; perder não acaba o jogo,
##   mas ele lembra (flags no GameState);
## - briga das levas (R perto do Dagan, M4): dois grupos de até 10, você no grupo
##   azul; o último grupo de pé ganha uns cobres;
## - bancada do armeiro (E): a primeira vez dá o equipamento das levas, depois conserta;
## - curandeira (E): trata osso quebrado, ferida grave e infecção por cobres.
## Gerado por código, como o resto do cenário (village_stage.gd).

enum Phase { IDLE, INTRO, FIGHT, ROUND_END, OUTRO }
enum Mode { DUEL, BRAWL }

const HALF: float = 8.0
const TRAINING_SWORD: WeaponData = preload("res://data/weapons/espada_treino.tres")
const TALK_DISTANCE: float = 2.8
## Sair deste raio no meio da luta = fugir (perde).
const LEAVE_DISTANCE: float = 11.0
const ROUNDS_TO_WIN: int = 2
const INTRO_TIME: float = 3.2
const ROUND_PAUSE: float = 2.6
const OUTRO_TIME: float = 4.5
const START_GAP: float = 2.2
## Briga: tamanho de cada grupo (você conta no seu), tempo máximo e prêmio.
const TEAM_SIZE: int = 10
const BRAWL_TIME: float = 150.0
const BRAWL_PRIZE: int = 3
const BLUE: Color = Color("#3B6FB6")
const RED: Color = Color("#B8443A")
## Onde ficam a bancada do armeiro e a curandeira (local do pátio).
const RACK_SPOT: Vector3 = Vector3(0.0, 0.0, -6.4)
const HEALER_SPOT: Vector3 = Vector3(6.2, 0.0, -5.4)
const DAGAN_SPOT: Vector3 = Vector3(0.0, 0.1, -2.5)
## Na briga o Dagan assiste perto da entrada.
const DAGAN_JUDGE_SPOT: Vector3 = Vector3(6.6, 0.1, -1.0)
const KIT: Array[StringName] = [&"gambeson_velho", &"elmo_amassado", &"escudo_treino"]

## Legenda (quem fala, texto, segundos).
signal line(speaker: String, text: String, seconds: float)
## Placar mudou (vitórias do jogador e do Dagan).
signal score_changed(player_wins: int, dagan_wins: int)
## Briga: quantos de pé em cada grupo.
signal brawl_count(mine: int, theirs: int)
signal duel_started
## result: "venceu", "perdeu" ou "fugiu".
signal duel_finished(result: String)
signal brawl_started(foes: Array[Fighter])
signal brawl_finished(result: String)
## Texto do aviso de interação (vazio = esconder).
signal prompt_changed(text: String)

var player: Player
var dagan: Dagan
var healer: PlayerModel
var phase: Phase = Phase.IDLE
var mode: Mode = Mode.DUEL
var player_wins: int = 0
var dagan_wins: int = 0
## Recrutas do pátio (assistem ao duelo, lutam na briga).
var recruits: Array[NpcFighter] = []
var team_blue: Array[NpcFighter] = []
var team_red: Array[NpcFighter] = []
## Quantos recrutas o pátio tem (briga de 20 = você + 19). Os testes podem diminuir antes do _ready.
var recruit_count: int = TEAM_SIZE * 2 - 1
## Outra luta acontecendo no acampamento: o pátio não aceita desafio nem briga.
var blocked: bool = false

var _timer: float = 0.0
var _prompt: String = ""
var _to_spawn: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_build()
	dagan = Dagan.new()
	dagan.position = DAGAN_SPOT
	add_child(dagan)
	dagan.said.connect(func(t: String) -> void: line.emit("Mestre Dagan", t, 2.6))
	healer = PlayerModel.new()
	healer.name = "Healer"
	healer.sheet = healer_sheet()
	healer.position = HEALER_SPOT + Vector3(0.0, 0.05, 0.0)
	healer.rotation.y = atan2(-HEALER_SPOT.x, -HEALER_SPOT.z)
	add_child(healer)
	_rng.seed = 1187
	# Os recrutas entram um por quadro para não travar o jogo de uma vez.
	_to_spawn = recruit_count


## Curandeira das levas: mulher mais velha, magra, de avental.
static func healer_sheet() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"feminino"
	s.height = 0.35
	s.build = &"magro"
	s.age = 52
	s.face_shape = &"fino"
	s.eye_color = &"castanho"
	s.skin = &"clara"
	s.hair_style = &"coque"
	s.hair_color = &"grisalho"
	s.social_class = &"campones"
	s.first_name = "Curandeira"
	CharacterOptions.fix(s)
	return s


## Liga o pátio ao jogador (feito pela cena principal).
func setup(p: Player) -> void:
	player = p
	dagan.opponent = p.fighter
	p.fighter.downed.connect(_on_downed.bind(null))
	dagan.fighter.downed.connect(_on_downed.bind(dagan.fighter))


func is_dueling() -> bool:
	return phase != Phase.IDLE


## Todos os recrutas já estão no pátio.
func recruits_ready() -> bool:
	return _to_spawn <= 0


func _spawn_recruit() -> void:
	var i: int = recruits.size()
	var npc: NpcFighter = NpcFighter.new()
	npc.name = "Recruta%d" % i
	var sh: CharacterSheet = CharacterSheet.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5000 + i
	CharacterOptions.randomize_all(sh, rng)
	sh.age = clampi(sh.age, 15, 34)
	npc.sheet = sh
	npc.display_name = sh.first_name
	npc.forca = rng.randi_range(4, 7)
	npc.vigor = rng.randi_range(4, 7)
	npc.esgrima = rng.randi_range(0, 20)
	npc.read_chance = rng.randf_range(0.25, 0.45)
	npc.react_min = rng.randf_range(0.22, 0.3)
	npc.react_max = npc.react_min + rng.randf_range(0.15, 0.3)
	npc.move_speed = rng.randf_range(1.8, 2.3)
	if i % 3 == 1:
		npc.shield_item = ItemCatalog.get_item(&"escudo_treino")
	npc.position = _watch_spot(i)
	add_child(npc)
	npc.seed_ai(77 + i)
	npc.face(global_transform * Vector3.ZERO, 0.0)
	recruits.append(npc)


## Onde cada recruta assiste: ao longo das cercas de trás e dos lados.
func _watch_spot(i: int) -> Vector3:
	var side: int = i % 3
	var k: float = float(i / 3)
	match side:
		0: return Vector3(-6.6, 0.1, -5.0 + k * 1.6)
		1: return Vector3(-4.5 + k * 1.5, 0.1, 6.7)
	return Vector3(6.6, 0.1, 6.0 - k * 1.6)


func _unhandled_input(event: InputEvent) -> void:
	if blocked or phase != Phase.IDLE or player == null or player.fighter.is_down() or player.is_mounted():
		return
	if event.is_action_pressed(&"interact"):
		if can_challenge():
			start_duel()
		elif near_rack():
			use_rack()
		elif near_healer():
			use_healer()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact_alt") and can_brawl():
		start_brawl()
		get_viewport().set_input_as_handled()


## Perto do Dagan, sem luta e de pé.
func can_challenge() -> bool:
	if blocked or player == null or phase != Phase.IDLE or player.fighter.is_down() or player.is_mounted():
		return false
	return player.global_position.distance_to(dagan.global_position) <= TALK_DISTANCE


func can_brawl() -> bool:
	return can_challenge() and recruits_ready() and recruits.size() >= 1


func near_rack() -> bool:
	return player != null and player.global_position.distance_to(global_transform * RACK_SPOT) <= TALK_DISTANCE


func near_healer() -> bool:
	return player != null and player.global_position.distance_to(global_transform * HEALER_SPOT) <= TALK_DISTANCE


# ---------------------------------------------------------------- armeiro e curandeira

## Primeira vez: o equipamento das levas (gambeson, elmo e escudo de treino),
## já vestido. Depois: conserta tudo por cobres.
func use_rack() -> void:
	var inv: Inventory = player.inventory
	if not _state_flag(&"kit_levas", false):
		var weight: float = 0.0
		for id: StringName in KIT:
			weight += ItemCatalog.get_item(id).weight
		if inv.total_weight() + weight > inv.capacity_kg:
			_line("Mestre Dagan", "Carregando tralha demais. Larga alguma coisa e volta.", 3.0)
			return
		for id: StringName in KIT:
			inv.equip(inv.add(id, 1, 0.8))
		_set_state_flag(&"kit_levas", true)
		_line("Mestre Dagan", "Gambeson, elmo e escudo das levas. Usados. Quem usou antes não precisa mais.", 4.0)
		return
	var cost: int = inv.repair_all_cost()
	if cost <= 0:
		_line("", "Nada para consertar.", 2.0)
		return
	if not _pay(cost):
		_line("", "O conserto custa %s. Você não tem." % CharacterOptions.money_text(cost), 3.0)
		return
	inv.repair_all()
	_line("", "Consertado por %s." % CharacterOptions.money_text(cost), 2.5)


func use_healer() -> void:
	var wounds: Wounds = player.fighter.wounds
	var cost: int = wounds.treat_cost()
	if cost <= 0:
		if wounds.bandage():
			_line("Curandeira", "Isso é arranhão. Enfaixo de graça. Some.", 3.0)
		else:
			_line("Curandeira", "Inteiro. Por enquanto. Volta quando o Dagan te quebrar.", 3.0)
		return
	if not _pay(cost):
		_line("Curandeira", "%s. Sem cobre, sem tala. Aperta os dentes e reza." % CharacterOptions.money_text(cost), 3.5)
		return
	wounds.treat_all()
	_line("Curandeira", "Morde isso. ... Pronto. %s. Não molha por três dias." % CharacterOptions.money_text(cost), 4.0)


func _pay(cost: int) -> bool:
	var gs: Node = get_node_or_null(^"/root/GameState")
	return gs != null and bool(gs.call(&"add_coins", -cost))


# ---------------------------------------------------------------- duelo

func start_duel() -> void:
	mode = Mode.DUEL
	player_wins = 0
	dagan_wins = 0
	_set_prompt("")
	var count: int = int(_state_flag(&"dagan_duelos", 0))
	var intro: String = "Pega a espada. Madeira não corta, mas quebra dente. Três rodadas: quem cair duas vezes perde."
	if count > 0:
		intro = "De novo? Bom. Quem volta aprende."
	_line("Mestre Dagan", intro, INTRO_TIME)
	_place_fighters()
	# Só um contra o outro: os recrutas olhando não são alvo.
	player.fighter.opponents = [dagan.fighter]
	dagan.fighter.opponents = [player.fighter]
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


# ---------------------------------------------------------------- briga

## Dois grupos: você e 9 recrutas (azul) contra 10 (vermelho). Madeira só.
func start_brawl() -> void:
	mode = Mode.BRAWL
	_set_prompt("")
	team_blue.clear()
	team_red.clear()
	var red_size: int = mini(TEAM_SIZE, int(ceil(recruits.size() / 2.0)))
	for i: int in recruits.size():
		(team_red if i < red_size else team_blue).append(recruits[i])
	var blue_f: Array[Fighter] = [player.fighter]
	var red_f: Array[Fighter] = []
	for n: NpcFighter in team_blue:
		blue_f.append(n.fighter)
	for n: NpcFighter in team_red:
		red_f.append(n.fighter)
	player.recover()
	# Madeira só: a arma de ferro fica guardada até a briga acabar.
	player.forced_weapon = TRAINING_SWORD
	player.apply_gear()
	_place_line([player] + _as_nodes(team_blue), 3.2)
	_place_line(_as_nodes(team_red), -3.2)
	for n: NpcFighter in team_blue:
		_join(n, BLUE, red_f)
	for n: NpcFighter in team_red:
		_join(n, RED, blue_f)
	player.fighter.opponents = red_f
	player.in_fight = true
	var model: PlayerModel = player.get_model()
	model.set_gear(model.head_gear, model.body_gear, BLUE)
	player.frozen = true
	dagan.active = false
	dagan.global_position = global_transform * DAGAN_JUDGE_SPOT
	dagan.face(global_position, 0.0)
	_line("Mestre Dagan", "Dez contra dez. Madeira, sem pedra, sem dente. Quem cai fica no chão. O último grupo de pé ganha a cerveja.", INTRO_TIME)
	_enter(Phase.INTRO)
	brawl_started.emit(red_f)
	_emit_count()


func _as_nodes(list: Array[NpcFighter]) -> Array[Node3D]:
	var out: Array[Node3D] = []
	out.assign(list)
	return out


## Põe um grupo numa fileira (z local), olhando para o centro.
func _place_line(nodes: Array, z: float) -> void:
	var n: int = nodes.size()
	for i: int in n:
		var body: CharacterBody3D = nodes[i]
		var x: float = (i - (n - 1) * 0.5) * 1.3
		body.global_position = global_transform * Vector3(x, 0.1, z)
		body.velocity = Vector3.ZERO
		if body is NpcFighter:
			(body as NpcFighter).face(global_transform * Vector3(x, 0.1, 0.0), 0.0)


func _join(n: NpcFighter, color: Color, foes: Array[Fighter]) -> void:
	n.recover(true)
	n.model.set_gear(null, null, color)
	n.set_enemies(foes)
	n.active = false
	if not n.fighter.downed.is_connected(_on_brawler_down):
		n.fighter.downed.connect(_on_brawler_down)


func _standing(team: Array[NpcFighter]) -> int:
	var c: int = 0
	for n: NpcFighter in team:
		if not n.fighter.is_down():
			c += 1
	return c


func blue_standing() -> int:
	return _standing(team_blue) + (0 if player.fighter.is_down() else 1)


func red_standing() -> int:
	return _standing(team_red)


func _emit_count() -> void:
	brawl_count.emit(blue_standing(), red_standing())


func _on_brawler_down() -> void:
	if mode == Mode.BRAWL and phase == Phase.FIGHT:
		_emit_count()


func _finish_brawl(result: String) -> void:
	# Primeiro desiste dos golpes no ar: sem inimigos, eles achariam um aliado.
	player.fighter.cancel_attack()
	for n: NpcFighter in recruits:
		n.fighter.cancel_attack()
		n.active = false
		n.set_enemies([])
	player.frozen = false
	player.in_fight = false
	player.fighter.opponents = []
	player.forced_weapon = null
	player.apply_gear()
	var count: int = int(_state_flag(&"brigas_levas", 0)) + 1
	_set_state_flag(&"brigas_levas", count)
	_set_state_flag(&"briga_levas", result)
	var text: String
	match result:
		"venceu":
			var gs: Node = get_node_or_null(^"/root/GameState")
			if gs != null:
				gs.call(&"add_coins", BRAWL_PRIZE)
			text = "O azul ficou de pé. %s para cada um. Bebam, amanhã dói." % CharacterOptions.money_text(BRAWL_PRIZE)
		"perdeu":
			text = "Vermelho. Quem caiu, levanta e limpa o sangue do chão."
		"empate":
			text = "Chega. Ninguém ganha uma briga que não acaba."
		_:
			text = "Fugiu da briga. Os seus vão lembrar disso mais do que eu."
	_line("Mestre Dagan", text, OUTRO_TIME)
	_enter(Phase.OUTRO)
	brawl_finished.emit(result)


# ---------------------------------------------------------------- tempo

func _enter(p: Phase) -> void:
	phase = p
	_timer = 0.0


func _physics_process(delta: float) -> void:
	if _to_spawn > 0:
		_to_spawn -= 1
		_spawn_recruit()
	_timer += delta
	if healer != null:
		healer.animate(delta, 0.0, true)
	match phase:
		Phase.IDLE:
			_update_prompt()
			if player != null and player.global_position.distance_to(dagan.global_position) < 6.0:
				dagan.face(player.global_position, delta, 3.0)
		Phase.INTRO:
			if _timer >= INTRO_TIME:
				_line("", "Lute!", 1.0)
				player.frozen = false
				if mode == Mode.DUEL:
					dagan.active = true
				else:
					for n: NpcFighter in team_blue + team_red:
						n.active = true
				_enter(Phase.FIGHT)
		Phase.FIGHT:
			if player.global_position.distance_to(global_position) > LEAVE_DISTANCE:
				if mode == Mode.DUEL:
					_finish("fugiu")
				else:
					_finish_brawl("fugiu")
			elif mode == Mode.BRAWL:
				if red_standing() == 0:
					_finish_brawl("venceu")
				elif blue_standing() == 0:
					_finish_brawl("perdeu")
				elif _timer >= BRAWL_TIME:
					_finish_brawl("empate")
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
				if mode == Mode.BRAWL:
					_end_brawl_cleanup()
				_enter(Phase.IDLE)


## Depois da briga: todos de pé, sem braçadeira, de volta aos lugares.
func _end_brawl_cleanup() -> void:
	var model: PlayerModel = player.get_model()
	model.set_gear(model.head_gear, model.body_gear, Color(0, 0, 0, 0))
	for i: int in recruits.size():
		var n: NpcFighter = recruits[i]
		n.recover(true)
		n.model.set_gear(null, null, Color(0, 0, 0, 0))
		n.global_position = global_transform * _watch_spot(i)
		n.face(global_position, 0.0)
	team_blue.clear()
	team_red.clear()
	dagan.global_position = global_transform * DAGAN_SPOT


## downed: quem caiu (null = o jogador).
func _on_downed(who: Fighter) -> void:
	if phase != Phase.FIGHT:
		return
	if mode == Mode.BRAWL:
		if who == null:
			_line("", "Você caiu. A briga continua sem você.", 2.5)
		_emit_count()
		return
	if who == dagan.fighter:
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
	player.fighter.cancel_attack()
	dagan.fighter.cancel_attack()
	player.fighter.opponents = []
	dagan.fighter.opponents = []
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
	var text: String = ""
	if blocked or (player != null and player.is_mounted()):
		pass
	elif can_challenge():
		text = "[E] Duelo de treino com o Mestre Dagan"
		if can_brawl():
			text += "    [R] Briga das levas (10 contra 10)"
	elif near_rack():
		if not _state_flag(&"kit_levas", false):
			text = "[E] Pegar o equipamento das levas"
		else:
			var cost: int = player.inventory.repair_all_cost()
			text = "[E] Consertar o equipamento (%s)" % CharacterOptions.money_text(cost) if cost > 0 else "Bancada do armeiro: nada para consertar"
	elif near_healer():
		var cost: int = player.fighter.wounds.treat_cost()
		text = "[E] Pedir tratamento à curandeira (%s)" % CharacterOptions.money_text(cost) if cost > 0 else "[E] Falar com a curandeira"
	_set_prompt(text)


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
	# Canto da curandeira: toldo de lona, catre e um balde.
	var hs: Vector3 = HEALER_SPOT
	for c: Vector3 in [Vector3(-1.1, 0, -0.9), Vector3(1.1, 0, -0.9), Vector3(-1.1, 0, 0.7), Vector3(1.1, 0, 0.7)]:
		_cylinder(g, 0.04, 0.05, 2.1, hs + c + Vector3(0, 1.05, 0), Palette.TIMBER)
	_box(g, Vector3(2.5, 0.05, 1.9), hs + Vector3(0, 2.12, -0.1), Palette.WHEAT.lightened(0.25), Vector3(0.12, 0, 0))
	_box(g, Vector3(1.9, 0.12, 0.7), hs + Vector3(0.1, 0.42, -0.45), Palette.WOOD)
	_box(g, Vector3(1.8, 0.06, 0.62), hs + Vector3(0.1, 0.51, -0.45), Palette.WHEAT.lightened(0.35))
	_cylinder(g, 0.2, 0.16, 0.32, hs + Vector3(-0.8, 0.16, 0.4), Palette.WOOD.darkened(0.1))
	_solid_box(g, Vector3(1.9, 0.5, 0.7), hs + Vector3(0.1, 0.25, -0.45))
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
