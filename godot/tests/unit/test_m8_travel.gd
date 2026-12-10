extends TestCase
## Testes do M8 (Estrada para o leste): mapa e caminhos, tempo de viagem,
## encontros na estrada, ordens do quadro, cavalo próprio do Yesun, as regiões
## novas, a viagem na cena do jogo e o save.

const MAIN: String = "res://scenes/main.tscn"

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())


func after_each() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	await tree.process_frame
	GameState.set_paused(false)
	GameState.reset()
	tree.paused = false


func _main() -> Node:
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	tree.root.add_child(main)
	_nodes.append(main)
	return main


func _frames(n: int) -> void:
	for i: int in n:
		await tree.physics_frame


func _offer(kind: String) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	return Orders.make(kind, "t_" + kind, rng)


# ---------------------------------------------------------------- mapa

func test_paths_and_distances() -> void:
	var p: Array[StringName] = WorldMap.path(&"aldermarch", &"acampamento")
	check_eq(p, [&"aldermarch", &"vau_cinzento", &"marco_velho", &"acampamento"] as Array[StringName], "caminho até o acampamento")
	check_eq(WorldMap.legs(p).size(), 3, "três trechos")
	check(is_equal_approx(WorldMap.route_km(p), 86.0), "86 km (%.1f)" % WorldMap.route_km(p))
	check(WorldMap.path(&"aldermarch", &"tornemor").is_empty() or not WorldMap.can_enter(&"tornemor"), "Tornemor fechada (cerco)")
	check(not WorldMap.can_enter(&"tornemor"), "não dá para entrar em Tornemor")
	check(not WorldMap.visible_places().has(WorldMap.ROAD), "a estrada não aparece como lugar no mapa")


func test_travel_hours_foot_and_horse() -> void:
	var foot: float = WorldMap.hours(24.0, false)
	var horse: float = WorldMap.hours(24.0, true)
	check(is_equal_approx(foot, 6.0), "24 km a pé: 6 h (%.2f)" % foot)
	check(horse < foot, "a cavalo é mais rápido")
	check(WorldMap.hours(24.0, true, 1.3) < horse, "cavalo ligeiro é mais rápido ainda")
	check(not WorldMap.hours_text(foot).is_empty(), "texto das horas")


func test_armies_move_and_raise_danger() -> void:
	var army: Dictionary = {}
	for a: Dictionary in WorldMap.ARMIES:
		if a["id"] == &"batedores":
			army = a
	check(not army.is_empty(), "batedores de Graumark existem")
	check(WorldMap.army_pos(army, 0.0) != WorldMap.army_pos(army, 1.3), "os batedores andam com o tempo")
	var base: float = WorldMap.leg_danger(&"aldermarch", &"vau_cinzento", 0.0, false)
	check(WorldMap.leg_danger(&"aldermarch", &"vau_cinzento", 0.0, true) > base, "à noite é mais perigoso")
	check(not WorldMap.danger_word(base).is_empty(), "palavra do risco")


# ---------------------------------------------------------------- encontros

func test_encounter_roll_is_deterministic_and_forced() -> void:
	var leg: Dictionary = WorldMap.legs(WorldMap.path(&"vau_cinzento", &"marco_velho"))[0]
	var r1: Dictionary = Encounters.roll(leg, 7.0, false)
	var r2: Dictionary = Encounters.roll(leg, 7.0, false)
	check_eq(r1, r2, "mesmo dia, mesma hora, mesmo trecho: mesmo sorteio")
	var forced: Dictionary = Encounters.roll(leg, 7.0, false, "bandidos")
	check_eq(forced.get("kind"), "bandidos", "ordem de caça força os bandidos")
	check(float(forced["f"]) > 0.0 and float(forced["f"]) < 1.0, "encontro no meio do trecho")
	check(Encounters.chance(0.3, 7.0, true) < Encounters.chance(0.3, 7.0, false), "a cavalo encontra menos")


func test_encounter_choices() -> void:
	GameState.coins = 0
	var enc: Dictionary = Encounters.make("bandidos", &"aldermarch", &"vau_cinzento", 0.5)
	var ch: Array[Dictionary] = Encounters.choices(enc, false)
	check(ch.size() >= 2 and ch.size() <= 4, "de 2 a 4 escolhas")
	for c: Dictionary in ch:
		if c["id"] == "pagar":
			check(not c["ok"], "sem dinheiro não dá para pagar o pedágio")
	var des: Dictionary = Encounters.make("desertores", &"aldermarch", &"vau_cinzento", 0.5)
	for c: Dictionary in Encounters.choices(des, false):
		if c["id"] == "comida":
			check_eq(c["ok"], Encounters.food_uid(GameState.inventory) >= 0, "dar comida só com comida")
	check(Encounters.flee_chance(enc, true, 1.0) > Encounters.flee_chance(enc, false, 1.0), "a cavalo foge melhor")
	check(Encounters.flee_chance(enc, true, 1.3) >= Encounters.flee_chance(enc, true, 0.9), "cavalo rápido foge melhor")


func test_pay_toll_and_give_purse() -> void:
	GameState.coins = 40
	var enc: Dictionary = Encounters.make("bandidos", &"aldermarch", &"vau_cinzento", 0.5)
	check_eq(int(enc["toll"]), 20, "pedágio: metade da bolsa")
	var res: Dictionary = Encounters.resolve(enc, "pagar", false)
	check(res["done"] and not res["fight"], "pagou, segue viagem")
	check_eq(GameState.coins, 20, "pagou 20")
	res = Encounters.resolve(enc, "entregar", false)
	check_eq(GameState.coins, 0, "entregou tudo")
	check(Encounters.resolve(enc, "lutar", false)["fight"], "lutar começa a luta")


func test_loot_and_robbed() -> void:
	GameState.coins = 0
	var enc: Dictionary = Encounters.make("bandidos", &"aldermarch", &"vau_cinzento", 0.5)
	var t: String = Encounters.loot(enc)
	check(GameState.coins > 0, "venceu os bandidos: moedas nos bolsos")
	check(not t.is_empty(), "texto do saque")
	GameState.coins = 30
	GameState.inventory.add(&"espada_curta")
	var t2: String = Encounters.robbed(enc)
	check_eq(GameState.coins, 0, "perdeu: a bolsa some")
	check(t2.contains("acorda"), "acorda na beira da estrada")


# ---------------------------------------------------------------- ordens

func test_orders_board_offers() -> void:
	var o1: Array[Dictionary] = Orders.offers()
	check_eq(o1.size(), 3, "três ordens no quadro")
	var kinds: Array[String] = []
	for o: Dictionary in o1:
		kinds.append(String(o["kind"]))
		check(int(o["deadline"]) > GameState.day, "prazo no futuro")
		check(int(o["reward"]) > 0, "pagamento")
	kinds.sort()
	check_eq(kinds, ["caca", "despacho", "mantimentos"] as Array[String], "um de cada tipo")
	check_eq(Orders.offers(), o1, "mesmo período: mesmas ordens")


func test_order_needs_enlisting_and_limit() -> void:
	check(not Orders.accept_block(_offer("despacho")).is_empty(), "sem alistar não pega ordem")
	GameState.set_flag(&"alistado", true)
	check_eq(Orders.accept(_offer("despacho")), "", "aceita o despacho")
	check_eq(GameState.inventory.count(&"despacho"), 1, "o despacho vai para a mochila")
	check(not GameState.find_quest("t_despacho").is_empty(), "vira ordem no diário")
	check(not Orders.accept_block(_offer("despacho")).is_empty(), "não aceita a mesma duas vezes")
	check_eq(Orders.accept(_offer("mantimentos")), "", "segunda ordem")
	check(not Orders.accept_block(_offer("caca")).is_empty(), "máximo de duas")


func test_deliver_dispatch_pays() -> void:
	GameState.set_flag(&"alistado", true)
	var o: Dictionary = _offer("despacho")
	Orders.accept(o)
	var to: StringName = StringName(String(o["to"]))
	check(Orders.deliverable_at(to).size() == 1, "dá para entregar no destino")
	check(Orders.deliverable_at(&"aldermarch").is_empty(), "não no lugar errado")
	var coins: int = GameState.coins
	var merit: int = GameState.merit
	check(not Orders.deliver(String(o["id"])).is_empty(), "entregou")
	check_eq(GameState.coins, coins + int(o["reward"]), "pagamento")
	check_eq(GameState.merit, merit + 1, "+1 mérito")
	check_eq(GameState.inventory.count(&"despacho"), 0, "o despacho saiu da mochila")
	check(Orders.active().is_empty(), "sem ordens ativas")


func test_supplies_order_counts_food() -> void:
	GameState.set_flag(&"alistado", true)
	var o: Dictionary = _offer("mantimentos")
	Orders.accept(o)
	var item: StringName = StringName(String(o["item"]))
	var to: StringName = StringName(String(o["to"]))
	check(Orders.deliverable_at(to).is_empty(), "sem a comida não entrega")
	check(not Orders.missing_text(o).is_empty(), "diz o que falta")
	for i: int in int(o["qty"]):
		GameState.inventory.add(item)
	check_eq(Orders.deliverable_at(to).size(), 1, "com a comida, entrega")
	Orders.deliver(String(o["id"]))
	check_eq(GameState.inventory.count(item), 0, "a comida foi entregue")


func test_hunt_order_and_deadline() -> void:
	GameState.set_flag(&"alistado", true)
	var o: Dictionary = _offer("caca")
	Orders.accept(o)
	var a: StringName = StringName(String(o["a"]))
	var b: StringName = StringName(String(o["b"]))
	check(not Orders.hunt_on_leg(b, a).is_empty(), "a caça vale nos dois sentidos")
	check(Orders.on_bandits_beaten(a, b), "venceu os bandidos do trecho")
	check_eq(Orders.deliverable_at(&"aldermarch").size(), 1, "falta contar ao sargento")
	var d: Dictionary = _offer("despacho")
	Orders.accept(d)
	var merit: int = GameState.merit
	GameState.day = int(d["deadline"]) + 1
	var failed: int = Orders.on_new_day()
	check(failed >= 1, "prazo vencido: ordem perdida")
	check(GameState.merit < merit, "custa mérito")
	check_eq(GameState.inventory.count(&"despacho"), 0, "o despacho some")


func test_absence_without_order_costs_merit() -> void:
	GameState.set_flag(&"alistado", true)
	GameState.region = &"marco_velho"
	var merit: int = GameState.merit
	for i: int in 3:
		GameState._check_absence()
	check(GameState.merit < merit, "dias longe sem ordem custam mérito")
	GameState.merit = merit
	GameState.away_days = 0
	Orders.accept(_offer("despacho"))
	for i: int in 3:
		GameState._check_absence()
	check_eq(GameState.merit, merit, "com ordem, pode ficar longe")


# ---------------------------------------------------------------- cavalo próprio

func test_horse_market_buy_trade_sell() -> void:
	var offers: Array[Dictionary] = HorseMarket.offers()
	check_eq(offers.size(), 4, "quatro cavalos na semana")
	var cheap: Dictionary = offers[0]
	GameState.coins = 0
	check(not HorseMarket.buy_block(cheap).is_empty(), "sem dinheiro não compra")
	GameState.coins = 1000
	check_eq(HorseMarket.buy(cheap), "", "comprou o pangaré")
	check_eq(GameState.coins, 1000 - HorseMarket.price(cheap), "pagou o preço")
	check(HorseMarket.is_sold(cheap), "saiu do curral")
	check_eq(String(GameState.own_horse["name"]), String(cheap["name"]), "o cavalo é seu")
	var trade: int = HorseMarket.trade_in_value()
	check(trade > 0 and trade < HorseMarket.price(cheap), "a troca vale menos que o preço")
	var coins: int = GameState.coins
	check_eq(HorseMarket.buy(offers[1]), "", "troca pelo rocim")
	check_eq(GameState.coins, coins - HorseMarket.price(offers[1]) + trade, "a troca abate o preço")
	var v: int = HorseMarket.sell()
	check(v > 0 and GameState.own_horse.is_empty(), "vendeu o cavalo")
	check(HorseMarket.offers()[3]["base"] > 3000, "o corcel é caro (sonho de cavaleiro)")


func test_horse_dress_speed() -> void:
	var h: Horse = Horse.new()
	var offer: Dictionary = HorseMarket.offers()[2]
	HorseMarket.dress(h, offer)
	check_eq(h.horse_name, String(offer["name"]), "nome")
	check(is_equal_approx(h.speed_mult, float(offer["speed"])), "velocidade da raça")
	h.free()


# ---------------------------------------------------------------- regiões e viagem

func test_regions_build_with_people() -> void:
	for id: StringName in [&"vau_cinzento", &"marco_velho", &"acampamento", &"estrada"]:
		var r: RegionStage = RegionStage.new()
		r.place_id = id
		r.position = WorldMap.origin(id)
		tree.root.add_child(r)
		_nodes.append(r)
		check(r.get_child_count() > 3, "%s tem coisa" % id)
		if id != &"estrada":
			check(r.talkers.size() >= 1, "%s tem gente para conversar" % id)


func test_travel_in_main_scene() -> void:
	var main: Node = _main()
	await _frames(3)
	var j: Journey = main.get_node("Journey")
	check_eq(GameState.region, &"aldermarch", "começa em Aldermarch")
	var day: int = GameState.day
	var minute: float = GameState.minute
	GameState.world_seed = 12345
	var why: String = j.travel(&"vau_cinzento")
	check_eq(why, "", "partiu")
	await _frames(2)
	check(GameState.region == &"vau_cinzento" or GameState.region == WorldMap.ROAD, "chegou ou parou na estrada")
	check(GameState.day > day or GameState.minute > minute, "o tempo passou")
	if GameState.region == WorldMap.ROAD:
		check(j.is_busy(), "encontro esperando decisão")
		check(not GameState.road.is_empty(), "sabe em que trecho está")
	else:
		check(j.region != null and j.region.place_id == &"vau_cinzento", "o Vau Cinzento foi montado")
		var village: Node3D = main.get_node("VillageStage")
		var any_hidden: bool = false
		for c: Node in village.get_children():
			if c is Node3D and not (c as Node3D).visible:
				any_hidden = true
		check(any_hidden, "Aldermarch some quando se está longe")
		check_eq(j.travel_block(&"vau_cinzento"), "Você já está aqui.", "não viaja para onde já está")


func test_road_fight_win() -> void:
	var main: Node = _main()
	await _frames(3)
	var j: Journey = main.get_node("Journey")
	GameState.road = {"a": &"aldermarch", "b": &"vau_cinzento", "f": 0.5, "dest": &"vau_cinzento"}
	j.enter_region(WorldMap.ROAD)
	var enc: Dictionary = Encounters.make("bandidos", &"aldermarch", &"vau_cinzento", 0.5)
	j._start_encounter(enc)
	await _frames(1)
	check(GameState.paused, "o encontro pausa e espera a decisão")
	main._on_encounter_choice("lutar")
	await _frames(2)
	check(not GameState.paused, "escolheu lutar: o jogo volta a andar")
	check(j.fight.is_busy(), "a luta começou")
	var coins: int = GameState.coins
	j.fight.finish("venceu")
	j.fight._timer = RoadFight.OUTRO_TIME
	await _frames(2)
	check(GameState.coins > coins, "o saque entra")
	check(not j.choosing, "sem encontro pendente")
	check_eq(j.travel_block(&"vau_cinzento"), "", "pode seguir viagem")


func test_own_horse_travels_along() -> void:
	GameState.own_horse = HorseMarket.offers()[1].duplicate(true)
	var main: Node = _main()
	await _frames(3)
	var j: Journey = main.get_node("Journey")
	check(j.horse != null, "o cavalo aparece amarrado em Aldermarch")
	var player: Player = main.get_node("Player")
	player.global_position = j.horse.global_position + Vector3(1.0, 0.1, 0.0)
	await _frames(2)
	check(j.interact(), "E perto do cavalo monta")
	check(player.is_mounted(), "montado")
	var h: Dictionary = j.trip_hours(&"marco_velho")
	check(h["horse"] < h["foot"], "no mapa a viagem a cavalo é mais curta")


func test_map_screen_opens() -> void:
	var main: Node = _main()
	await _frames(3)
	main.set_map_open(true)
	await _frames(1)
	var map: TravelMapScreen = main._map
	check(map.visible, "o mapa abre")
	check(GameState.paused, "o mapa pausa o jogo")
	map.select(&"marco_velho")
	main.set_map_open(false)
	await _frames(1)
	check(not map.visible, "e fecha")


func test_save_in_encounter_reopens_it() -> void:
	var main: Node = _main()
	await _frames(3)
	var j: Journey = main.get_node("Journey")
	GameState.road = {"a": &"vau_cinzento", "b": &"marco_velho", "f": 0.5, "dest": &"marco_velho"}
	j.enter_region(WorldMap.ROAD)
	GameState.coins = 40
	j._start_encounter(Encounters.make("desertores", &"vau_cinzento", &"marco_velho", 0.5))
	GameState.coins = 4
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(d, sheet)
	check_eq(GameState.road.get("enc"), "desertores", "o save lembra do encontro sem decisão")
	j.choosing = false
	j.resume_encounter()
	check(j.choosing and j.encounter.get("kind") == "desertores", "ao carregar, volta para a mesma decisão")
	check_eq(int(j.encounter["toll"]), 20, "com o mesmo pedágio de antes")


func test_mounted_road_fight_and_fall_after_win() -> void:
	GameState.own_horse = HorseMarket.offers()[1].duplicate(true)
	var main: Node = _main()
	await _frames(3)
	var j: Journey = main.get_node("Journey")
	var player: Player = main.get_node("Player")
	GameState.road = {"a": &"aldermarch", "b": &"vau_cinzento", "f": 0.5, "dest": &"vau_cinzento"}
	j.enter_region(WorldMap.ROAD)
	j._start_encounter(Encounters.make("bandidos", &"aldermarch", &"vau_cinzento", 0.5))
	await _frames(1)
	main._on_encounter_choice("lutar")
	await _frames(2)
	check(player.is_mounted(), "com cavalo próprio, a luta da estrada começa montado")
	j.fight.finish("venceu")
	player.fighter.state = Fighter.State.DOWN
	await _frames(2)
	check_eq(j.fight.result, "perdeu", "caiu depois de vencer: conta como derrota")


func test_departure_counts_as_away_and_hunts_complete_together() -> void:
	GameState.set_flag(&"alistado", true)
	var main: Node = _main()
	await _frames(3)
	var j: Journey = main.get_node("Journey")
	GameState.minute = 23.5 * 60.0
	GameState.world_seed = 3
	j.travel(&"vau_cinzento")
	check(GameState.away_days >= 1, "passar a meia-noite viajando já conta como fora (%d)" % GameState.away_days)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var h1: Dictionary = Orders.make("caca", "h1", rng)
	var h2: Dictionary = h1.duplicate(true)
	h2["id"] = "h2"
	h1["state"] = "ativa"
	h2["state"] = "ativa"
	GameState.orders.append(h1)
	GameState.orders.append(h2)
	check(Orders.on_bandits_beaten(StringName(String(h1["a"])), StringName(String(h1["b"]))), "venceu")
	check(h1["stage"] == "vencido" and h2["stage"] == "vencido", "todas as caças do trecho ficam cumpridas")


func test_expired_dispatch_keeps_other_letter() -> void:
	GameState.set_flag(&"alistado", true)
	var a: Dictionary = _offer("despacho")
	Orders.accept(a)
	GameState.inventory.consume(&"despacho")  # largou a carta da A
	var b: Dictionary = _offer("despacho")
	b["id"] = "t_despacho_b"
	b["deadline"] = int(a["deadline"]) + 5
	Orders.accept(b)
	check(Orders.deliver(String(a["id"])).is_empty(), "sem a própria carta, a ordem A não é entregue")
	check_eq(GameState.inventory.count(&"despacho"), 1, "e a carta da B continua na mochila")
	GameState.day = int(a["deadline"]) + 1
	Orders.on_new_day()
	check_eq(GameState.inventory.count(&"despacho"), 1, "a carta da outra ordem fica")
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(d, sheet)
	check(Orders.letter_uid(String(b["id"])) >= 0, "a carta continua sendo da ordem B depois do save")
	check(not Orders.deliver(String(b["id"])).is_empty(), "a ordem B é entregue com a carta dela")
	var bad: Array[Dictionary] = Orders.read_save([{"id": "x", "kind": "mantimentos", "item": 42, "qty": 3, "to": "acampamento"}])
	check(bad.is_empty(), "ordem de mantimentos com item que não existe é descartada")


# ---------------------------------------------------------------- save

func test_save_roundtrip_m8() -> void:
	GameState.set_flag(&"alistado", true)
	Orders.accept(_offer("despacho"))
	GameState.own_horse = HorseMarket.offers()[2].duplicate(true)
	GameState.region = WorldMap.ROAD
	GameState.road = {"a": &"vau_cinzento", "b": &"marco_velho", "f": 0.4, "dest": &"marco_velho"}
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(d, sheet)
	check_eq(GameState.region, WorldMap.ROAD, "região salva")
	check_eq(GameState.road.get("b"), &"marco_velho", "trecho salvo")
	check_eq(Orders.active().size(), 1, "ordem salva")
	check_eq(String(GameState.own_horse.get("breed")), "palafrem", "cavalo salvo")


func test_old_save_still_loads() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	for k: String in ["region", "road", "orders", "own_horse", "away_days"]:
		d.erase(k)
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(d, sheet)
	check_eq(GameState.region, &"aldermarch", "save antigo começa em Aldermarch")
	check(GameState.orders.is_empty() and GameState.own_horse.is_empty(), "sem ordens nem cavalo")
