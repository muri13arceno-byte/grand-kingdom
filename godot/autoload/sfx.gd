extends Node
## Sons do jogo (M10): espadas, escudos, golpes, flechas, cascos, gritos de guerra
## e a trompa. Os arquivos são gerados por `tools/gen_sfx.py` (síntese, sem
## nada baixado) e ficam em assets/audio/sfx/<nome>_<n>.wav.
##
## Toca no mundo (3D, some com a distância) ou "na cabeça" (sem posição).
## Para a batalha de 100 soldados não virar barulho: cada som tem um limite de
## vezes por janela curta e quem está longe da câmera nem toca.
## Legendas de som (acessibilidade): sons que contam algo (gritos, trompa,
## cascos chegando) mandam EventBus.sound_caption com o texto.

const DIR: String = "res://assets/audio/sfx/"
const BUS: StringName = &"Efeitos"
## Quantas variações cada som tem.
const SETS: Dictionary[String, int] = {
	"espada_choque": 4, "escudo_bloqueio": 3, "golpe_corpo": 3, "golpe_vento": 3,
	"flecha": 2, "casco": 4, "grito_guerra": 2, "vitoria": 1, "trompa": 2,
}
## Volume base de cada um (dB) e quanto o tom varia (±).
const BASE_DB: Dictionary[String, float] = {
	"espada_choque": -4.0, "escudo_bloqueio": -3.0, "golpe_corpo": -2.0, "golpe_vento": -10.0,
	"flecha": -9.0, "casco": -8.0, "grito_guerra": 0.0, "vitoria": 0.0, "trompa": -1.0,
}
const PITCH_VAR: Dictionary[String, float] = {
	"espada_choque": 0.1, "escudo_bloqueio": 0.08, "golpe_corpo": 0.1, "golpe_vento": 0.12,
	"flecha": 0.1, "casco": 0.12, "grito_guerra": 0.05, "vitoria": 0.04, "trompa": 0.0,
}
## No máximo N toques do mesmo som a cada WINDOW segundos.
const WINDOW: float = 0.15
const MAX_IN_WINDOW: Dictionary[String, int] = {
	"espada_choque": 3, "escudo_bloqueio": 3, "golpe_corpo": 3, "golpe_vento": 2,
	"flecha": 2, "casco": 4, "grito_guerra": 1, "vitoria": 1, "trompa": 1,
}
## Legendas (só para os sons que contam algo a quem não ouve).
const CAPTIONS: Dictionary[String, String] = {
	"grito_guerra": "Gritos de guerra", "vitoria": "Gritos de vitória", "trompa": "Trompa de guerra", "casco": "Cascos de cavalo",
	"espada_choque": "Espadas se chocando",
}
const CAPTION_GAP: float = 2.5
## Alcance do som no mundo (m): além disso não toca.
const MAX_DISTANCE: float = 55.0
const POOL_3D: int = 28
const POOL_FLAT: int = 6

var _streams: Dictionary[String, Array] = {}
var _pool: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _recent: Dictionary[String, Array] = {}
var _caption_at: Dictionary[String, float] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _clock: float = 0.0
## Para os testes: quantos toques e o último som.
var played: int = 0
var last: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_bus()
	for set_name: String in SETS:
		var list: Array = []
		for i: int in SETS[set_name]:
			var path: String = "%s%s_%d.wav" % [DIR, set_name, i + 1]
			if ResourceLoader.exists(path):
				list.append(load(path))
		_streams[set_name] = list
	for i: int in POOL_3D:
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.bus = BUS
		p.unit_size = 7.0
		p.max_distance = MAX_DISTANCE
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_pool.append(p)
	for i: int in POOL_FLAT:
		var f: AudioStreamPlayer = AudioStreamPlayer.new()
		f.bus = BUS
		add_child(f)
		_flat.append(f)
	apply_volumes()


func _process(delta: float) -> void:
	_clock += delta


## Volumes das Opções (GameSettings): geral no Master, efeitos no barramento próprio.
func apply_volumes() -> void:
	_ensure_bus()
	AudioServer.set_bus_volume_db(0, _to_db(GameSettings.volume(&"geral")))
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, _to_db(GameSettings.volume(&"efeitos")))


static func _to_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var idx: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, BUS)
	AudioServer.set_bus_send(idx, &"Master")


func has_set(set_name: String) -> bool:
	return not (_streams.get(set_name, []) as Array).is_empty()


## Pode tocar agora? (limite de toques por janela curta)
func _allow(set_name: String) -> bool:
	var times: Array = _recent.get(set_name, [])
	while not times.is_empty() and _clock - float(times[0]) > WINDOW:
		times.pop_front()
	if times.size() >= MAX_IN_WINDOW.get(set_name, 3):
		_recent[set_name] = times
		return false
	times.append(_clock)
	_recent[set_name] = times
	return true


func _pick(set_name: String) -> AudioStream:
	var list: Array = _streams.get(set_name, [])
	if list.is_empty():
		return null
	return list[_rng.randi() % list.size()] as AudioStream


func _listener_pos() -> Variant:
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	return cam.global_position if cam != null and cam.is_inside_tree() else null


## Toca no mundo, em `pos`. true = tocou.
func play_at(set_name: String, pos: Vector3, volume_db: float = 0.0) -> bool:
	if not has_set(set_name):
		return false
	var ear: Variant = _listener_pos()
	if ear is Vector3 and (ear as Vector3).distance_to(pos) > MAX_DISTANCE:
		return false
	if not _allow(set_name):
		return false
	var p: AudioStreamPlayer3D = _free_3d(ear)
	p.stream = _pick(set_name)
	p.global_position = pos
	p.volume_db = BASE_DB.get(set_name, 0.0) + volume_db
	p.pitch_scale = 1.0 + _rng.randf_range(-1.0, 1.0) * PITCH_VAR.get(set_name, 0.08)
	p.play()
	_count(set_name)
	return true


## Toca sem posição (interface, ou a tropa inteira em volta).
func play(set_name: String, volume_db: float = 0.0) -> bool:
	if not has_set(set_name) or not _allow(set_name):
		return false
	var f: AudioStreamPlayer = _flat[0]
	for c: AudioStreamPlayer in _flat:
		if not c.playing:
			f = c
			break
	f.stream = _pick(set_name)
	f.volume_db = BASE_DB.get(set_name, 0.0) + volume_db
	f.pitch_scale = 1.0 + _rng.randf_range(-1.0, 1.0) * PITCH_VAR.get(set_name, 0.08)
	f.play()
	_count(set_name)
	return true


## Um tocador livre; se todos tocam, o que está mais longe de quem ouve.
func _free_3d(ear: Variant) -> AudioStreamPlayer3D:
	var worst: AudioStreamPlayer3D = _pool[0]
	var worst_d: float = -1.0
	for p: AudioStreamPlayer3D in _pool:
		if not p.playing:
			return p
		var d: float = (ear as Vector3).distance_to(p.global_position) if ear is Vector3 else p.get_playback_position()
		if d > worst_d:
			worst_d = d
			worst = p
	return worst


func _count(set_name: String) -> void:
	played += 1
	last = set_name
	if CAPTIONS.has(set_name) and GameSettings.sound_captions():
		var at: float = float(_caption_at.get(set_name, -99.0))
		if _clock - at >= CAPTION_GAP:
			_caption_at[set_name] = _clock
			EventBus.sound_caption.emit(CAPTIONS[set_name])


# ---------------------------------------------------------------- combate

## Som de um golpe que chegou em `target` (Fighter.hit_taken).
func fighter_hit(target: Fighter, result: CombatRules.Result, type: CombatRules.DmgType) -> void:
	var b: Node3D = target.body()
	if b == null or not b.is_inside_tree():
		return
	var at: Vector3 = b.global_position + Vector3(0, 1.3, 0)
	match result:
		CombatRules.Result.BLOCKED:
			play_at("escudo_bloqueio" if target.last_block_shield else "espada_choque", at)
		CombatRules.Result.PARRIED:
			play_at("espada_choque", at, 2.0)
		CombatRules.Result.GUARD_BROKEN:
			play_at("escudo_bloqueio" if target.last_block_shield else "espada_choque", at)
			play_at("golpe_corpo", at, -3.0)
		CombatRules.Result.HIT:
			play_at("golpe_corpo", at, 0.0 if type != CombatRules.DmgType.BLUNT else 2.0)


## Golpe no vento (errou, ou começou a descer).
func fighter_swing(attacker: Fighter) -> void:
	var b: Node3D = attacker.body()
	if b != null and b.is_inside_tree():
		play_at("golpe_vento", b.global_position + Vector3(0, 1.3, 0))


## Grito de uma tropa em `pos` (carga, começo da batalha, vitória).
func war_cry(pos: Vector3, louder: float = 0.0) -> bool:
	return play_at("grito_guerra", pos, louder)
