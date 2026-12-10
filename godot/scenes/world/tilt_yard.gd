class_name TiltYard
extends Node3D
## Estrebaria e campo da liça (M7), do outro lado da estrada, atrás da banca da
## Gunilde. O Bertram, cavalariço da companhia, cuida do Castanho e empresta o
## cavalo e uma lança a quem está alistado (escolha 4A). No campo:
## - pista da quintana (sul): vem da estrebaria para o fundo (+X) a galope, a
##   lança abaixada; em cheio conta para a missão; torto, o saco dá a volta;
## - pista das argolas (norte): três argolas na altura da ponta da lança.
## Cuida também do E perto do cavalo (montar) e montado (desmontar).
## Gerado por código, como o resto do cenário.

signal line(speaker: String, text: String, seconds: float)

const CENTER: Vector3 = Vector3(34.0, 0.0, 26.0)
const HALF: Vector2 = Vector2(12.0, 11.0)
const GATE_HALF: float = 2.2
const STABLE_SPOT: Vector3 = Vector3(17.6, 0.0, 31.4)
const HORSE_SPOT: Vector3 = Vector3(18.4, 0.0, 27.4)
const BERTRAM_SPOT: Vector3 = Vector3(16.0, 0.0, 28.6)
## Pistas: a ponta da lança passa em z = pista - Player.LANCE_LEFT.
const QUINTAIN_LANE_Z: float = 20.6
const RING_LANE_Z: float = 31.2
const LANE_X: Vector2 = Vector2(24.0, 45.0)
const QUINTAIN_X: float = 38.0
const RING_XS: Array[float] = [29.0, 34.0, 39.0]
const USE_DISTANCE: float = 2.4
const STOP_TO_DISMOUNT: float = 1.0

var player: Player
var horse: Horse
var bertram: PlayerModel
var quintain: Quintain
var rings: Array[RingPost] = []
## Argolas pegas nesta passada (as três na mesma passada rendem um elogio).
var _pass_rings: int = 0
var _pass_timer: float = 0.0


func _ready() -> void:
	_build()
	horse = Horse.new()
	horse.name = "Castanho"
	add_child(horse)
	horse.global_position = HORSE_SPOT
	horse.rotation.y = PI * 0.5  # de frente para o campo
	bertram = PlayerModel.new()
	bertram.name = "Bertram"
	bertram.sheet = bertram_sheet()
	bertram.position = BERTRAM_SPOT + Vector3(0, 0.05, 0)
	bertram.rotation.y = PI * 0.4
	add_child(bertram)
	_solid_capsule(BERTRAM_SPOT)
	quintain = Quintain.new()
	quintain.name = "Quintana"
	add_child(quintain)
	quintain.global_position = Vector3(QUINTAIN_X, 0.0, QUINTAIN_LANE_Z - Player.LANCE_LEFT - Quintain.ARM)
	quintain.struck.connect(_on_quintain)
	for x: float in RING_XS:
		var r: RingPost = RingPost.new()
		r.name = "Argola%d" % rings.size()
		add_child(r)
		r.global_position = Vector3(x, 0.0, RING_LANE_Z - Player.LANCE_LEFT - RingPost.ARM)
		r.taken.connect(_on_ring.bind(rings.size()))
		rings.append(r)


func setup(p: Player, camp: LevasCamp) -> void:
	player = p
	camp.add_talker("bertram", "Bertram", bertram)
	# O E daqui vem antes do resto (furtar, dormir), que continua valendo.
	var prev_prompt: Callable = camp.extra_prompt
	var prev_interact: Callable = camp.extra_interact
	camp.extra_prompt = func() -> String:
		var t: String = prompt_text()
		if not t.is_empty() or (player != null and player.is_mounted()):
			return t
		return String(prev_prompt.call()) if prev_prompt.is_valid() else ""
	camp.extra_interact = func() -> bool:
		if interact():
			return true
		if player != null and player.is_mounted():
			return false
		return bool(prev_interact.call()) if prev_interact.is_valid() else false
	p.lance_hit.connect(_on_lance_hit)


static func bertram_sheet() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"masculino"
	s.age = 52
	s.height = -0.3
	s.build = &"atarracado"
	s.face_shape = &"redondo"
	s.eye_color = &"castanho"
	s.skin = &"rosada"
	s.hair_style = &"raspado"
	s.hair_color = &"grisalho"
	s.beard = &"cheia"
	s.brows = &"grossa"
	s.nose_width = 0.7
	s.nose_length = 0.2
	s.ear_size = 0.7
	s.social_class = &"ferreiro"
	s.first_name = "Bertram"
	CharacterOptions.fix(s)
	return s


# ---------------------------------------------------------------- E

func near_horse() -> bool:
	return player != null and horse != null and not player.is_mounted() \
		and Vector2(player.global_position.x - horse.global_position.x, player.global_position.z - horse.global_position.z).length() <= USE_DISTANCE


func can_ride() -> bool:
	return GameState.get_flag(&"cavalo_emprestado", false) == true


func prompt_text() -> String:
	if player == null or player.fighter.is_down():
		return ""
	if player.is_mounted():
		if absf(player.mount.speed) > STOP_TO_DISMOUNT:
			return ""
		return "[E] Desmontar"
	if near_horse():
		if can_ride():
			return "[E] Montar no %s" % horse.horse_name
		return "O %s é da companhia: fale com o Bertram" % horse.horse_name
	return ""


func interact() -> bool:
	if player == null or player.fighter.is_down():
		return false
	if player.is_mounted():
		if absf(player.mount.speed) > STOP_TO_DISMOUNT:
			line.emit("", "Pare o cavalo para descer (S).", 2.0)
			return true
		player.dismount()
		return true
	if near_horse() and can_ride():
		return player.mount_horse(horse)
	return false


## Na hora de carregar um save: o cavalo volta para a estrebaria.
func reset_horse() -> void:
	if player != null and player.is_mounted():
		player.dismount()
	horse.halt()
	horse.global_position = HORSE_SPOT
	horse.rotation = Vector3(0, PI * 0.5, 0)
	horse.stamina = HorseRules.STAMINA_MAX


# ---------------------------------------------------------------- treino

func _on_quintain(clean: bool, _accuracy: float) -> void:
	if GameState.quest_state("licoes_de_sela") == "ativa":
		QuestBook.on_quintain(clean)
	if clean:
		var n: int = mini(int(GameState.get_flag(&"sela_quintana", 0)), 3)
		line.emit("Bertram", "Em cheio!" + (" (%d de 3)" % n if GameState.quest_state("licoes_de_sela") == "ativa" else ""), 2.5)
	else:
		line.emit("Bertram", "Torto! Olha o saco!", 2.0)


func _on_ring(index: int) -> void:
	if _pass_timer <= 0.0:
		_pass_rings = 0
	_pass_rings += 1
	_pass_timer = 4.0
	if GameState.quest_state("licoes_de_sela") == "ativa":
		QuestBook.on_ring(index)
	var text: String = "Argola!"
	if _pass_rings == rings.size():
		text = "As três numa passada só! Nem o Sir Aldo."
		GameState.train_skill(&"montaria", 3.0)
	line.emit("Bertram", text, 2.5)


func _on_lance_hit(info: Dictionary) -> void:
	if info.get("kind") == "lutador":
		var who: Fighter = info.get("target")
		var who_name: String = who.display_name if who != null else "Ele"
		if info.get("result") == CombatRules.Result.BLOCKED:
			line.emit("", "%s segurou a lança no escudo e foi jogado longe." % who_name, 2.5)
		elif bool(info.get("charge", false)):
			line.emit("", "A lança derruba %s." % who_name, 2.5)


func _physics_process(delta: float) -> void:
	_pass_timer = maxf(_pass_timer - delta, 0.0)
	if bertram != null:
		bertram.animate(delta, 0.0, true)
		# O Bertram acompanha quem está no campo com os olhos.
		if player != null and player.global_position.distance_to(BERTRAM_SPOT) < 40.0:
			var to: Vector3 = player.global_position - bertram.global_position
			bertram.rotation.y = lerp_angle(bertram.rotation.y, atan2(to.x, to.z), 1.0 - exp(-2.0 * delta))


# ---------------------------------------------------------------- cenário

func _build() -> void:
	var g: Node3D = Node3D.new()
	g.name = "Scenery"
	add_child(g)
	_build_field(g)
	_build_stable(g)
	_build_lanes(g)


func _build_field(g: Node3D) -> void:
	var c: Vector3 = CENTER
	# Chão de terra batida, um pouco mais claro nas pistas.
	_box(g, Vector3(HALF.x * 2.0 - 0.4, 0.04, HALF.y * 2.0 - 0.4), c + Vector3(0, 0.02, 0), Palette.DIRT.lightened(0.05))
	for z: float in [QUINTAIN_LANE_Z, RING_LANE_Z]:
		_box(g, Vector3(LANE_X.y - LANE_X.x, 0.045, 2.4), Vector3((LANE_X.x + LANE_X.y) * 0.5, 0.025, z), Palette.DIRT_DARK.lightened(0.15))
	var x0: float = c.x - HALF.x
	var x1: float = c.x + HALF.x
	var z0: float = c.z - HALF.y
	var z1: float = c.z + HALF.y
	_fence(g, Vector3(x0, 0, z0), Vector3(x1, 0, z0))
	_fence(g, Vector3(x1, 0, z0), Vector3(x1, 0, z1))
	_fence(g, Vector3(x1, 0, z1), Vector3(x0, 0, z1))
	# Portão no lado da estrebaria (oeste), largo para passar a cavalo.
	_fence(g, Vector3(x0, 0, z1), Vector3(x0, 0, c.z + GATE_HALF))
	_fence(g, Vector3(x0, 0, c.z - GATE_HALF), Vector3(x0, 0, z0))
	for z: float in [c.z - GATE_HALF, c.z + GATE_HALF]:
		_box(g, Vector3(0.3, 2.6, 0.3), Vector3(x0, 1.3, z), Palette.TIMBER)
		_banner(g, Vector3(x0, 2.6, z))
	# Bandeiras nos cantos do fundo e uma arquibancada baixa no norte.
	for p: Vector3 in [Vector3(x1, 0, z0), Vector3(x1, 0, z1)]:
		_box(g, Vector3(0.18, 3.4, 0.18), p + Vector3(0, 1.7, 0), Palette.TIMBER)
		_banner(g, p + Vector3(0, 3.4, 0))
	for i: int in 3:
		_box(g, Vector3(6.0, 0.12, 0.5), Vector3(c.x + 4.0, 0.45 + i * 0.4, z1 + 1.0 + i * 0.55), Palette.WOOD)
		_box(g, Vector3(6.0, 0.4 + i * 0.4, 0.12), Vector3(c.x + 4.0, (0.4 + i * 0.4) * 0.5, z1 + 1.25 + i * 0.55), Palette.TIMBER)


func _build_stable(g: Node3D) -> void:
	var s: Vector3 = STABLE_SPOT
	# Telheiro aberto na frente: postes, paredes de tábua e telhado de duas águas.
	var w: float = 6.0
	var d: float = 3.4
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			_box(g, Vector3(0.22, 2.6, 0.22), s + Vector3(x, 1.3, z), Palette.TIMBER)
	_box(g, Vector3(w, 2.2, 0.12), s + Vector3(0, 1.1, d * 0.5), Palette.WOOD.darkened(0.08))
	for x: float in [-w * 0.5, w * 0.5]:
		_box(g, Vector3(0.12, 2.2, d), s + Vector3(x, 1.1, 0), Palette.WOOD.darkened(0.08))
	for side: float in [1.0, -1.0]:
		_box(g, Vector3(w + 0.8, 0.12, d * 0.62), s + Vector3(0, 3.0, side * d * 0.26), Palette.ROOF_RED,
				Vector3(side * 0.45, 0, 0))
	_box(g, Vector3(w + 0.9, 0.18, 0.18), s + Vector3(0, 3.24, 0), Palette.TIMBER)
	# Tábuas horizontais escuras na parede do fundo.
	for y: float in [0.6, 1.2, 1.8]:
		_box(g, Vector3(w, 0.05, 0.02), s + Vector3(0, y, d * 0.5 - 0.07), Palette.TIMBER)
	_solid_box(g, Vector3(w, 2.4, 0.3), s + Vector3(0, 1.2, d * 0.5))
	for x: float in [-w * 0.5, w * 0.5]:
		_solid_box(g, Vector3(0.3, 2.4, d), s + Vector3(x, 1.2, 0))
	# Feno, cocho de água, sela no cavalete e um balde.
	for i: int in 3:
		_box(g, Vector3(1.0, 0.5, 0.6), s + Vector3(-2.0 + i * 0.4, 0.25 + (0.5 if i == 1 else 0.0), 1.0 - (0.0 if i == 1 else 0.0)),
				Palette.WHEAT.darkened(0.05 * i))
	_box(g, Vector3(1.6, 0.4, 0.5), s + Vector3(1.6, 0.3, 1.0), Palette.WOOD.darkened(0.2))
	_box(g, Vector3(1.45, 0.05, 0.38), s + Vector3(1.6, 0.48, 1.0), Color("#6FA8C9"))
	_box(g, Vector3(0.9, 0.7, 0.12), s + Vector3(2.3, 0.35, -0.6), Palette.TIMBER, Vector3(0, 0, 0.0))
	_box(g, Vector3(0.7, 0.2, 0.5), s + Vector3(2.3, 0.8, -0.6), Color("#6B3F24"))
	_box(g, Vector3(0.75, 0.04, 0.55), s + Vector3(2.3, 0.7, -0.6), Palette.VALDORIA_BLUE)
	_cylinder(g, 0.16, 0.13, 0.3, s + Vector3(-2.6, 0.15, -1.2), Palette.WOOD)
	# Argola de amarrar e a barra na frente.
	var rail: Vector3 = HORSE_SPOT + Vector3(0, 0, 1.2)
	for x: float in [-1.2, 1.2]:
		_box(g, Vector3(0.16, 1.1, 0.16), rail + Vector3(x, 0.55, 0), Palette.TIMBER)
	_box(g, Vector3(2.6, 0.1, 0.1), rail + Vector3(0, 1.0, 0), Palette.WOOD)
	_solid_box(g, Vector3(2.6, 1.1, 0.2), rail + Vector3(0, 0.55, 0))
	# Placa com uma ferradura.
	_box(g, Vector3(0.9, 0.5, 0.06), s + Vector3(0, 2.55, -d * 0.5 - 0.05), Palette.WOOD.lightened(0.1))
	var shoe: MeshInstance3D = _mesh(g, HorseModel._torus(0.12, 0.16), s + Vector3(0, 2.55, -d * 0.5 - 0.1), Color("#8C929B"))
	shoe.rotation = Vector3(PI * 0.5, 0, 0)
	shoe.scale = Vector3(1.0, 1.0, 1.2)


func _build_lanes(g: Node3D) -> void:
	# Barreira baixa à direita de cada pista (lado +Z), para guiar a passada.
	for z: float in [QUINTAIN_LANE_Z, RING_LANE_Z]:
		var bz: float = z + 1.5
		var x0: float = LANE_X.x + 1.5
		var x1: float = LANE_X.y - 1.5
		var posts: int = 8
		for i: int in posts:
			var x: float = lerpf(x0, x1, float(i) / float(posts - 1))
			_box(g, Vector3(0.14, 1.1, 0.14), Vector3(x, 0.55, bz), Palette.TIMBER)
		var mid: Vector3 = Vector3((x0 + x1) * 0.5, 1.05, bz)
		var rail: MeshInstance3D = _box(g, Vector3(x1 - x0, 0.12, 0.12), mid, Palette.VALDORIA_BLUE)
		rail.name = "Barreira"
		_box(g, Vector3(x1 - x0, 0.05, 0.13), mid + Vector3(0, -0.08, 0), Palette.VALDORIA_SILVER)
		_solid_box(g, Vector3(x1 - x0, 1.1, 0.25), Vector3((x0 + x1) * 0.5, 0.55, bz))
		# Estaca de partida pintada.
		_box(g, Vector3(0.2, 1.6, 0.2), Vector3(LANE_X.x + 0.5, 0.8, z - 1.4), Palette.FLOWER_RED)


func _banner(g: Node3D, top: Vector3) -> void:
	_box(g, Vector3(0.05, 0.05, 0.9), top + Vector3(0, -0.05, 0.42), Palette.TIMBER)
	_box(g, Vector3(0.03, 1.0, 0.7), top + Vector3(0, -0.58, 0.48), Palette.VALDORIA_BLUE)
	_box(g, Vector3(0.035, 0.08, 0.7), top + Vector3(0, -1.04, 0.48), Palette.VALDORIA_SILVER)
	_box(g, Vector3(0.04, 0.32, 0.12), top + Vector3(0, -0.5, 0.48), Palette.VALDORIA_SILVER)
	_box(g, Vector3(0.04, 0.12, 0.32), top + Vector3(0, -0.46, 0.48), Palette.VALDORIA_SILVER)


func _fence(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var dir: Vector3 = (b - a).normalized()
	var yaw: float = atan2(dir.x, dir.z)
	var posts: int = maxi(2, int(length / 2.5) + 1)
	for p: int in posts:
		var at: Vector3 = a.lerp(b, float(p) / float(posts - 1))
		_box(parent, Vector3(0.2, 1.3, 0.2), at + Vector3(0, 0.65, 0), Palette.WOOD)
	var mid: Vector3 = (a + b) * 0.5
	for y: float in [0.55, 1.05]:
		_box(parent, Vector3(0.08, 0.12, length), mid + Vector3(0, y, 0), Palette.WOOD, Vector3(0, yaw, 0))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = mid + Vector3(0, 0.65, 0)
	body.rotation.y = yaw
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, 1.3, length)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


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
	return _mesh(parent, HorseModel.cylinder(top, bottom, height, 18), pos, color)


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


func _solid_capsule(spot: Vector3) -> void:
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
