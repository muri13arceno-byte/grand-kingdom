class_name Battle
extends Node3D
## Batalha (M9): 100+ soldados em esquadrões, ordens do jogador, flechas,
## moral, nível de detalhe por distância e o cerco por fases.
## Montada longe de tudo (ORIGIN). Um laço só move todo mundo: cada esquadrão
## (Squad) decide para onde ir, cada soldado (BattleSoldier) só segue o seu
## lugar ou briga com quem está perto. Para achar vizinhos usa uma grade de
## 4 m (ninguém procura os 100 outros um por um).
##
## Ordens (o esquadrão escolhido com F1–F5; F5 = todos):
##   1 Carregar · 2 Segurar aqui (onde você está, olhando para onde você olha)
##   3 Seguir você · 4 Recuar · 5 Avançar 20 m · 6 Trocar formação
##   7 Arqueiros: atirar à vontade / segurar o fogo
##
## Cerco por fases (WarRules.SIEGE_PHASES): 1. levar o aríete até o portão
## debaixo das flechas (a infantaria pode pôr as escadas e subir); 2. bater no
## portão até ceder; 3. corte para dentro: a praça do mercado contra a
## guarnição. Cada fase só tem quem importa nela.

signal started(title: String)
signal changed
signal phase_changed(index: int, title: String, goal: String)
signal line(speaker: String, text: String, seconds: float)
## Fim: relatório (ver _report()).
signal finished(report: Dictionary)

enum State { IDLE, DEPLOY, FIGHT, CUT, OUTRO }

const ORIGIN: Vector3 = Vector3(5000.0, 0.0, 0.0)
const CELL: float = 4.0
const SEPARATION: float = 0.75
const LOD_PERIOD: float = 0.2
const DEPLOY_PER_FRAME: int = 6
const OUTRO_TIME: float = 4.0
const CUT_TIME: float = 1.6
const SWORD: WeaponData = preload("res://data/weapons/espada_curta.tres")
const CLUB: WeaponData = preload("res://data/weapons/porrete.tres")
const LANCE: WeaponData = preload("res://data/weapons/lanca_freixo.tres")

const BATTLES: Dictionary[String, Dictionary] = {
	"campo_sorvale": {"title": "Batalha do Campo de Sorvale", "mode": &"campo",
		"desc": "Uma coluna de Graumark cruzou o rio e acampou no Campo de Sorvale. O Marechal quer o campo limpo antes que cheguem reforços."},
	"cerco_rocabrava": {"title": "Cerco de Rocabrava", "mode": &"cerco",
		"desc": "Rocabrava caiu no verão. A guarnição de Graumark é pequena: aríete no portão, escadas na muralha e a praça do mercado."},
}

var state: State = State.IDLE
var battle_id: String = ""
var mode: StringName = &"campo"
var title: String = ""
var player: Player
var stage: BattleStage
var arrows: ArrowFlight
var squads: Array[Squad] = []
var soldiers: Array[BattleSoldier] = []
## Esquadrões de Valdória na ordem das teclas F1..F4.
var mine: Array[Squad] = []
## Escolhidos para a próxima ordem (vazio = todos).
var selected: Array[Squad] = []
var frame: int = 0
var elapsed: float = 0.0
var player_kills: int = 0
var troop_kills: Dictionary = {}
var fallen_troops: Array[String] = []
var lost: Array[int] = [0, 0]
var player_fell: bool = false
## M10: caiu e não levantou (o destino de mártir). allow_death = false nos testes e prints.
var player_died: bool = false
var allow_death: bool = true
var result: String = ""
## Cerco.
var siege_phase: int = WarRules.SiegePhase.APROXIMACAO
var gate_hp: float = WarRules.GATE_HP
var ram_z: float = 0.0
var capture: float = 0.0
var ladder_set: Array[float] = [0.0, 0.0]
var ladder_up: Array[bool] = [false, false]

var _grid: Dictionary = {}
var _hot: Array = [{}, {}]
const HOT_REACH: int = 4
var _attackers: Dictionary = {}
var _swinging: Dictionary = {}
var _lod_timer: float = 0.0
var _deploy: Array[Dictionary] = []
var _state_timer: float = 0.0
var _ram_swing: float = 0.0
var _climb_timer: Array[float] = [0.0, 0.0]
var _return_pos: Vector3 = Vector3.ZERO
var _outline_saved: Vector2 = Vector2(-1, -1)
var _enemy_plan_timer: float = 0.0
var _marshal_timer: float = 0.0
var _horse: Horse = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wall_guard: Array[Squad] = []


func _ready() -> void:
	name = "Battle"
	position = ORIGIN
	arrows = ArrowFlight.new()
	add_child(arrows)


func is_busy() -> bool:
	return state != State.IDLE


func setup(p: Player) -> void:
	player = p


# ---------------------------------------------------------------- começo

## Por que não dá para lutar agora ("" = dá).
static func start_block(id: String) -> String:
	if not BATTLES.has(id):
		return "Essa batalha não existe."
	if not GameState.has_flag(&"alistado"):
		return "Primeiro se aliste na Companhia, no Pátio das Levas."
	# Batalha só com invasão ou guerra, quando o exército chama (sem hora marcada).
	if not Campaign.is_open(id):
		return Campaign.status(id)
	return ""


## Começa a batalha. instant = monta todo mundo agora (testes); senão aos poucos.
func start(id: String, instant: bool = false) -> bool:
	if state != State.IDLE or player == null or not BATTLES.has(id):
		return false
	battle_id = id
	Campaign.active = id
	mode = BATTLES[id]["mode"]
	title = String(BATTLES[id]["title"])
	_rng.seed = hash([GameState.world_seed, GameState.day, id])
	_reset_counters()
	stage = BattleStage.new()
	stage.mode = mode
	add_child(stage)
	_return_pos = player.global_position
	if player.is_mounted():
		player.dismount(false, true)
	player.global_position = ORIGIN + (Vector3(-14.0, 0.1, 50.0) if mode == &"campo" else Vector3(-12.0, 0.1, 44.0))
	player.velocity = Vector3.ZERO
	player.get_model().rotation.y = PI
	_mount_player()
	player.in_fight = true
	player.fighter.opponents = []
	player.fighter.team = 0
	_set_outline(true)
	_plan_spawns()
	state = State.DEPLOY
	_state_timer = 0.0
	if instant:
		while not _deploy.is_empty():
			_spawn_next()
		_begin_fight()
	started.emit(title)
	return true


func _reset_counters() -> void:
	frame = 0
	elapsed = 0.0
	player_kills = 0
	troop_kills.clear()
	fallen_troops.clear()
	lost = [0, 0]
	player_fell = false
	player_died = false
	result = ""
	siege_phase = WarRules.SiegePhase.APROXIMACAO
	gate_hp = WarRules.GATE_HP
	ram_z = BattleStage.RAM_START.z
	capture = 0.0
	_ram_swing = 0.0
	ladder_set = [0.0, 0.0]
	ladder_up = [false, false]
	_climb_timer = [0.0, 0.0]
	squads.clear()
	soldiers.clear()
	mine.clear()
	selected.clear()
	_wall_guard.clear()
	_enemy_plan_timer = 0.0
	_marshal_timer = 0.0
	arrows.clear()


## Quem entra em campo: esquadrões com tipo, tamanho, lugar e equipamento.
func _plan_spawns() -> void:
	_deploy.clear()
	var band: Array[Dictionary] = _band_roster()
	if mode == &"campo":
		_add_squad(&"inf", "Infantaria", 0, WarRules.Kind.INFANTARIA, 20, Vector3(4, 0, 56), Vector3.FORWARD)
		_add_squad(&"arq", "Arqueiros", 0, WarRules.Kind.ARQUEIROS, 14, Vector3(2, 0, 66), Vector3.FORWARD)
		_add_squad(&"cav", "Cavalaria", 0, WarRules.Kind.CAVALARIA, 8, Vector3(32, 0, 60), Vector3.FORWARD)
		_add_band(band, Vector3(-14, 0, 55))
		_add_squad(&"g_inf", "Infantaria de Graumark", 1, WarRules.Kind.INFANTARIA, 18, Vector3(-10, 0, -55), Vector3.BACK)
		_add_squad(&"g_inf2", "Porreteiros de Graumark", 1, WarRules.Kind.INFANTARIA, 14, Vector3(16, 0, -55), Vector3.BACK)
		_add_squad(&"g_arq", "Arqueiros de Graumark", 1, WarRules.Kind.ARQUEIROS, 14, Vector3(0, 0, -66), Vector3.BACK)
		_add_squad(&"g_cav", "Cavalaria de Graumark", 1, WarRules.Kind.CAVALARIA, 8, Vector3(-36, 0, -60), Vector3.BACK)
	else:
		_add_squad(&"inf", "Infantaria (escadas)", 0, WarRules.Kind.INFANTARIA, 20, Vector3(-14, 0, 52), Vector3.FORWARD)
		_add_squad(&"arq", "Arqueiros", 0, WarRules.Kind.ARQUEIROS, 14, Vector3(6, 0, 66), Vector3.FORWARD)
		_add_squad(&"ram", "Aríete", 0, WarRules.Kind.ARIETE, WarRules.RAM_CREW, BattleStage.RAM_START, Vector3.FORWARD)
		_add_band(band, Vector3(12, 0, 52))
		_add_squad(&"g_muralha", "Arqueiros na muralha", 1, WarRules.Kind.ARQUEIROS, 10, Vector3(0, BattleStage.WALL_H, 0), Vector3.BACK)
		_add_squad(&"g_guarda", "Guarda da muralha", 1, WarRules.Kind.INFANTARIA, 6, Vector3(0, BattleStage.WALL_H, 0), Vector3.BACK)


## A sua lança: os seus homens, completados pela Companhia até LOAN_UP_TO.
func _band_roster() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in GameState.troops:
		out.append(t)
	var k: int = 0
	while out.size() < Troops.LOAN_UP_TO:
		out.append({"name": "", "kind": "infantaria", "xp": 0, "loan": true, "idx": k})
		k += 1
	return out


func _add_band(roster: Array[Dictionary], at: Vector3) -> void:
	var s: Squad = _make_squad(&"lanca", "Sua lança", 0, WarRules.Kind.INFANTARIA, at, Vector3.FORWARD)
	s.is_player_band = true
	s.order = WarRules.Order.SEGUIR
	for i: int in roster.size():
		var t: Dictionary = roster[i]
		_deploy.append({"squad": s, "i": i, "n": roster.size(), "troop": t})


func _add_squad(id: StringName, text: String, side: int, kind: int, n: int, at: Vector3, face: Vector3) -> void:
	var s: Squad = _make_squad(id, text, side, kind, at, face)
	if id == &"g_muralha" or id == &"g_guarda":
		s.on_wall = true
		_wall_guard.append(s)
	for i: int in n:
		_deploy.append({"squad": s, "i": i, "n": n})


func _make_squad(id: StringName, text: String, side: int, kind: int, at: Vector3, face: Vector3) -> Squad:
	var s: Squad = Squad.new(id, text, side, kind)
	s.place(ORIGIN + Vector3(at.x, 0.0, at.z), face)
	if side == 0 and WarRules.OFFICERS.has(id):
		var o: Array = WarRules.OFFICERS[id]
		s.officer = String(o[0])
		s.officer_rank = int(o[1])
		s.officer_merit = int(o[2])
	s.routed.connect(_on_routed)
	squads.append(s)
	if side == 0:
		mine.append(s)
	return s


func _spawn_next() -> void:
	if _deploy.is_empty():
		return
	var spec: Dictionary = _deploy.pop_front()
	var s: Squad = spec["squad"]
	var i: int = spec["i"]
	var n: int = spec["n"]
	var troop: Dictionary = spec.get("troop", {})
	var archer: bool = s.kind == WarRules.Kind.ARQUEIROS or String(troop.get("kind", "")) == "arqueiro"
	var u: BattleSoldier
	if s.kind == WarRules.Kind.CAVALARIA:
		u = BattleRider.new()
	else:
		u = BattleSoldier.new()
	u.battle = self
	u.squad = s
	u.side = s.side
	u.kind = s.kind
	u.archer = archer
	u.on_wall = s.on_wall
	u.lod_frame = soldiers.size() % 8
	if not troop.is_empty() and not bool(troop.get("loan", false)):
		u.troop_name = String(troop.get("name", ""))
	_dress_soldier(u, s, i, troop)
	s.members.append(u)
	s.size_at_start = maxi(s.size_at_start, n)
	add_child(u)
	var at: Vector3 = _start_spot(s, i, n)
	if s.on_wall:
		u.post = at
	u.global_position = at
	u.face(at + s.facing, 0.0)
	if u is BattleRider:
		(u as BattleRider).heading = s.facing
	u.seed_ai(hash([battle_id, s.id, i]) & 0xFFFF)
	u.fighter.team = s.side
	u.fighter.downed.connect(_on_downed.bind(u))
	soldiers.append(u)
	if s.side == 1 and player != null:
		player.fighter.opponents.append(u.fighter)


func _start_spot(s: Squad, i: int, n: int) -> Vector3:
	if s.on_wall:
		var post: Vector3 = _wall_post(s, i, n)
		return post
	if s.kind == WarRules.Kind.ARIETE:
		return _ram_slot(i)
	return s.slot_world(i, n) + Vector3(0, 0.0, 0)


## Lugar fixo de quem defende a muralha (local → mundo).
func _wall_post(s: Squad, i: int, n: int) -> Vector3:
	var span: float = BattleStage.WALL_LEN - 8.0
	var x: float = lerpf(-span, span, (float(i) + 0.5) / float(n))
	if s.id == &"g_guarda":
		# Guarda perto das escadas.
		var ladder: float = BattleStage.LADDER_X[i % 2]
		x = ladder + (float(i / 2) - 1.5) * 1.6
	if absf(x) < 6.0:
		x = signf(x if x != 0.0 else 1.0) * 6.0
	return ORIGIN + Vector3(x, BattleStage.WALL_H, -0.3)


## Molde do soldado: ficha, arma, escudo, armadura e equipamento visível.
## Os corpos se repetem em 6 moldes por esquadrão (cache do corpo pronto).
func _dress_soldier(u: BattleSoldier, s: Squad, i: int, troop: Dictionary) -> void:
	var variant: int = i % 6
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([s.side, s.kind, variant, "molde"])
	var hair: StringName = [&"castanho", &"preto", &"ruivo", &"loiro_claro", &"castanho", &"preto"][variant]
	var skin: StringName = [&"clara", &"rosada", &"trigueira", &"morena", &"parda", &"clara"][variant]
	var styles: Array[StringName] = [&"curto", &"raspado", &"longo", &"curto", &"careca", &"raspado"]
	var builds: Array[StringName] = [&"forte", &"medio", &"atarracado", &"magro", &"forte", &"medio"]
	var faces: Array[StringName] = [&"quadrado", &"redondo", &"oval", &"fino", &"quadrado", &"oval"]
	var eyes: Array[StringName] = [&"castanho", &"azul", &"verde", &"castanho_escuro", &"cinza", &"castanho"]
	var outfit: StringName = &"soldado" if s.side == 0 else &"graumark"
	var name_text: String = String(troop.get("name", "")) if not String(troop.get("name", "")).is_empty() else ("Soldado" if s.side == 0 else "Soldado de Graumark")
	u.sheet = RegionStage.npc(&"masculino", rng.randi_range(19, 44), rng.randf_range(-0.2, 0.7), builds[variant],
		faces[variant], eyes[variant], skin, styles[variant], hair, outfit, name_text)
	u.sheet.beard = [&"cheia", &"por_fazer", &"nenhuma", &"cheia", &"por_fazer", &"nenhuma"][variant]
	u.display_name = name_text
	u.model_key = "%d_%d_%d" % [s.side, s.kind if s.kind != WarRules.Kind.ARIETE else WarRules.Kind.INFANTARIA, variant]
	var vet: bool = Troops.is_veteran(troop)
	u.forca = 5 + (1 if vet else 0)
	u.vigor = 5 + (1 if vet else 0)
	u.esgrima = 18 + (12 if vet else 0)
	u.read_chance = 0.35 + (0.1 if vet else 0.0)
	u.react_min = 0.22
	u.react_max = 0.5
	u.move_speed = 2.4
	u.attack_wait = Vector2(1.4, 3.0)
	u.head_gear = _helmet(s.side)
	u.body_gear = _gambeson(s.side)
	match s.kind:
		WarRules.Kind.CAVALARIA:
			u.weapon = LANCE
			u.shield_item = null
			u.esgrima = 24
		WarRules.Kind.ARQUEIROS:
			u.weapon = SWORD
			u.shield_item = null
			u.body_gear = null
			u.arco = 30 + variant * 4
		_:
			if u.archer:
				u.weapon = SWORD
				u.shield_item = null
			elif s.id == &"g_inf2":
				u.weapon = CLUB
				u.shield_item = null
			else:
				u.weapon = SWORD
				u.shield_item = ItemCatalog.get_item(&"escudo_redondo")
	if u.archer:
		u.model_key += "_arq"
	if u.shield_item == null:
		u.model_key += "_ns"
	if u.body_gear == null:
		u.model_key += "_nb"


static var _gear: Dictionary = {}


## Elmo e gambeson de cada lado (cores da tropa; armadura das peças da M4).
static func _helmet(side: int) -> ItemData:
	var key: String = "elmo_%d" % side
	if not _gear.has(key):
		var it: ItemData = (ItemCatalog.get_item(&"elmo_amassado") as ItemData).duplicate()
		if side == 1:
			it.color = Color("#3A3638")
			it.trim_color = Color("#C9A227")
		else:
			it.color = Color("#8E97A3")
			it.trim_color = Palette.VALDORIA_BLUE
		_gear[key] = it
	return _gear[key]


static func _gambeson(side: int) -> ItemData:
	var key: String = "gamb_%d" % side
	if not _gear.has(key):
		var it: ItemData = (ItemCatalog.get_item(&"gambeson_velho") as ItemData).duplicate()
		if side == 1:
			it.color = Color("#4A4440")
			it.trim_color = Color("#C9A227")
		else:
			it.color = Color("#3A5688")
			it.trim_color = Palette.VALDORIA_SILVER
		_gear[key] = it
	return _gear[key]


func _begin_fight() -> void:
	for u: BattleSoldier in soldiers:
		var armor: Dictionary = u.head_gear.armor() if u.head_gear != null else {}
		var body_armor: Dictionary = u.body_gear.armor() if u.body_gear != null else {}
		u.fighter.armor_by_part = {&"cabeca": armor, &"tronco": body_armor, &"braco": body_armor, &"perna": {}}
	state = State.FIGHT
	_state_timer = 0.0
	if mode == &"cerco":
		var p: Dictionary = WarRules.SIEGE_PHASES[0]
		phase_changed.emit(0, String(p["title"]), String(p["goal"]))
	else:
		phase_changed.emit(0, title, "Quebre a linha de Graumark ou ponha os esquadrões dela em fuga.")
	line.emit("Marechal", "Em formação! Esperem a minha ordem... e a sua.", 4.0)
	# M10: a trompa toca e as duas linhas gritam.
	Sfx.play("trompa")
	for s: Squad in squads:
		_cry(s)
	changed.emit()


## M10: grito de guerra do esquadrão (na carga e no começo).
func _cry(s: Squad) -> void:
	if s != null and not s.is_out():
		Sfx.war_cry(s.center() + Vector3(0, 1.6, 0), 2.0 if s.side == 0 else 0.0)


# ---------------------------------------------------------------- laço

func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			return
		State.DEPLOY:
			for k: int in DEPLOY_PER_FRAME:
				_spawn_next()
			if _deploy.is_empty():
				_begin_fight()
			return
		State.CUT:
			_state_timer += delta
			if _state_timer >= CUT_TIME:
				_enter_plaza()
			return
		State.OUTRO:
			_state_timer += delta
			frame += 1
			_step_units(delta)
			if _state_timer >= OUTRO_TIME:
				_end()
			return
	step(delta)


## Um passo da batalha (separado para os testes).
func step(delta: float) -> void:
	frame += 1
	elapsed += delta
	_build_grid()
	_count_targets()
	var follow: Vector3 = player.global_position if player != null else ORIGIN
	var follow_face: Vector3 = _player_facing()
	var enemies: Array[Array] = [[], []]
	for s: Squad in squads:
		enemies[1 - s.side].append(s)
	_enemy_general(delta)
	_marshal_general(delta)
	for s: Squad in squads:
		if s.kind == WarRules.Kind.ARIETE and mode == &"cerco":
			_tick_ram_squad(s, delta)
			continue
		if mode == &"cerco" and s.side == 0 and siege_phase < WarRules.SiegePhase.PRACA \
				and s.kind == WarRules.Kind.INFANTARIA and s.order == WarRules.Order.CARREGAR:
			_tick_ladder_squad(s, delta)
			continue
		s.tick(delta, enemies[s.side], follow, follow_face)
	_step_units(delta)
	arrows.advance(delta, _arrow_hit, func(_q: Vector3) -> float: return ORIGIN.y)
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = LOD_PERIOD
		_update_lod()
	if mode == &"cerco":
		_tick_siege(delta)
	_check_end()


func _step_units(delta: float) -> void:
	for u: BattleSoldier in soldiers:
		if is_instance_valid(u):
			u.step(delta, frame)


func _player_facing() -> Vector3:
	if player == null:
		return Vector3.FORWARD
	var f: Vector3 = player.get_model().global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


# ---------------------------------------------------------------- vizinhos

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _build_grid() -> void:
	for s: Squad in squads:
		var list: Array = s.alive()
		for i: int in list.size():
			var m: BattleSoldier = list[i]
			m.slot_index = i
			m.slot_count = list.size()
	_grid.clear()
	for u: BattleSoldier in soldiers:
		if u.is_fighting():
			var c: Vector2i = _cell(u.global_position)
			if not _grid.has(c):
				_grid[c] = []
			(_grid[c] as Array).append(u)
	# Você entra antes das células quentes (sozinho também chama inimigo).
	if player != null and not player.fighter.is_down():
		var pc: Vector2i = _cell(player.global_position)
		if not _grid.has(pc):
			_grid[pc] = []
		(_grid[pc] as Array).append(player)
	# Células "quentes": perto de algum inimigo de cada lado (quem está longe
	# de tudo nem procura alvo).
	_hot = [{}, {}]
	for c: Vector2i in _grid:
		var seen: Array[bool] = [false, false]
		for n: Node3D in _grid[c]:
			var side: int = _side_of(n)
			if side < 0 or seen[side]:
				continue
			seen[side] = true
			var hot: Dictionary = _hot[1 - side]
			for dx: int in range(-HOT_REACH, HOT_REACH + 1):
				for dz: int in range(-HOT_REACH, HOT_REACH + 1):
					hot[c + Vector2i(dx, dz)] = true
			if seen[0] and seen[1]:
				break


## Quem está nas células em volta de p (soldados e você).
func _near(p: Vector3, radius: float) -> Array:
	var out: Array = []
	var r: int = ceili(radius / CELL)
	var c: Vector2i = _cell(p)
	for dx: int in range(-r, r + 1):
		for dz: int in range(-r, r + 1):
			var list: Variant = _grid.get(c + Vector2i(dx, dz))
			if list != null:
				out.append_array(list)
	return out


func _side_of(n: Node) -> int:
	if n == player:
		return 0
	var u: BattleSoldier = n as BattleSoldier
	return u.side if u != null else -1


func _fighter_of(n: Node) -> Fighter:
	if n == player:
		return player.fighter
	var u: BattleSoldier = n as BattleSoldier
	return u.fighter if u != null else null


## Quantos estão com esse alvo e quantos golpeiam agora (uma conta por quadro).
func _count_targets() -> void:
	_attackers.clear()
	_swinging.clear()
	for u: BattleSoldier in soldiers:
		if not u.is_fighting() or u.opponent == null:
			continue
		_attackers[u.opponent] = int(_attackers.get(u.opponent, 0)) + 1
		if u.fighter.is_attacking():
			_swinging[u.opponent] = int(_swinging.get(u.opponent, 0)) + 1


## Tem inimigo a até ~HOT_REACH células? (barato: a grade já marcou)
func enemy_close(u: BattleSoldier) -> bool:
	return (_hot[u.side] as Dictionary).has(_cell(u.global_position))


func attacker_count(target: Fighter) -> int:
	return int(_attackers.get(target, 0))


func swinging_count(target: Fighter, me: BattleSoldier) -> int:
	var n: int = int(_swinging.get(target, 0))
	if me != null and me.opponent == target and me.fighter.is_attacking():
		n -= 1
	return maxi(n, 0)


## O inimigo para esse soldado: o mais perto, preferindo quem tem menos gente em cima.
func pick_enemy(u: BattleSoldier, radius: float) -> Fighter:
	var best: Fighter = null
	var best_score: float = INF
	for n: Node3D in _near(u.global_position, radius):
		if _side_of(n) == u.side or _side_of(n) < 0:
			continue
		var f: Fighter = _fighter_of(n)
		if f == null or f.is_down():
			continue
		var other: BattleSoldier = n as BattleSoldier
		if other != null and other.on_wall != u.on_wall:
			continue
		if n == player and u.on_wall:
			if absf(player.global_position.y - u.global_position.y) > 2.0:
				continue
		var d: float = u.global_position.distance_to(n.global_position)
		if d > radius:
			continue
		var crowd: int = attacker_count(f) - (1 if f == u.opponent else 0)
		var score: float = d + crowd * 2.5 - (1.0 if f == u.opponent else 0.0)
		if score < best_score:
			best_score = score
			best = f
	return best


## Inimigos (Fighter) perto de um soldado (cavalaria).
func enemies_near(u: BattleSoldier, radius: float) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for n: Node3D in _near(u.global_position, radius):
		if _side_of(n) == u.side or _side_of(n) < 0:
			continue
		var f: Fighter = _fighter_of(n)
		if f != null and not f.is_down() and u.global_position.distance_to(n.global_position) <= radius:
			out.append(f)
	return out


## Empurrão para não ficar um dentro do outro (só os vizinhos da grade).
func separation(u: BattleSoldier) -> Vector3:
	var push: Vector3 = Vector3.ZERO
	var c: Vector2i = _cell(u.global_position)
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var list: Variant = _grid.get(c + Vector2i(dx, dz))
			if list == null:
				continue
			for n: Node3D in list:
				if n == u:
					continue
				var d: Vector3 = u.global_position - n.global_position
				d.y = 0.0
				var l: float = d.length()
				var r: float = SEPARATION * (2.0 if n is BattleRider or u is BattleRider else 1.0)
				if l < r and l > 0.001:
					push += d / l * (r - l) * 4.0
	return push


func ground_y(on_wall: bool) -> float:
	return ORIGIN.y + (BattleStage.WALL_H if on_wall else 0.0)


## Onde o soldado pode ficar: no chão (ou no caminho de ronda); antes da
## praça, ninguém atravessa a muralha.
func constrain(u: BattleSoldier, p: Vector3) -> Vector3:
	var local: Vector3 = p - ORIGIN
	if mode == &"cerco":
		if u.on_wall:
			local.z = clampf(local.z, -1.0, 0.6)
			var ax: float = clampf(absf(local.x), 5.6, BattleStage.WALL_LEN - 1.0)
			local.x = ax * (1.0 if local.x >= 0.0 else -1.0)
		elif siege_phase < WarRules.SiegePhase.PRACA:
			local.z = maxf(local.z, BattleStage.WALL_HALF + 0.6)
	local.x = clampf(local.x, -BattleStage.FIELD_HALF.x + 1.0, BattleStage.FIELD_HALF.x - 1.0)
	local.z = clampf(local.z, -BattleStage.FIELD_HALF.y + 1.0, BattleStage.FIELD_HALF.y - 1.0)
	local.y = ground_y(u.on_wall) - ORIGIN.y
	return ORIGIN + local


# ---------------------------------------------------------------- lugares

func slot_of(u: BattleSoldier) -> Vector3:
	var s: Squad = u.squad
	if s == null:
		return u.global_position
	if s.on_wall:
		return u.post
	if s.kind == WarRules.Kind.ARIETE and mode == &"cerco" and siege_phase < WarRules.SiegePhase.PRACA:
		return _ram_slot(u.slot_index)
	if u.on_wall and mode == &"cerco":
		var li: int = 0 if u.global_position.x < ORIGIN.x else 1
		var k: int = u.slot_index % 4
		return ORIGIN + BattleStage.ladder_top(li) + Vector3((k - 1.5) * 1.2, 0, -0.3)
	return s.slot_world(u.slot_index, u.slot_count)


## Debaixo do teto do aríete (o teto cobre 1,4 m para cada lado e 2,6 m para frente e trás).
func _under_ram_roof(p: Vector3) -> bool:
	return absf(p.x - ORIGIN.x) <= 1.9 and absf(p.z - (ORIGIN.z + ram_z)) <= 2.6


func _ram_slot(i: int) -> Vector3:
	var row: int = i / 2
	var side: float = -1.0 if i % 2 == 0 else 1.0
	return ORIGIN + Vector3(side * 1.55, 0.0, ram_z - 1.8 + row * 1.8)


## Direção da fuga: para longe do centro dos inimigos, para a própria borda.
func flee_dir(u: BattleSoldier) -> Vector3:
	var home: Vector3 = Vector3.BACK if u.side == 0 else Vector3.FORWARD
	return home


func left_field(u: BattleSoldier) -> bool:
	var local: Vector3 = u.global_position - ORIGIN
	return absf(local.z) > BattleStage.FIELD_HALF.y - 6.0 or absf(local.x) > BattleStage.FIELD_HALF.x - 4.0


# ---------------------------------------------------------------- flechas

## Em quem o arqueiro mira: alguém do esquadrão alvo (o mais perto dele).
func archer_target(u: BattleSoldier) -> Node3D:
	var t: Squad = u.squad.target if u.squad != null else null
	if t == null or t.is_out():
		return null
	var list: Array = t.alive()
	if list.is_empty():
		return null
	var pick: Node3D = list[(u.lod_frame * 7 + frame / 240) % list.size()]
	# Você também é alvo quando está com a sua lança.
	if t.is_player_band and player != null and not player.fighter.is_down() and u.lod_frame % 3 == 0:
		return player
	return pick


func shoot(u: BattleSoldier, at: Node3D) -> void:
	var from: Vector3 = u.global_position + Vector3(0, 1.5, 0) + u.model.global_basis.z * 0.4
	var aim: Vector3 = at.global_position + Vector3(0, 1.1, 0)
	var d: float = from.distance_to(aim)
	# Mira à frente de quem anda (o tempo de voo).
	var v: Vector3 = Vector3.ZERO
	if at is BattleSoldier:
		v = (at as BattleSoldier)._vel
	elif at is CharacterBody3D:
		v = (at as CharacterBody3D).velocity
	aim += Vector3(v.x, 0.0, v.z) * (d / WarRules.ARROW_SPEED)
	var spread: float = WarRules.arrow_spread(d, u.arco)
	if at is BattleSoldier and (at as BattleSoldier).squad != null:
		spread /= WarRules.formation_arrow_mult((at as BattleSoldier).squad.formation)
	var a: float = u._rng.randf() * TAU
	aim += Vector3(cos(a), 0.0, sin(a)) * spread * sqrt(u._rng.randf())
	arrows.launch(from, WarRules.arrow_velocity(from, aim), u.fighter, u.side)
	Sfx.play_at("flecha", from, -2.0)


## A flecha pegou em alguém? (chamado por ArrowFlight)
func _arrow_hit(a: Dictionary) -> bool:
	# Testa o trecho que a flecha andou neste quadro (rápida, ela pularia alguém).
	var p1: Vector3 = a["pos"]
	var p0: Vector3 = a.get("prev", p1)
	var seg: Vector3 = p1 - p0
	var seg2: float = seg.x * seg.x + seg.z * seg.z
	var mid: Vector3 = (p0 + p1) * 0.5
	for n: Node3D in _near(mid, WarRules.ARROW_HIT_RADIUS + 0.5 + seg.length() * 0.5):
		if _side_of(n) == int(a["side"]) or _side_of(n) < 0:
			continue
		var base: Vector3 = n.global_position
		var t: float = 0.0
		if seg2 > 0.0001:
			t = clampf(((base.x - p0.x) * seg.x + (base.z - p0.z) * seg.z) / seg2, 0.0, 1.0)
		var p: Vector3 = p0 + seg * t
		if p.y < base.y + 0.15 or p.y > base.y + 1.95:
			continue
		if Vector2(p.x - base.x, p.z - base.z).length() > WarRules.ARROW_HIT_RADIUS:
			continue
		var f: Fighter = _fighter_of(n)
		if f == null or f.is_down():
			continue
		var wall: bool = false
		var u: BattleSoldier = n as BattleSoldier
		if u != null and mode == &"cerco" and siege_phase < WarRules.SiegePhase.PRACA:
			# Debaixo do teto do aríete ninguém leva flecha; na muralha, as ameias
			# seguram boa parte.
			if u.squad != null and u.squad.kind == WarRules.Kind.ARIETE and _under_ram_roof(u.global_position):
				return true
			if u.on_wall and u.side == 1 and _rng.randf() < WarRules.MERLON_COVER:
				return true
		if u != null and u.squad != null and u.squad.formation == WarRules.Formation.PAREDE:
			wall = true
		var shooter: Fighter = a["shooter"] if is_instance_valid(a["shooter"]) else null
		f.receive_missile(shooter, WarRules.ARROW_DAMAGE, a["from"], wall)
		return true
	return false


# ---------------------------------------------------------------- LOD

func _update_lod() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = cam.global_position if cam != null else (player.global_position if player != null else ORIGIN)
	var near: Array = []
	for u: BattleSoldier in soldiers:
		if not is_instance_valid(u) or u.fled:
			continue
		var d: float = u.global_position.distance_to(eye)
		# A folga da distância usa o nível pela distância, não o nível cortado
		# pelo limite de perto (senão quem foi cortado demora a voltar).
		var t: int = WarRules.lod_tier(d, u.dist_tier)
		u.dist_tier = t
		if t == 0:
			near.append([d, u])
		else:
			u.apply_tier(t)
	# Detalhe cheio (braço por IK) só para os mais perto: no máximo NEAR_CAP.
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i: int in near.size():
		(near[i][1] as BattleSoldier).apply_tier(0 if i < WarRules.NEAR_CAP else 1)


## Quantos soldados em cada nível de detalhe [perto, meio, longe].
func lod_counts() -> Array[int]:
	var out: Array[int] = [0, 0, 0]
	for u: BattleSoldier in soldiers:
		if is_instance_valid(u) and not u.fled:
			out[u.tier] += 1
	return out


## Contorno em tela: na batalha some mais cedo com a distância (LOD).
func _set_outline(battle_on: bool) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null and player != null:
		cam = player.get_camera_rig().find_child("Camera3D", true, false) as Camera3D
	if cam == null:
		return
	for c: Node in cam.get_children():
		if c is ScreenOutline:
			var mat: ShaderMaterial = (c as ScreenOutline).material_override as ShaderMaterial
			if mat == null:
				continue
			if battle_on:
				if _outline_saved.x < 0.0:
					var fs: Variant = mat.get_shader_parameter(&"fade_start")
					var fe: Variant = mat.get_shader_parameter(&"fade_end")
					_outline_saved = Vector2(float(fs) if fs != null else 35.0, float(fe) if fe != null else 150.0)
				mat.set_shader_parameter(&"fade_start", WarRules.OUTLINE_FADE.x)
				mat.set_shader_parameter(&"fade_end", WarRules.OUTLINE_FADE.y)
			elif _outline_saved.x >= 0.0:
				mat.set_shader_parameter(&"fade_start", _outline_saved.x)
				mat.set_shader_parameter(&"fade_end", _outline_saved.y)
				_outline_saved = Vector2(-1, -1)


# ---------------------------------------------------------------- ordens

## F1..F4 escolhem um esquadrão; F5 (índice −1) todos.
func select_squad(index: int) -> String:
	selected.clear()
	if index < 0 or index >= mine.size():
		return "Ordens para todos os seus."
	var s: Squad = mine[index]
	# Mesmo recusado ele fica escolhido: _targets() o filtra e a ordem não vira
	# "para todos" por engano.
	selected.append(s)
	if not player_commands(s):
		return "Quem manda em %s é %s." % [s.label, s.officer]
	return "Ordens para: %s." % s.label


## Você manda no esquadrão? A sua lança sempre; os outros só se você supera
## o oficial deles (patente, e na mesma patente o mérito).
func player_commands(s: Squad) -> bool:
	if s.side != 0:
		return false
	if s.is_player_band or s.officer_rank < 0:
		return true
	return WarRules.outranks(GameState.rank, GameState.merit, s.officer_rank, s.officer_merit)


func _targets() -> Array[Squad]:
	var out: Array[Squad] = []
	for s: Squad in (selected if not selected.is_empty() else mine):
		if not s.is_out() and player_commands(s):
			out.append(s)
	return out


## Dá uma ordem (1 a 7). Retorna o texto para a tela.
func give_order(key: int) -> String:
	if state != State.FIGHT:
		return ""
	var list: Array[Squad] = _targets()
	if list.is_empty():
		return "Ninguém para ouvir a ordem."
	var here: Vector3 = player.global_position if player != null else ORIGIN
	var face: Vector3 = _player_facing()
	var text: String = ""
	match key:
		1:
			for s: Squad in list:
				s.set_order(WarRules.Order.CARREGAR)
				_cry(s)
			text = "Carregar!"
		2:
			var k: int = 0
			for s: Squad in list:
				# Lado a lado, se mais de um.
				var off: float = (k - (list.size() - 1) * 0.5) * 16.0
				s.set_order(WarRules.Order.SEGURAR, here + Vector3(-face.z, 0, face.x) * off + face * 3.0, face)
				k += 1
			text = "Segurar aqui!"
		3:
			for s: Squad in list:
				s.set_order(WarRules.Order.SEGUIR)
			text = "Comigo!"
		4:
			for s: Squad in list:
				s.set_order(WarRules.Order.RECUAR)
			text = "Recuar!"
		5:
			for s: Squad in list:
				s.set_order(WarRules.Order.AVANCAR)
			text = "Avançar!"
		6:
			var names: PackedStringArray = []
			for s: Squad in list:
				names.append(WarRules.FORMATION_LABELS[s.cycle_formation()])
			text = "Formação: %s." % ", ".join(names)
		7:
			var any: bool = false
			for s: Squad in list:
				if s.alive().any(func(m: BattleSoldier) -> bool: return m.archer):
					s.fire_at_will = not s.fire_at_will
					any = true
					text = "Atirar à vontade!" if s.fire_at_will else "Segurar o fogo!"
			if not any:
				text = "Esses não têm arco."
	changed.emit()
	return text


# ---------------------------------------------------------------- Graumark

## O comando de Graumark: segura, avança a infantaria, solta a cavalaria
## quando a briga começa. No cerco, a guarnição sai para a praça.
func _enemy_general(delta: float) -> void:
	_enemy_plan_timer -= delta
	if _enemy_plan_timer > 0.0:
		return
	_enemy_plan_timer = 1.0
	var any_engaged: bool = false
	for s: Squad in squads:
		if s.engaged:
			any_engaged = true
	for s: Squad in squads:
		if s.side != 1 or s.is_out() or s.on_wall:
			continue
		match s.kind:
			WarRules.Kind.INFANTARIA:
				if mode == &"campo" and elapsed > 8.0 and s.order != WarRules.Order.CARREGAR:
					s.set_order(WarRules.Order.CARREGAR)
					_cry(s)
				elif mode == &"cerco" and s.order != WarRules.Order.CARREGAR:
					if s.id == &"g_guarnicao" and elapsed > 6.0:
						s.set_order(WarRules.Order.CARREGAR)
						_cry(s)
					elif _attackers_near_plaza() > 0 and s.id == &"g_capitao":
						s.set_order(WarRules.Order.CARREGAR)
						_cry(s)
			WarRules.Kind.CAVALARIA:
				if (any_engaged or elapsed > 45.0) and s.order != WarRules.Order.CARREGAR:
					s.set_order(WarRules.Order.CARREGAR)
					_cry(s)
					line.emit("", "A cavalaria de Graumark saiu a galope!", 3.0)


## O Marechal manda nos esquadrões de Valdória que não ouvem você: segura,
## manda a infantaria, solta a cavalaria quando a briga começa; no cerco,
## aríete e escadas para a frente e todos para a praça.
func _marshal_general(delta: float) -> void:
	_marshal_timer -= delta
	if _marshal_timer > 0.0:
		return
	_marshal_timer = 1.0
	var any_engaged: bool = false
	for s: Squad in squads:
		if s.engaged:
			any_engaged = true
	for s: Squad in mine:
		if s.is_out() or player_commands(s) or s.order == WarRules.Order.CARREGAR:
			continue
		var go: bool = false
		match s.kind:
			WarRules.Kind.INFANTARIA:
				go = elapsed > (12.0 if mode == &"campo" else 6.0) or siege_phase >= WarRules.SiegePhase.PRACA
			WarRules.Kind.ARIETE:
				go = elapsed > 4.0
			WarRules.Kind.CAVALARIA:
				go = any_engaged or elapsed > 40.0
		if go:
			s.set_order(WarRules.Order.CARREGAR)
			_cry(s)
			line.emit(s.officer, "%s, avante!" % s.label, 2.5)
			changed.emit()


# ---------------------------------------------------------------- cerco

func _tick_ram_squad(s: Squad, delta: float) -> void:
	if siege_phase >= WarRules.SiegePhase.PRACA:
		if s.kind == WarRules.Kind.ARIETE:
			s.kind = WarRules.Kind.INFANTARIA
			s.label = "Equipe do aríete"
			changed.emit()
		return
	s.anchor = ORIGIN + Vector3(0, 0, ram_z)
	s.facing = Vector3.FORWARD
	var crew: int = _ram_crew(s)
	var pushing: bool = s.order in [WarRules.Order.CARREGAR, WarRules.Order.AVANCAR, WarRules.Order.SEGUIR]
	var gate_z: float = BattleStage.WALL_HALF + 3.6
	if siege_phase == WarRules.SiegePhase.APROXIMACAO and pushing and ram_z > gate_z:
		ram_z = maxf(ram_z - WarRules.ram_speed(crew) * delta, gate_z)
		if ram_z <= gate_z:
			_set_phase(WarRules.SiegePhase.PORTAO)
	elif siege_phase == WarRules.SiegePhase.PORTAO and crew >= 2:
		_ram_swing += delta / WarRules.RAM_SWING_TIME
		if _ram_swing >= 1.0:
			_ram_swing = 0.0
			gate_hp = maxf(gate_hp - WarRules.ram_damage(crew), 0.0)
			line.emit("", "BUM! O portão geme (%d%%)." % int(round(gate_hp)), 1.5)
			changed.emit()
			if gate_hp <= 0.0:
				stage.break_gate()
				line.emit("Marechal", "O portão caiu! Para dentro, para a praça!", 4.0)
				state = State.CUT
				_state_timer = 0.0
	stage.set_ram(ram_z, _ram_swing)


func _ram_crew(s: Squad) -> int:
	var n: int = 0
	var i: int = 0
	for m: BattleSoldier in s.alive():
		if m.opponent == null and m.global_position.distance_to(_ram_slot(i)) < 3.5:
			n += 1
		i += 1
	return n


## Infantaria com a ordem de carregar, antes da praça: vai para as escadas.
func _tick_ladder_squad(s: Squad, delta: float) -> void:
	var alive: Array = s.alive()
	var foot: Vector3 = ORIGIN + BattleStage.ladder_foot(0 if s.id == &"inf" else 1)
	var li: int = 0 if s.id == &"inf" else 1
	var to: Vector3 = foot + Vector3(0, 0, 1.2) - s.anchor
	to.y = 0.0
	if to.length() > 0.3:
		s.anchor += to.normalized() * minf(WarRules.march_speed(s.formation, s.kind) * delta, to.length())
	s.facing = Vector3.FORWARD
	if alive.is_empty():
		return
	var near: int = 0
	for m: BattleSoldier in alive:
		if not m.on_wall and m.climb < 0.0 and m.global_position.distance_to(foot) < 6.0:
			near += 1
	if not ladder_up[li]:
		if near >= 2:
			ladder_set[li] += delta
			if ladder_set[li] >= WarRules.LADDER_SET_TIME:
				ladder_up[li] = true
				stage.show_ladder(li)
				line.emit("", "Escada na muralha!", 2.5)
		return
	_climb_timer[li] -= delta
	if _climb_timer[li] > 0.0:
		return
	for m: BattleSoldier in alive:
		if not m.on_wall and m.climb < 0.0 and m.global_position.distance_to(foot) < 4.0:
			_climb_timer[li] = 1.4
			m.start_climb(ORIGIN + BattleStage.climb_foot(li), ORIGIN + BattleStage.ladder_top(li),
				ORIGIN + BattleStage.climb_rail_top(li))
			break


func _set_phase(p: int) -> void:
	siege_phase = p
	if p < WarRules.SIEGE_PHASES.size():
		var info: Dictionary = WarRules.SIEGE_PHASES[p]
		phase_changed.emit(p, String(info["title"]), String(info["goal"]))
	changed.emit()


func _tick_siege(delta: float) -> void:
	if siege_phase != WarRules.SiegePhase.PRACA or capture >= 1.0:
		return  # Praça tomada é tomada: não volta.
	var plaza: Vector3 = ORIGIN + BattleStage.PLAZA
	var att: int = 0
	var def: int = 0
	for u: BattleSoldier in soldiers:
		if u.is_fighting() and u.global_position.distance_to(plaza) <= WarRules.CAPTURE_RADIUS:
			if u.side == 0:
				att += 1
			else:
				def += 1
	if player != null and not player.fighter.is_down() and player.global_position.distance_to(plaza) <= WarRules.CAPTURE_RADIUS:
		att += 1
	var before: float = capture
	capture = WarRules.capture_step(capture, att, def, delta)
	if int(before * 10.0) != int(capture * 10.0):
		changed.emit()


func _attackers_near_plaza() -> int:
	var plaza: Vector3 = ORIGIN + BattleStage.PLAZA
	var n: int = 0
	for u: BattleSoldier in soldiers:
		if u.side == 0 and u.is_fighting() and u.global_position.distance_to(plaza) < 20.0:
			n += 1
	return n


## Corte para dentro do portão: a muralha fica para trás (quem estava nela
## recua para a torre), os de fora entram em coluna e a guarnição espera na praça.
func _enter_plaza() -> void:
	for s: Squad in _wall_guard:
		for m: BattleSoldier in s.members:
			if m.is_fighting():
				m.leave_field()
	var k: int = 0
	var gate_in: Vector3 = ORIGIN + Vector3(0, 0, -5.0)
	for s: Squad in mine:
		s.on_wall = false
		var lane: float = (k - (mine.size() - 1) * 0.5) * 7.0
		s.place(gate_in + Vector3(lane, 0, -2.0), Vector3.FORWARD)
		s.order = WarRules.Order.SEGURAR
		if s.is_player_band:
			s.order = WarRules.Order.SEGUIR
		var i: int = 0
		for m: BattleSoldier in s.alive():
			m.climb = -1.0
			m.on_wall = false
			m.opponent = null
			m.global_position = gate_in + Vector3(lane + (i % 3 - 1) * 1.3, 0, 2.0 + (i / 3) * 1.4)
			m._pos_valid = false
			i += 1
		k += 1
	if player != null:
		if player.mount != null:
			player.mount.global_position = gate_in + Vector3(0, 0.0, 3.5)
			player.mount.rotation.y = PI
		player.global_position = gate_in + Vector3(0, 0.1, 3.5)
		player.velocity = Vector3.ZERO
		player.get_model().rotation.y = PI
	arrows.clear()
	_add_squad(&"g_guarnicao", "Guarnição de Rocabrava", 1, WarRules.Kind.INFANTARIA, 18, BattleStage.PLAZA + Vector3(0, 0, 10.0), Vector3.BACK)
	_add_squad(&"g_capitao", "Guarda do capitão", 1, WarRules.Kind.INFANTARIA, 8, BattleStage.PLAZA + Vector3(0, 0, -2.0), Vector3.BACK)
	while not _deploy.is_empty():
		_spawn_next()
	for u: BattleSoldier in soldiers:
		if u.side == 1 and u.fighter.armor_by_part.is_empty():
			var armor: Dictionary = u.head_gear.armor() if u.head_gear != null else {}
			var body_armor: Dictionary = u.body_gear.armor() if u.body_gear != null else {}
			u.fighter.armor_by_part = {&"cabeca": armor, &"tronco": body_armor, &"braco": body_armor, &"perna": {}}
	_set_phase(WarRules.SiegePhase.PRACA)
	state = State.FIGHT
	_update_lod()


# ---------------------------------------------------------------- baixas e fim

func _on_downed(u: BattleSoldier) -> void:
	# O golpe que derrubou; quem sangrou até cair fica com quem feriu por último.
	var killer: Fighter = u.fighter.downed_by if u.fighter.downed_by != null else u.last_attacker
	if killer != null and player != null and killer == player.fighter:
		player_kills += 1
	elif killer != null and killer.body() is BattleSoldier:
		var k: BattleSoldier = killer.body() as BattleSoldier
		k.kills += 1
		if not k.troop_name.is_empty():
			troop_kills[k.troop_name] = int(troop_kills.get(k.troop_name, 0)) + 1
	if not u.troop_name.is_empty():
		fallen_troops.append(u.troop_name)
	lost[u.side] += 1
	if u.squad != null:
		var pres: float = 0.0
		if u.side == 0 and player != null:
			pres = WarRules.presence(player.global_position.distance_to(u.squad.center()), GameState.skills.get(&"lideranca", 0))
		u.squad.on_losses(1, pres)
	changed.emit()


func _on_routed(s: Squad) -> void:
	line.emit("", "%s em fuga!" % s.label, 3.0)
	for o: Squad in squads:
		if o == s or o.is_out():
			continue
		o.morale = clampf(o.morale + (WarRules.ALLY_ROUT if o.side == s.side else WarRules.ENEMY_ROUT), 0.0, 100.0)
	changed.emit()


func side_out(side: int) -> bool:
	for s: Squad in squads:
		if s.side == side and not s.is_out():
			return false
	return true


func _check_end() -> void:
	if state != State.FIGHT:
		return
	var taken: bool = mode == &"cerco" and siege_phase == WarRules.SiegePhase.PRACA and capture >= 1.0
	if player != null and player.fighter.is_down() and not player_fell:
		player_fell = true
		# M10: às vezes quem cai não levanta mais (mais feridas graves, mais chance).
		player_died = allow_death and Destiny.roll_death(player.fighter.wounds, battle_id, _rng)
		line.emit("", "Você caiu... e o mundo ficou quieto." if player_died else "Você caiu. A batalha segue sem você...", 3.0)
		# Se a praça caiu no mesmo instante, a vitória continua sendo dos seus.
		_finish("venceu" if taken else _auto_result())
		return
	if taken:
		_finish("venceu")
		return
	var you_out: bool = side_out(0)
	var they_out: bool = side_out(1)
	if mode == &"cerco":
		# No cerco só se vence tomando a praça (a muralha não "foge", e quem
		# fugiu da praça ainda deixa a praça para tomar).
		they_out = false
	if they_out:
		_finish("venceu")
	elif you_out:
		_finish("perdeu")


## Conta rápida: quem ficou de pé e com que moral.
func _auto_result() -> String:
	var a: Array[Dictionary] = []
	var b: Array[Dictionary] = []
	for u: BattleSoldier in soldiers:
		if not u.is_fighting() or u.squad == null or u.squad.is_routed:
			continue
		var d: Dictionary = {"kind": u.kind, "health": u.fighter.health, "morale": u.squad.morale}
		(a if u.side == 0 else b).append(d)
	var va: float = WarRules.side_strength(a)
	var vb: float = WarRules.side_strength(b)
	if mode == &"cerco" and siege_phase < WarRules.SiegePhase.PRACA:
		return "perdeu"  # sem portão no chão não há vitória: o assalto recua
	return "venceu" if WarRules.auto_winner(va, vb, _rng.randf()) == 0 else "perdeu"


func finish_now(r: String) -> void:
	_finish(r)


func _finish(r: String) -> void:
	if state == State.OUTRO or state == State.IDLE:
		return
	result = r
	state = State.OUTRO
	_state_timer = 0.0
	if r == "venceu":
		line.emit("Marechal", "Vitória! Por Valdória!" if mode == &"campo" else "Rocabrava é nossa de novo!", 4.0)
		Sfx.play("vitoria")
	else:
		line.emit("Marechal", "Recuar! Todos para o acampamento!", 4.0)
		Sfx.play("trompa", -3.0)
	for u: BattleSoldier in soldiers:
		if u.squad != null and u.side == (1 if r == "venceu" else 0) and u.is_fighting():
			u.squad.is_routed = true
	changed.emit()


func _end() -> void:
	var rep: Dictionary = report()
	cleanup()
	finished.emit(rep)


## O que aconteceu (para a tela do fim e para apply_report).
func report() -> Dictionary:
	return {"id": battle_id, "title": title, "result": result, "kills": player_kills,
		"lost": lost.duplicate(), "fallen": fallen_troops.duplicate(), "troop_kills": troop_kills.duplicate(),
		"player_fell": player_fell, "player_died": player_died, "mode": String(mode), "phase": siege_phase,
		"return": _return_pos}


## A cavalo, se a patente e o mérito deixam e você escolheu (Campaign): o seu
## cavalo, ou o Castanho da Companhia emprestado.
func _mount_player() -> void:
	if not Campaign.rides():
		return
	_horse = Horse.new()
	if not GameState.own_horse.is_empty():
		HorseMarket.dress(_horse, GameState.own_horse)
	_horse.name = "CavaloDaBatalha"
	add_child(_horse)
	_horse.global_position = player.global_position
	_horse.rotation.y = PI
	if not player.mount_horse(_horse):
		_horse.queue_free()
		_horse = null


## Desmonta tudo e devolve o contorno.
func cleanup() -> void:
	Campaign.active = ""  # apply_report vem logo depois, sem o relógio andar
	if player != null:
		player.fighter.team = -1
	if _horse != null:
		if player != null and player.mount == _horse:
			player.dismount(false, true)
		_horse.queue_free()
		_horse = null
	for u: BattleSoldier in soldiers:
		if is_instance_valid(u):
			u.queue_free()
	soldiers.clear()
	for s: Squad in squads:
		s.target = null  # esquadrões que miram um no outro não se seguram na memória
	squads.clear()
	mine.clear()
	selected.clear()
	_wall_guard.clear()
	_deploy.clear()
	arrows.clear()
	if stage != null:
		stage.queue_free()
		stage = null
	if player != null:
		player.in_fight = false
		player.fighter.opponents = []
	_set_outline(false)
	PlayerModel.clear_body_cache()
	state = State.IDLE


## Aplica o resultado no jogo (mérito, saque, reputação, tropas, patente,
## tempo). Retorna os avisos para a tela.
static func apply_report(rep: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var id: String = String(rep.get("id", ""))
	var won: bool = rep.get("result", "") == "venceu"
	var first: bool = GameState.battles.get(id, "") != "venceu"
	var kills: int = int(rep.get("kills", 0))
	# M10: fama e honra para os destinos.
	GameState.add_fame((8 if first else 3) if won else 2)
	GameState.add_fame(mini(kills, 10))
	GameState.add_honor(2 if won else 1)
	if won:
		GameState.add_merit(3 if first else 1)
		var loot: int = (14 if first else 6) + 2 * kills
		GameState.add_coins(loot)
		out.append("Sua parte do saque: %s." % CharacterOptions.money_text(loot))
		Factions.change(&"companhia", 4 if first else 1)
		Factions.change(&"valdoria", 3 if first else 1)
		Factions.change(&"graumark", -3)
		GameState.battles[id] = "venceu"
	else:
		GameState.add_merit(1)
		Factions.change(&"companhia", 1)
		if not GameState.battles.has(id):
			GameState.battles[id] = "perdeu"
	if kills >= 3:
		GameState.add_merit(1)
		out.append("O Marechal viu você derrubar %d." % kills)
	var fallen: Array[String] = []
	for n: Variant in rep.get("fallen", []):
		fallen.append(String(n))
	Troops.after_battle(fallen, rep.get("troop_kills", {}))
	if not fallen.is_empty():
		out.append("Da sua lança caíram: %s." % ", ".join(PackedStringArray(fallen)))
	var could_ride: bool = Campaign.can_ride()
	var new_rank: int = Troops.rank_for_merit(GameState.merit, GameState.rank)
	if new_rank > GameState.rank and GameState.promote(Ranks.MAX_RANK_WAR):
		out.append("O Marechal te chamou na frente de todos: agora você é %s." % Ranks.label(GameState.rank))
	if Campaign.can_ride() and not could_ride:
		out.append("Agora você pode ir à batalha a cavalo (escolha na mesa do Marechal).")
	Campaign.after_battle(id, String(rep.get("result", "")))
	GameState.away_days = 0
	GameState.advance_minutes(180.0)
	return out
