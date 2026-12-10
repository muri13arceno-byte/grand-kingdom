class_name RoadFight
extends Node3D
## Luta de um encontro na estrada (M8): bandidos, desertores ou batedores de
## Graumark contra você, com armas de verdade. Acaba quando todos caem
## ("venceu"), quando você cai ("perdeu") ou quando você se afasta demais
## ("fugiu"). Quem cai na estrada fica lá.

enum Phase { IDLE, FIGHT, OUTRO }

signal fight_started(title: String, foes: Array[Fighter])
signal fight_count(standing: int, total: int)
## result: "venceu", "perdeu" ou "fugiu".
signal fight_finished(result: String)

const LEAVE_DISTANCE: float = 30.0
const OUTRO_TIME: float = 3.0
const CLUB: WeaponData = preload("res://data/weapons/porrete.tres")
const SWORD: WeaponData = preload("res://data/weapons/espada_curta.tres")
const FISTS: WeaponData = preload("res://data/weapons/punhos.tres")

var player: Player
var phase: Phase = Phase.IDLE
var foes: Array[NpcFighter] = []
var kind: String = ""
var result: String = ""
var _center: Vector3 = Vector3.ZERO
var _timer: float = 0.0


func is_busy() -> bool:
	return phase != Phase.IDLE


## Começa a luta: os inimigos aparecem à frente de quem está na estrada.
func start(p: Player, enc: Dictionary) -> bool:
	if phase != Phase.IDLE or p == null:
		return false
	player = p
	kind = String(enc["kind"])
	result = ""
	clear()
	var n: int = maxi(int(enc.get("foes", 2)), 1)
	var ahead: Vector3 = p.global_position + Vector3(0, 0, -7.0)
	for i: int in n:
		var spot: Vector3 = ahead + Vector3((i - (n - 1) * 0.5) * 2.2, 0.1, -absf(i - (n - 1) * 0.5) * 0.8)
		foes.append(_spawn(i, spot))
	var fs: Array[Fighter] = []
	_center = Vector3.ZERO
	for f: NpcFighter in foes:
		f.set_enemies([p.fighter])
		f.active = true
		fs.append(f.fighter)
		_center += f.global_position
	_center /= float(foes.size())
	p.fighter.opponents = fs
	p.in_fight = true
	phase = Phase.FIGHT
	_timer = 0.0
	fight_started.emit(Encounters.title(enc), fs)
	fight_count.emit(foes.size(), foes.size())
	return true


func _spawn(i: int, spot: Vector3) -> NpcFighter:
	var f: NpcFighter = NpcFighter.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, GameState.day, kind, i])
	match kind:
		"batedores":
			f.sheet = RegionStage.npc(&"masculino", rng.randi_range(22, 40), rng.randf_range(0.2, 0.8), &"forte",
				&"quadrado", &"cinza", &"clara", &"raspado", [&"loiro_claro", &"castanho", &"preto"][i % 3], &"graumark", "Batedor")
			f.sheet.beard = &"cheia" if i % 2 == 0 else &"por_fazer"
			f.weapon = SWORD
			f.shield_item = ItemCatalog.get_item(&"escudo_redondo")
			f.forca = 6
			f.vigor = 6
			f.esgrima = 28
			f.read_chance = 0.45
			f.display_name = "Batedor"
		"desertores":
			f.sheet = RegionStage.npc(&"masculino", rng.randi_range(18, 45), rng.randf_range(-0.3, 0.4), &"magro",
				&"fino", &"castanho", &"trigueira", &"curto", &"castanho", &"soldado", "Desertor")
			f.sheet.beard = &"por_fazer"
			f.weapon = CLUB if i == 0 else FISTS
			f.forca = 4
			f.vigor = 4
			f.esgrima = 12
			f.read_chance = 0.25
			f.display_name = "Desertor"
		_:
			f.sheet = RegionStage.npc(&"masculino", rng.randi_range(20, 50), rng.randf_range(-0.2, 0.9),
				[&"forte", &"atarracado", &"medio"][i % 3], &"redondo", &"castanho", [&"rosada", &"trigueira", &"morena"][i % 3],
				[&"curto", &"raspado", &"longo"][i % 3], [&"castanho", &"preto", &"ruivo"][i % 3], &"bandido", "Bandido")
			f.sheet.beard = [&"cheia", &"por_fazer", &"cheia"][i % 3]
			if i == 0:
				f.sheet.marks.append(&"cicatriz_bochecha")
			f.weapon = SWORD if i == 0 else CLUB
			f.forca = 6
			f.vigor = 5
			f.esgrima = 16
			f.read_chance = 0.3
			f.display_name = "Bandido"
	f.name = "%s%d" % [f.display_name, i]
	f.react_min = 0.24
	f.react_max = 0.5
	f.move_speed = 2.4
	add_child(f)
	f.global_position = spot
	f.seed_ai(hash([kind, i, GameState.day]) & 0xFFFF)
	f.face(player.global_position, 0.0)
	return f


func _standing() -> int:
	var c: int = 0
	for f: NpcFighter in foes:
		if not f.fighter.is_down():
			c += 1
	return c


func _physics_process(delta: float) -> void:
	_timer += delta
	match phase:
		Phase.FIGHT:
			if player.fighter.is_down():
				finish("perdeu")
			elif _standing() == 0:
				finish("venceu")
			elif player.global_position.distance_to(_center) > LEAVE_DISTANCE:
				finish("fugiu")
			else:
				fight_count.emit(_standing(), foes.size())
		Phase.OUTRO:
			# Caiu sangrando depois de vencer ou fugir: conta como derrota (uma vez).
			if result != "perdeu" and player.fighter.is_down():
				result = "perdeu"
			if _timer >= OUTRO_TIME:
				phase = Phase.IDLE
				fight_started.emit("", [] as Array[Fighter])
				fight_finished.emit(result)


func finish(r: String) -> void:
	if phase != Phase.FIGHT:
		return
	result = r
	player.fighter.cancel_attack()
	for f: NpcFighter in foes:
		f.fighter.cancel_attack()
		f.active = false
		f.set_enemies([])
	player.fighter.opponents = []
	player.in_fight = false
	phase = Phase.OUTRO
	_timer = 0.0


## Some com quem ficou na estrada (troca de região).
func clear() -> void:
	for f: NpcFighter in foes:
		if is_instance_valid(f):
			f.queue_free()
	foes.clear()
