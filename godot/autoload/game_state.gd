extends Node
## Estado global do jogo (o que precisa sobreviver a troca de cenas e ir para o save).
## O save em si fica em SaveSystem; aqui só os dados e a conversão para dicionário.

const START_YEAR: int = 1187
## Chance de o soldo atrasar num dia ("quando pagam, e costumam atrasar").
const SOLDO_LATE_CHANCE: float = 0.25
const BED_TAX: int = 2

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
## Patente (índice em Ranks.LIST) e mérito visto pelos superiores (M5).
var rank: int = 0
var merit: int = 0
## Memória dos NPCs: id do NPC → lista do que ele lembra (chaves das falas).
var npc_memory: Dictionary[StringName, Array] = {}
## Relação pessoal com cada NPC (-10 a +10).
var relations: Dictionary[StringName, int] = {}
## Minuto do dia (0..1439) (M6). O dia é `day`; a estação sai do dia (Calendar).
var minute: float = Calendar.START_MINUTE
## Semente do mundo: sorteia o clima e o atraso do soldo (fixa por jogo).
var world_seed: int = 1187
## Estoque e bolsa dos vendedores (Market).
var market: Dictionary = {}
## Soldo que a Coroa ficou devendo (atrasos).
var soldo_owed: int = 0
## M8: onde o jogador está (WorldMap.PLACES), o encontro da estrada em que
## parou ({"a", "b", "f", "dest"}; vazio = não está na estrada), ordens geradas,
## o cavalo próprio ({} = não tem) e dias seguidos fora do Pátio sem ordem.
var region: StringName = &"aldermarch"
var road: Dictionary = {}
var orders: Array[Dictionary] = []
var own_horse: Dictionary = {}
var away_days: int = 0
## M9: a sua lança (Troops) e o resultado das batalhas já lutadas (id → "venceu"/"perdeu").
var troops: Array[Dictionary] = []
var battles: Dictionary = {}
## M9: a guerra em andamento (Campaign): próximas batalhas e o que já aconteceu.
var war: Dictionary = {}
## M10: fama (0..100) e honra (−100..+100) para os destinos (Destiny).
var fame: int = 0
var honor: int = 0
## Dias fora do Pátio sem ordem até contar como falta.
const AWAY_GRACE: int = 2


func reset() -> void:
	Campaign.active = ""  # nenhuma batalha segue de uma partida para outra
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
	rank = 0
	merit = 0
	npc_memory.clear()
	relations.clear()
	minute = Calendar.START_MINUTE
	world_seed = 1187
	market.clear()
	soldo_owed = 0
	region = &"aldermarch"
	road.clear()
	orders.clear()
	own_horse.clear()
	away_days = 0
	troops.clear()
	battles.clear()
	war = {}
	fame = 0
	honor = 0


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
	reputation.assign(Factions.starting(d["reputation"]))
	world_seed = randi()
	var quest: Dictionary = d["quest"]
	if not String(quest.get("title", "")).is_empty():
		quests.append(_new_quest(String(quest["id"]), String(quest["title"]), String(quest["desc"]), "pessoal"))
	if d["can_read"]:
		set_flag(&"sabe_ler", true)
	_ensure_main_quest()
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


# ---------------------------------------------------------------- missões (M5)

static func _new_quest(id: String, title: String, desc: String, kind: String) -> Dictionary:
	return {"id": id, "title": title, "desc": desc, "kind": kind, "state": "ativa", "stage": "",
		"done": false, "log": []}


## Quem começa o jogo (ou abre um save de antes do M5) ainda não está alistado.
func _ensure_main_quest() -> void:
	if quest_state("alistamento") == "" and not has_flag(&"alistado"):
		start_quest("alistamento")


func find_quest(id: String) -> Dictionary:
	for q: Dictionary in quests:
		if String(q.get("id", "")) == id:
			return q
	return {}


## "" (nunca começou), "ativa", "feita" ou "falhou".
func quest_state(id: String) -> String:
	var q: Dictionary = find_quest(id)
	return "" if q.is_empty() else String(q.get("state", "ativa"))


## Começa uma missão escrita (QuestBook). Já começada: não faz nada.
func start_quest(id: String) -> bool:
	if not QuestBook.has(id) or not find_quest(id).is_empty():
		return false
	var data: Dictionary = QuestBook.QUESTS[id]
	var q: Dictionary = _new_quest(id, String(data["title"]), String(data["desc"]), String(data["kind"]))
	quests.append(q)
	_log_quest(q, String(data["desc"]))
	EventBus.quest_changed.emit(id, "ativa")
	return true


## Retorna true se a etapa mudou.
func set_quest_stage(id: String, stage: String) -> bool:
	if quest_state(id) == "":
		start_quest(id)
	var q: Dictionary = find_quest(id)
	if q.is_empty() or q["state"] != "ativa" or q["stage"] == stage:
		return false
	q["stage"] = stage
	var text: String = QuestBook.stage_text(id, stage)
	if not text.is_empty():
		_log_quest(q, text)
	EventBus.quest_changed.emit(id, "ativa")
	return true


## Encerra (feita ou falhou). Missão que nem tinha começado começa e já fecha.
## Retorna true se a missão fechou agora.
func finish_quest(id: String, ok: bool = true, note: String = "") -> bool:
	if quest_state(id) == "":
		start_quest(id)
	var q: Dictionary = find_quest(id)
	if q.is_empty() or q["state"] != "ativa":
		return false
	q["state"] = "feita" if ok else "falhou"
	q["done"] = true
	var text: String = note
	if text.is_empty() and QuestBook.has(id):
		text = String(QuestBook.QUESTS[id]["done"])
	if not text.is_empty():
		_log_quest(q, text)
	EventBus.quest_changed.emit(id, q["state"])
	return true


func _log_quest(q: Dictionary, text: String) -> void:
	var log: Array = q.get("log", [])
	log.append("Dia %d: %s" % [day, text])
	q["log"] = log


# ---------------------------------------------------------------- mérito e patente

## Mérito aos olhos dos superiores (nunca mostrado como número: ver Ranks.opinion).
func add_merit(amount: int) -> void:
	merit = clampi(merit + amount, -50, 100)


## Sobe uma patente (até `limit`: o sargento só faz Soldado de Linha; a guerra,
## até Sargento). Retorna false se não subiu.
func promote(limit: int = Ranks.MAX_RANK_NOW) -> bool:
	if rank >= limit:
		return false
	rank += 1
	add_fame(5)
	EventBus.rank_changed.emit(rank)
	return true


## M10: fama (o que contam de você) e honra (o que você fez quando ninguém mandava).
func add_fame(amount: int) -> void:
	fame = clampi(fame + amount, 0, Destiny.FAME_MAX)


func add_honor(amount: int) -> void:
	honor = clampi(honor + amount, Destiny.HONOR_MIN, Destiny.HONOR_MAX)


# ---------------------------------------------------------------- NPCs

func remember(npc: StringName, key: String) -> void:
	var list: Array = npc_memory.get(npc, [])
	if not list.has(key):
		list.append(key)
	npc_memory[npc] = list


func remembers(npc: StringName, key: String) -> bool:
	return (npc_memory.get(npc, []) as Array).has(key)


func change_relation(npc: StringName, amount: int) -> void:
	relations[npc] = clampi(int(relations.get(npc, 0)) + amount, -10, 10)


func relation(npc: StringName) -> int:
	return int(relations.get(npc, 0))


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


# ---------------------------------------------------------------- tempo (M6)

## Clima de agora (sai da semente, do dia e da hora).
func weather() -> StringName:
	return Weather.at(world_seed, day, minute)


func season() -> StringName:
	return Calendar.season(day)


func daylight() -> float:
	return Calendar.daylight(minute, day)


## Passa o tempo. Cada hora cheia avisa; cada meia-noite começa um dia novo
## (soldo, estoque dos vendedores, taxa do Tibald) e às vezes uma estação nova.
func advance_minutes(amount: float) -> void:
	if amount <= 0.0:
		return
	var left: float = amount
	while left > 0.0:
		var to_hour: float = 60.0 - fmod(minute, 60.0)
		var step: float = minf(left, to_hour)
		var before_weather: StringName = weather()
		var full_hour: bool = step >= to_hour - 0.0001
		minute += step
		left -= step
		if full_hour:
			minute = roundf(minute)
		if minute >= Calendar.MINUTES_PER_DAY - 0.0001:
			minute = 0.0
			_new_day()
		if full_hour:
			EventBus.hour_passed.emit(Calendar.hour(minute))
			for note: String in Campaign.tick():
				EventBus.world_notice.emit(note)
		var now_weather: StringName = weather()
		if now_weather != before_weather:
			EventBus.weather_changed.emit(now_weather)


## Avança até o horário (minuto do dia) dado, sempre para frente.
func advance_to(target_minute: float) -> float:
	var m: float = Calendar.minutes_until(minute, target_minute)
	advance_minutes(m)
	return m


func _new_day() -> void:
	var old_season: StringName = season()
	day += 1
	year = START_YEAR + Calendar.years_passed(day)
	Market.restock_all()
	# A Gunilde dá no máximo um pão fiado por dia.
	set_flag(&"pao_fiado", false)
	# Furto que ninguém viu: no dia seguinte a vivandeira dá falta e o boato corre.
	if get_flag(&"furto_pendente", false):
		set_flag(&"furto_pendente", false)
		set_flag(&"furtou_gunilde", true)
		Factions.change(&"povo", -1)
		add_honor(-6)
	_pay_soldo()
	var wages: String = Troops.pay_wages()
	if not wages.is_empty():
		EventBus.world_notice.emit(wages)
	_bed_tax()
	Orders.on_new_day()
	_check_absence()
	EventBus.day_started.emit(day)
	if season() != old_season:
		EventBus.season_changed.emit(season())


## Soldo de manhã, para quem está alistado. "Quando pagam": às vezes atrasa,
## e o atrasado vem junto no dia que pagarem.
func _pay_soldo() -> void:
	if not has_flag(&"alistado"):
		return
	var due: int = Ranks.soldo(rank)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, "soldo"])
	if rng.randf() < SOLDO_LATE_CHANCE:
		soldo_owed += due
		EventBus.world_notice.emit("O pagador não apareceu. Soldo atrasado de novo.")
		return
	var total: int = due + soldo_owed
	soldo_owed = 0
	add_coins(total)
	EventBus.world_notice.emit("O pagador passou: +%s de soldo." % CharacterOptions.money_text(total))


## O Tibald cobra a taxa de cama toda semana de quem já pagou uma vez
## (a ampulheta da fala de pagar). Sem os dois cobres, a cama vai para outro.
func _bed_tax() -> void:
	if not remembers(&"tibald", "pagou") or has_flag(&"tibald_punido"):
		return
	var since: int = int(get_flag(&"taxa_dia", 0))
	if since <= 0:
		set_flag(&"taxa_dia", day)
		return
	if day - since < 7:
		return
	set_flag(&"taxa_dia", day)
	if add_coins(-BED_TAX):
		set_flag(&"sem_cama", false)
		EventBus.world_notice.emit("O Cabo Tibald cobrou a taxa de cama da semana: −%s." % CharacterOptions.money_text(BED_TAX))
	else:
		set_flag(&"sem_cama", true)
		EventBus.world_notice.emit("Sem dois cobres para o Tibald: esta semana sua cama é a lama.")


## Alistado longe do Pátio sem ordem: a partir do segundo dia é falta.
func _check_absence() -> void:
	if not has_flag(&"alistado") or region == &"aldermarch" or not Orders.active().is_empty():
		away_days = 0
		return
	away_days += 1
	if away_days >= AWAY_GRACE:
		add_merit(-1)
		add_honor(-3)
		Factions.change(&"companhia", -2)
		EventBus.world_notice.emit("Faltou à chamada no Pátio. O sargento anotou, e o Tibald espalhou.")


## Pode dormir no barracão (pagou a taxa, ou resolveu a história com o Tibald).
func has_bed() -> bool:
	if has_flag(&"tibald_punido") or quest_state("taxa_de_cama") == "feita":
		return true
	return remembers(&"tibald", "pagou") and not get_flag(&"sem_cama", false)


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
		"rank": rank, "merit": merit,
		"npc_memory": _str_keys(npc_memory), "relations": _str_keys(relations),
		"minute": minute, "world_seed": world_seed, "market": market.duplicate(true), "soldo_owed": soldo_owed,
		"region": String(region), "road": road.duplicate(true), "orders": orders.duplicate(true),
		"own_horse": own_horse.duplicate(true), "away_days": away_days,
		"troops": troops.duplicate(true), "battles": battles.duplicate(true),
		"war": war.duplicate(true),
		"fame": fame, "honor": honor,
	}
	if player_position is Vector3:
		var p: Vector3 = player_position
		out["position"] = [p.x, p.y, p.z]
	return out


## Lê o estado de um save (já migrado). Tipos errados viram o padrão.
func from_dict(data: Dictionary, new_sheet: CharacterSheet) -> void:
	Campaign.active = ""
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
		if q is Dictionary and q.get("id") is String:
			quests.append(_read_quest(q))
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
	rank = clampi(_int(data.get("rank"), 0), 0, Ranks.LIST.size() - 1)
	merit = clampi(_int(data.get("merit"), 0), -50, 100)
	var mem: Variant = data.get("npc_memory", {})
	if mem is Dictionary:
		for k: Variant in mem:
			var keys: Array = []
			for item: Variant in _as_array(mem[k]):
				if item is String:
					keys.append(item)
			npc_memory[StringName(str(k))] = keys
	var rel: Dictionary[StringName, int] = _int_dict(data.get("relations", {}))
	for k: StringName in rel:
		relations[k] = clampi(rel[k], -10, 10)
	var m: Variant = data.get("minute", Calendar.START_MINUTE)
	minute = fposmod(float(m), Calendar.MINUTES_PER_DAY) if m is int or m is float else Calendar.START_MINUTE
	world_seed = _int(data.get("world_seed"), 1187)
	market = Market.read_save(data.get("market", {}))
	soldo_owed = maxi(_int(data.get("soldo_owed"), 0), 0)
	# M8: campos novos opcionais (saves antigos estão em Aldermarch, sem ordens nem cavalo).
	var reg: StringName = StringName(str(data.get("region", "aldermarch")))
	region = reg if WorldMap.PLACES.has(reg) and WorldMap.can_enter(reg) else &"aldermarch"
	road = _read_road(data.get("road", {}))
	if region == WorldMap.ROAD and road.is_empty():
		region = &"aldermarch"
	orders = Orders.read_save(data.get("orders", []))
	own_horse = HorseMarket.read_save(data.get("own_horse", {}))
	away_days = maxi(_int(data.get("away_days"), 0), 0)
	troops = Troops.read_save(data.get("troops", []))
	var fought: Variant = data.get("battles", {})
	if fought is Dictionary:
		for k: Variant in fought:
			if fought[k] is String:
				battles[str(k)] = fought[k]
	war = Campaign.read_save(data.get("war", {}))
	# M10: saves antigos começam com fama e honra zeradas.
	fame = clampi(_int(data.get("fame"), 0), 0, Destiny.FAME_MAX)
	honor = clampi(_int(data.get("honor"), 0), Destiny.HONOR_MIN, Destiny.HONOR_MAX)
	var pos: Variant = data.get("position", null)
	if pos is Array and pos.size() == 3 and (pos as Array).all(func(n: Variant) -> bool: return n is int or n is float):
		player_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	# Saves sem habilidades (versões antigas) ganham as da origem.
	if skills.is_empty() and sheet != null:
		var d: Dictionary = CharacterOptions.derive(sheet)
		attributes.assign(d["attributes"])
		skills.assign(d["skills"])
		reputation.assign(d["reputation"])
	# Saves de antes do M6 não têm as facções novas: entram com o valor de começo.
	for f: StringName in Factions.START:
		if not reputation.has(f):
			reputation[f] = Factions.START[f]
	_update_capacity()
	_ensure_main_quest()
	EventBus.coins_changed.emit(coins)


## Encontro da estrada no save: os dois lugares do trecho, onde (0..1) e o destino.
static func _read_road(v: Variant) -> Dictionary:
	if not v is Dictionary:
		return {}
	var d: Dictionary = v
	var a: StringName = StringName(str(d.get("a", "")))
	var b: StringName = StringName(str(d.get("b", "")))
	var dest: StringName = StringName(str(d.get("dest", "")))
	if WorldMap.road_between(a, b).is_empty() or not WorldMap.can_enter(dest):
		return {}
	var f: Variant = d.get("f", 0.5)
	var out: Dictionary = {"a": a, "b": b, "f": clampf(float(f), 0.0, 1.0) if f is int or f is float else 0.5, "dest": dest}
	if Encounters.KINDS.has(str(d.get("enc", ""))):
		out["enc"] = str(d["enc"])
		var toll: Variant = d.get("toll")
		if toll is int or toll is float:
			out["toll"] = clampi(int(toll), 0, 30)
	return out


## Missão do save: saves de antes do M5 só tinham "done".
static func _read_quest(q: Dictionary) -> Dictionary:
	var done: bool = q.get("done") == true
	var state: String = str(q.get("state", "feita" if done else "ativa"))
	if not ["ativa", "feita", "falhou"].has(state):
		state = "feita" if done else "ativa"
	var log: Array = []
	for line: Variant in _as_array(q.get("log", [])):
		if line is String:
			log.append(line)
	return {"id": String(q["id"]), "title": str(q.get("title", "")), "desc": str(q.get("desc", "")),
		"kind": str(q.get("kind", "principal" if QuestBook.has(String(q["id"])) else "pessoal")),
		"state": state, "stage": str(q.get("stage", "")), "done": state != "ativa", "log": log}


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
