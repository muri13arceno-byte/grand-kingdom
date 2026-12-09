extends Node
## Estado global do jogo (o que precisa sobreviver a troca de cenas e ir para o save).
## O save em si fica em SaveSystem; aqui só os dados e a conversão para dicionário.

const START_YEAR: int = 1187

var year: int = START_YEAR
var day: int = 1
var coins: int = 0
var paused: bool = false
## Ficha do personagem atual (null = nenhum jogo começado: usa o Murilo).
var sheet: CharacterSheet = null
## Valores que começam pela ficha e depois mudam jogando.
var attributes: Dictionary[StringName, int] = {}
var skills: Dictionary[StringName, int] = {}
## O que carrega e veste (M4). Os mesmos objetos a vida toda: quem escuta
## `changed` não precisa se ligar de novo depois de um load.
var inventory: Inventory = Inventory.new()
## Ferimentos do jogador (o Fighter do jogador usa este mesmo objeto).
var wounds: Wounds = Wounds.new()
## Cicatrizes para sempre: {"part", "kind"}.
var scars: Array[Dictionary] = []
var reputation: Dictionary[StringName, int] = {}
var quests: Array[Dictionary] = []
## Onde o jogador estava ao salvar (null = ponto inicial da cena).
var player_position: Variant = null
var _flags: Dictionary[StringName, Variant] = {}
## Prática acumulada por habilidade (sobe pelo uso: ver train_skill).
var skill_xp: Dictionary[StringName, float] = {}


func reset() -> void:
	year = START_YEAR
	day = 1
	coins = 0
	paused = false
	sheet = null
	attributes.clear()
	skills.clear()
	inventory.from_dict({})
	inventory.capacity_kg = INF
	wounds.clear()
	scars.clear()
	reputation.clear()
	quests.clear()
	player_position = null
	_flags.clear()
	skill_xp.clear()


## Começa um jogo novo com a ficha: moedas, itens, habilidades e missão pessoal.
func start_new_game(new_sheet: CharacterSheet) -> void:
	reset()
	sheet = new_sheet
	var d: Dictionary = CharacterOptions.derive(new_sheet)
	coins = d["coins"]
	attributes.assign(d["attributes"])
	skills.assign(d["skills"])
	inventory.fill_start(d["items"])
	_update_capacity()
	reputation.assign(d["reputation"])
	var quest: Dictionary = d["quest"]
	if not String(quest.get("title", "")).is_empty():
		quests.append({"id": String(quest["id"]), "title": quest["title"], "desc": quest["desc"], "done": false})
	if d["can_read"]:
		set_flag(&"sabe_ler", true)
	EventBus.coins_changed.emit(coins)


## Ferida grave sarou: cicatriz para sempre. Na cabeça, aparece no rosto.
## Retorna o texto para mostrar na tela.
func add_scar(wound: Dictionary) -> String:
	var part: StringName = StringName(wound.get("part", &"tronco"))
	var kind: StringName = StringName(wound.get("kind", &"corte"))
	scars.append({"part": String(part), "kind": String(kind)})
	if part == &"cabeca" and sheet != null:
		var mark: StringName = &"cicatriz_bochecha" if kind == &"corte" and not sheet.marks.has(&"cicatriz_bochecha") 				else &"cicatriz_sobrancelha"
		if not sheet.marks.has(mark):
			sheet.marks.append(mark)
	var text: String = "A ferida sarou e deixou uma cicatriz %s. Para sempre." % Wounds.part_phrase(part)
	EventBus.scar_gained.emit(text)
	return text


## Prática para subir um ponto: fica mais difícil quanto mais alto o nível.
static func xp_for_next(level: int) -> float:
	return 6.0 + level * 0.6


## Habilidade sobe pelo uso: cada ação soma prática; prática cheia = +1 ponto (até 100).
## Retorna quantos pontos subiram.
func train_skill(skill: StringName, xp: float) -> int:
	if not skills.has(skill) or xp <= 0.0:
		return 0
	var gained: int = 0
	var acc: float = skill_xp.get(skill, 0.0) + xp
	while skills[skill] < 100 and acc >= xp_for_next(skills[skill]):
		acc -= xp_for_next(skills[skill])
		skills[skill] += 1
		gained += 1
	skill_xp[skill] = acc if skills[skill] < 100 else 0.0
	if gained > 0:
		EventBus.skill_raised.emit(skill, skills[skill])
	return gained


func set_flag(flag: StringName, value: Variant = true) -> void:
	_flags[flag] = value
	EventBus.flag_changed.emit(flag, value)


func get_flag(flag: StringName, default: Variant = null) -> Variant:
	return _flags.get(flag, default)


func has_flag(flag: StringName) -> bool:
	return _flags.has(flag)


## Soma (ou subtrai) moedas. Retorna false se não houver o bastante.
func add_coins(amount: int) -> bool:
	if coins + amount < 0:
		return false
	coins += amount
	EventBus.coins_changed.emit(coins)
	return true


func set_paused(value: bool) -> void:
	if paused == value:
		return
	paused = value
	get_tree().paused = value
	EventBus.game_paused.emit(value)


# ---------------------------------------------------------------- save

## Só tipos simples (JSON). Flags com valores complexos são ignoradas.
func to_dict() -> Dictionary:
	var flags: Dictionary = {}
	for f: StringName in _flags:
		var v: Variant = _flags[f]
		if v is bool or v is int or v is float or v is String:
			flags[String(f)] = v
	var out: Dictionary = {
		"year": year, "day": day, "coins": coins,
		"attributes": _str_keys(attributes), "skills": _str_keys(skills),
		"inventory": inventory.to_dict(), "wounds": wounds.to_array(), "scars": scars.duplicate(true),
		"reputation": _str_keys(reputation),
		"quests": quests.duplicate(true), "flags": flags,
		"skill_xp": _str_keys(skill_xp),
	}
	if player_position is Vector3:
		var p: Vector3 = player_position
		out["position"] = [p.x, p.y, p.z]
	return out


## Lê o estado de um save (já migrado). Tipos errados viram o padrão.
func from_dict(data: Dictionary, new_sheet: CharacterSheet) -> void:
	reset()
	sheet = new_sheet
	year = _int(data.get("year"), START_YEAR)
	day = maxi(_int(data.get("day"), 1), 1)
	coins = maxi(_int(data.get("coins"), 0), 0)
	attributes = _int_dict(data.get("attributes", {}))
	skills = _int_dict(data.get("skills", {}))
	for skill_name: Variant in skills:
		skills[skill_name] = clampi(skills[skill_name], 0, 100)
	reputation = _int_dict(data.get("reputation", {}))
	inventory.from_dict(data.get("inventory", {}))
	wounds.from_array(data.get("wounds", []))
	for sc: Variant in _as_array(data.get("scars", [])):
		if sc is Dictionary and Wounds.PARTS.has(StringName(str(sc.get("part", "")))):
			scars.append({"part": str(sc["part"]), "kind": str(sc.get("kind", "corte"))})
	for q: Variant in _as_array(data.get("quests", [])):
		if q is Dictionary:
			quests.append(q)
	var flags: Variant = data.get("flags", {})
	if flags is Dictionary:
		for f: Variant in flags:
			var v: Variant = flags[f]
			if v is bool or v is int or v is float or v is String:
				_flags[StringName(str(f))] = v
	var xp: Variant = data.get("skill_xp", {})
	if xp is Dictionary:
		for k: Variant in xp:
			if (xp[k] is int or xp[k] is float) and float(xp[k]) >= 0.0:
				skill_xp[StringName(str(k))] = float(xp[k])
	var pos: Variant = data.get("position", null)
	if pos is Array and pos.size() == 3 and (pos as Array).all(func(n: Variant) -> bool: return n is int or n is float):
		player_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	# Saves sem habilidades (versões antigas) ganham as da origem.
	if skills.is_empty() and sheet != null:
		var d: Dictionary = CharacterOptions.derive(sheet)
		attributes.assign(d["attributes"])
		skills.assign(d["skills"])
		reputation.assign(d["reputation"])
	_update_capacity()
	EventBus.coins_changed.emit(coins)


## Peso máximo pela Força (escolha 4B: além disso não pega).
func _update_capacity() -> void:
	inventory.capacity_kg = Inventory.capacity(int(attributes.get(&"forca", 5)))


static func _int(v: Variant, default: int) -> int:
	return int(v) if v is int or v is float else default


static func _str_keys(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in d:
		out[str(k)] = d[k]
	return out


static func _int_dict(v: Variant) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	if v is Dictionary:
		for k: Variant in v:
			if v[k] is int or v[k] is float:
				out[StringName(str(k))] = int(v[k])
	return out


static func _as_array(v: Variant) -> Array:
	return v if v is Array else []
