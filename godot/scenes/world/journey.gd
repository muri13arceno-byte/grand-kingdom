class_name Journey
extends Node3D
## Viagem pelo mapa (M8). Cuida de:
## - trocar de região: Aldermarch fica na origem; os outros lugares são
##   RegionStage montados longe dali quando você chega (e desmontados ao sair);
## - viajar: o caminho do mapa, o tempo passando (a pé ou no seu cavalo) e os
##   encontros na estrada, que te deixam na região "estrada" até decidir;
## - a luta do encontro (RoadFight) e o que acontece depois;
## - o cavalo próprio: aparece amarrado onde você chega e vai junto na viagem;
## - o quadro de ordens no Pátio (E abre a tela das ordens).

signal line(speaker: String, text: String, seconds: float)
## Um encontro na estrada pede decisão (a tela mostra o texto e as escolhas).
signal encounter_opened(enc: Dictionary)
signal orders_requested
signal sleep_requested(where: String, price: int)
## Chegou num lugar (depois de viajar ou ao carregar).
signal arrived(place: StringName)
## M9: mesa de guerra do Marechal (acampamento).
signal war_requested

## Aldermarch: onde se chega pela estrada, onde o cavalo fica e o quadro de ordens.
const ALDERMARCH_SPAWN: Vector3 = Vector3(5.2, 0.1, 35.0)
const ALDERMARCH_HORSE: Vector3 = Vector3(9.6, 0.0, 34.0)
const BOARD_SPOT: Vector3 = Vector3(-5.6, 0.0, 10.0)
const USE_DISTANCE: float = 2.2

var player: Player
var camp: LevasCamp
var day_night: DayNight
var region: RegionStage = null
var fight: RoadFight
var horse: Horse = null
## Encontro em aberto (esperando escolha) ou o da luta que está acontecendo.
var encounter: Dictionary = {}
var choosing: bool = false
## O que mostrar de Aldermarch (some quando se está em outro lugar).
var aldermarch_nodes: Array[Node3D] = []


func _ready() -> void:
	name = "Journey"
	fight = RoadFight.new()
	fight.name = "RoadFight"
	add_child(fight)
	fight.fight_finished.connect(_on_fight_finished)
	_build_board()


func setup(p: Player, c: LevasCamp, dn: DayNight, hide: Array[Node3D]) -> void:
	player = p
	camp = c
	day_night = dn
	aldermarch_nodes = hide
	aldermarch_nodes.append(aldermarch_board)
	var prev_prompt: Callable = camp.extra_prompt
	var prev_interact: Callable = camp.extra_interact
	camp.extra_prompt = func() -> String:
		var t: String = prompt_text()
		if not t.is_empty():
			return t
		return String(prev_prompt.call()) if prev_prompt.is_valid() else ""
	camp.extra_interact = func() -> bool:
		if interact():
			return true
		return bool(prev_interact.call()) if prev_interact.is_valid() else false


func is_busy() -> bool:
	return choosing or fight.is_busy()


func place_id() -> StringName:
	return GameState.region


# ---------------------------------------------------------------- regiões

## Monta o lugar e põe o jogador (na chegada, ou onde estava no save).
func enter_region(id: StringName, at_spawn: bool = true) -> void:
	if not WorldMap.can_enter(id):
		id = WorldMap.START
	fight.clear()
	if region != null:
		for t: String in region.talkers:
			camp.remove_talker(t)
		region.queue_free()
		remove_child(region)
		region = null
	GameState.region = id
	var home: bool = id == WorldMap.START
	for n: Node3D in aldermarch_nodes:
		n.visible = home
	if not home:
		region = RegionStage.new()
		region.place_id = id
		region.position = WorldMap.origin(id)
		add_child(region)
		for t: String in region.talkers:
			camp.add_talker(t, String(region.talkers[t]["name"]), region.talkers[t]["node"])
		region.sleep_requested.connect(func(where: String, price: int) -> void: sleep_requested.emit(where, price))
		region.war_requested.connect(func() -> void: war_requested.emit())
	if id != WorldMap.ROAD:
		GameState.road = {}
	if at_spawn and player != null:
		if player.is_mounted():
			player.dismount(false, true)
		player.global_position = spawn_point()
		player.velocity = Vector3.ZERO
	place_horse()
	if day_night != null:
		day_night.snap()
	arrived.emit(id)


func spawn_point() -> Vector3:
	return ALDERMARCH_SPAWN if region == null else region.spawn_point()


func horse_point() -> Vector3:
	return ALDERMARCH_HORSE if region == null else region.horse_point()


# ---------------------------------------------------------------- cavalo próprio

## Põe o seu cavalo amarrado no lugar (ou tira, se não tiver mais).
func place_horse() -> void:
	if horse != null and player != null and player.mount == horse:
		player.dismount(false, true)
	if horse != null:
		horse.queue_free()
		horse = null
	if GameState.own_horse.is_empty():
		return
	horse = Horse.new()
	HorseMarket.dress(horse, GameState.own_horse)
	horse.name = "CavaloProprio"
	add_child(horse)
	horse.global_position = horse_point()
	horse.rotation.y = PI


func near_horse() -> bool:
	return horse != null and player != null and not player.is_mounted() \
		and Vector2(player.global_position.x - horse.global_position.x, player.global_position.z - horse.global_position.z).length() <= 2.4


func horse_speed() -> float:
	return float(GameState.own_horse.get("speed", 1.0)) if not GameState.own_horse.is_empty() else 1.0


# ---------------------------------------------------------------- E

func prompt_text() -> String:
	if player == null or player.fighter.is_down() or player.is_mounted() or is_busy():
		return ""
	if near_horse():
		return "[E] Montar no %s" % horse.horse_name
	if region != null:
		return region.prompt_text(player)
	if _near(BOARD_SPOT):
		var here: Array[Dictionary] = Orders.deliverable_at(WorldMap.START)
		if not here.is_empty():
			return "[E] Quadro de ordens · relatar ao sargento: %s" % here[0]["title"]
		return "[E] Quadro de ordens da Companhia"
	return ""


func interact() -> bool:
	if player == null or player.fighter.is_down() or player.is_mounted() or is_busy():
		return false
	if near_horse():
		return player.mount_horse(horse)
	if region != null:
		var t: String = region.interact(player)
		if t.is_empty():
			return false
		if t != "-":
			line.emit("", t, 4.0)
		return true
	if _near(BOARD_SPOT):
		orders_requested.emit()
		return true
	return false


func _near(spot: Vector3) -> bool:
	return Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length() <= USE_DISTANCE


# ---------------------------------------------------------------- viagem

## Por que não dá para partir agora ("" = dá).
func travel_block(dest: StringName) -> String:
	if not WorldMap.PLACES.has(dest):
		return "Esse lugar não existe."
	if not WorldMap.can_enter(dest):
		return String(WorldMap.place(dest).get("why", "Não dá para ir até lá."))
	if dest == GameState.region:
		return "Você já está aqui."
	if is_busy():
		return "Agora não: resolva o que está na sua frente."
	if player.fighter.is_down():
		return "Você está no chão."
	if player.fighter.wounds.bleed_rate() > 0.0:
		return "Você está sangrando. Enfaixe antes (B)."
	if player.is_mounted() and player.mount != horse:
		return "O %s é da companhia: não sai do Pátio. Desça dele antes." % player.mount.horse_name
	if trip(dest).is_empty():
		return "Não tem estrada até lá."
	return ""


## Trechos até o destino. Na estrada (depois de um encontro), o primeiro trecho
## é o pedaço que falta (para frente ou de volta, o que for mais curto).
func trip(dest: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if GameState.region == WorldMap.ROAD and not GameState.road.is_empty():
		var r: Dictionary = GameState.road
		var a: StringName = r["a"]
		var b: StringName = r["b"]
		var km: float = float(WorldMap.road_between(a, b)["km"])
		var f: float = float(r["f"])
		var via_b: Array[StringName] = WorldMap.path(b, dest)
		var via_a: Array[StringName] = WorldMap.path(a, dest)
		var cost_b: float = INF if via_b.is_empty() else (1.0 - f) * km + WorldMap.route_km(via_b)
		var cost_a: float = INF if via_a.is_empty() else f * km + WorldMap.route_km(via_a)
		if cost_b == INF and cost_a == INF:
			return out
		var go_b: bool = cost_b <= cost_a
		var leg: Dictionary = WorldMap.road_between(a, b)
		out.append({"a": a if go_b else b, "b": b if go_b else a, "km": km * ((1.0 - f) if go_b else f),
			"danger": float(leg["danger"]), "who": String(leg["who"]), "partial": true})
		out.append_array(WorldMap.legs(via_b if go_b else via_a))
		return out
	return WorldMap.legs(WorldMap.path(GameState.region, dest))


## Horas até o destino (para o mapa).
func trip_hours(dest: StringName) -> Dictionary:
	var km: float = 0.0
	for leg: Dictionary in trip(dest):
		km += float(leg["km"])
	return {"km": km, "foot": WorldMap.hours(km, false), "horse": WorldMap.hours(km, true, horse_speed()),
		"mounted": horse != null}


## Parte para o destino. "" = partiu (chegou ou parou num encontro); senão o motivo.
func travel(dest: StringName) -> String:
	var why: String = travel_block(dest)
	if not why.is_empty():
		return why
	var mounted: bool = horse != null
	if player.is_mounted():
		player.dismount(false, true)
	var legs: Array[Dictionary] = trip(dest)
	# Já está na estrada enquanto o tempo passa (a ausência conta desde a partida).
	GameState.region = WorldMap.ROAD
	GameState.road = {"a": legs[0]["a"], "b": legs[0]["b"], "f": 0.0, "dest": dest}
	var total_h: float = 0.0
	for leg: Dictionary in legs:
		var h: float = WorldMap.hours(float(leg["km"]), mounted, horse_speed())
		var enc: Dictionary = {}
		if not leg.get("partial", false):
			var force: String = "bandidos" if not Orders.hunt_on_leg(leg["a"], leg["b"]).is_empty() else ""
			enc = Encounters.roll(leg, h, mounted, force)
		if not enc.is_empty():
			var f: float = float(enc["f"])
			advance(h * f)
			total_h += h * f
			GameState.road = {"a": leg["a"], "b": leg["b"], "f": f, "dest": dest}
			enter_region(WorldMap.ROAD)
			_start_encounter(enc)
			return ""
		advance(h)
		total_h += h
	enter_region(dest)
	line.emit("", "%s. %s de estrada%s." % [WorldMap.place_name(dest), WorldMap.hours_text(total_h),
		" no lombo do %s" % horse.horse_name if mounted and horse != null else " a pé"], 5.0)
	if mounted:
		GameState.train_skill(&"montaria", total_h * 0.4)
	return ""


## Faz o tempo da viagem passar: as feridas e o fôlego andam junto.
func advance(hours: float) -> void:
	var minutes: float = hours * 60.0
	if minutes <= 0.0:
		return
	var f: Fighter = player.fighter
	var real: float = minutes / Calendar.TIME_SCALE
	var t: float = 0.0
	while t < real and not f.is_down():
		var step: float = minf(5.0, real - t)
		f.tick(step)
		t += step
	GameState.advance_minutes(minutes)
	if day_night != null:
		day_night.snap()


# ---------------------------------------------------------------- encontros

func _start_encounter(enc: Dictionary) -> void:
	encounter = enc
	choosing = true
	# O save lembra do encontro em aberto: carregar volta para a mesma decisão.
	if not GameState.road.is_empty():
		GameState.road["enc"] = String(enc["kind"])
		GameState.road["toll"] = int(enc["toll"])
	if player != null:
		player.global_position = spawn_point()
	encounter_opened.emit(enc)


## Carregou um save no meio de um encontro sem decisão: abre de novo.
func resume_encounter() -> void:
	var r: Dictionary = GameState.road
	if GameState.region != WorldMap.ROAD or r.is_empty() or not r.has("enc"):
		return
	var enc: Dictionary = Encounters.make(String(r["enc"]), r["a"], r["b"], float(r["f"]))
	# O pedágio é o que foi pedido na hora (a bolsa pode ter mudado depois).
	if r.has("toll"):
		enc["toll"] = int(r["toll"])
	_start_encounter(enc)


## Escolha no encontro. Retorna o resultado (Encounters.resolve) e já começa a
## luta ou segue viagem.
func choose(choice: String) -> Dictionary:
	if not choosing or encounter.is_empty():
		return {}
	var res: Dictionary = Encounters.resolve(encounter, choice, horse != null, horse_speed())
	if res.get("fight", false):
		choosing = false
		if horse != null and not player.is_mounted():
			# Com cavalo próprio, a luta começa montado.
			horse.global_position = player.global_position + Vector3(2.0, 0, 1.0)
			horse.rotation.y = player.rotation.y
			player.mount_horse(horse)
		fight.start(player, encounter)
		line.emit("", String(res["text"]), 2.5)
	elif res.get("done", false):
		choosing = false
		GameState.road.erase("enc")
		GameState.road.erase("toll")
	return res


## Depois de resolver sem luta: segue para onde ia.
func continue_trip() -> String:
	if GameState.road.is_empty():
		return ""
	var dest: StringName = GameState.road["dest"]
	encounter = {}
	return travel(dest)


func _on_fight_finished(result: String) -> void:
	var enc: Dictionary = encounter
	encounter = {}
	GameState.road.erase("enc")
	GameState.road.erase("toll")
	var text: String = ""
	match result:
		"venceu":
			text = Encounters.loot(enc)
			GameState.add_fame(2)
			if enc.get("kind") == "bandidos" and Orders.on_bandits_beaten(enc["a"], enc["b"]):
				text += " A ordem de caça está cumprida: falta contar ao sargento."
		"perdeu":
			var w: Wounds = player.fighter.wounds
			while w.bandage():
				pass
			player.recover()
			player.fighter.health = player.fighter.max_health * 0.25
			player.fighter.health_changed.emit(player.fighter.health, player.fighter.max_health)
			text = Encounters.robbed(enc)
		_:
			text = "Você some no mato. Ninguém vem atrás."
	line.emit("", text + " (M: mapa para seguir viagem)", 6.0)


# ---------------------------------------------------------------- quadro de ordens

func _build_board() -> void:
	var g: Node3D = Node3D.new()
	g.name = "QuadroDeOrdens"
	add_child(g)
	aldermarch_board = g
	var p: Vector3 = BOARD_SPOT
	for z: float in [-0.7, 0.7]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var m: BoxMesh = BoxMesh.new()
		m.size = Vector3(0.14, 2.0, 0.14)
		post.mesh = m
		post.material_override = Toon.material(Palette.TIMBER)
		post.position = p + Vector3(0, 1.0, z)
		g.add_child(post)
	var board: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.08, 1.0, 1.6)
	board.mesh = bm
	board.material_override = Toon.material(Palette.WOOD.lightened(0.1))
	board.position = p + Vector3(0, 1.45, 0)
	g.add_child(board)
	var colors: Array[Color] = [Color("#F4E7C9"), Color("#EADBB6"), Color("#F1E2C0")]
	for i: int in 3:
		var paper: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.02, 0.42, 0.34)
		paper.mesh = pm
		paper.material_override = Toon.material(colors[i])
		paper.position = p + Vector3(0.06, 1.5 + (0.08 if i == 1 else -0.04), -0.48 + i * 0.48)
		paper.rotation.x = (i - 1) * 0.08
		g.add_child(paper)
		var seal: MeshInstance3D = MeshInstance3D.new()
		var sm: CylinderMesh = CylinderMesh.new()
		sm.top_radius = 0.035
		sm.bottom_radius = 0.035
		sm.height = 0.02
		seal.mesh = sm
		seal.material_override = Toon.material(Palette.VALDORIA_BLUE)
		seal.position = paper.position + Vector3(0.02, -0.12, 0)
		seal.rotation.z = PI * 0.5
		g.add_child(seal)
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = p + Vector3(0, 1.0, 0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, 2.0, 1.7)
	shape.shape = box
	body.add_child(shape)
	g.add_child(body)


var aldermarch_board: Node3D
