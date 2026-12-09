extends TestCase
## Testes do M6 (Mundo vivo): relógio e estações, clima, soldo, facções e
## reputação, mercado com oferta e procura, crimes com testemunhas, a banca da
## Gunilde, esperar e dormir, e o save com tudo isso.

const MAIN: String = "res://scenes/main.tscn"

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())
	GameState.world_seed = 1187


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


# ---------------------------------------------------------------- calendário

func test_calendar_seasons_and_years() -> void:
	check_eq(Calendar.season(1), &"outono", "o jogo começa no outono:")
	check_eq(Calendar.season(Calendar.DAYS_PER_SEASON), &"outono", "último dia do outono:")
	check_eq(Calendar.season(Calendar.DAYS_PER_SEASON + 1), &"inverno", "depois vem o inverno:")
	check_eq(Calendar.season(Calendar.DAYS_PER_SEASON * 2 + 1), &"primavera", "e a primavera:")
	check_eq(Calendar.years_passed(Calendar.DAYS_PER_SEASON * 2), 0, "o ano não vira no inverno:")
	check_eq(Calendar.years_passed(Calendar.DAYS_PER_SEASON * 2 + 1), 1, "vira na primavera:")
	check_eq(Calendar.day_of_season(Calendar.DAYS_PER_SEASON + 3), 3, "dia dentro da estação:")
	check_eq(Calendar.clock_text(14 * 60 + 5), "14h05", "relógio:")
	check(Calendar.daylight(13 * 60, 1) > 0.99, "meio-dia é claro")
	check(Calendar.daylight(2 * 60, 1) < 0.01, "madrugada é escura")
	check(Calendar.is_night(23 * 60, 1), "23h é noite")
	check(not Calendar.is_night(10 * 60, 1), "10h é dia")
	var winter: int = Calendar.DAYS_PER_SEASON + 1
	check(Calendar.daylight(7 * 60 + 15, winter) < Calendar.daylight(7 * 60 + 15, 1), "no inverno o dia nasce mais tarde")
	check_eq(Calendar.minutes_until(23 * 60, 60), 120.0, "até 1h da manhã:")


func test_time_passes_days_and_seasons() -> void:
	var hours: Array[int] = []
	var days: Array[int] = []
	var seasons: Array[StringName] = []
	var on_hour: Callable = func(h: int) -> void: hours.append(h)
	var on_day: Callable = func(d: int) -> void: days.append(d)
	var on_season: Callable = func(s: StringName) -> void: seasons.append(s)
	EventBus.hour_passed.connect(on_hour)
	EventBus.day_started.connect(on_day)
	EventBus.season_changed.connect(on_season)
	check_eq(GameState.minute, Calendar.START_MINUTE, "começa às 8h:")
	GameState.advance_minutes(150.0)
	check_eq(hours, [9, 10] as Array[int], "duas horas cheias:")
	check_eq(Calendar.clock_text(GameState.minute), "10h30", "relógio depois de 2h30:")
	GameState.advance_to(0.0)
	check_eq(GameState.day, 2, "meia-noite vira o dia:")
	check_eq(days, [2] as Array[int], "aviso de dia novo:")
	GameState.advance_minutes(Calendar.MINUTES_PER_DAY * Calendar.DAYS_PER_SEASON)
	check_eq(GameState.season(), &"inverno", "doze dias depois é inverno:")
	check_eq(seasons, [&"inverno"] as Array[StringName], "aviso de estação:")
	EventBus.hour_passed.disconnect(on_hour)
	EventBus.day_started.disconnect(on_day)
	EventBus.season_changed.disconnect(on_season)


func test_weather_is_fixed_by_seed_and_fits_the_season() -> void:
	check_eq(Weather.at(42, 1, 9 * 60), &"limpo", "chegada ao pátio com sol:")
	var autumn: Dictionary = {}
	var spring_snow: bool = false
	var winter_snow: bool = false
	var fog_afternoon: bool = false
	for d: int in range(2, 13):
		for b: int in 6:
			var w: StringName = Weather.at(42, d, b * 240.0 + 10.0)
			autumn[w] = true
			check_eq(Weather.at(42, d, b * 240.0 + 10.0), w, "mesmo dia e hora, mesmo clima:")
			if b >= 3 and w == &"neblina":
				fog_afternoon = true
	for d: int in range(13, 25):
		for b: int in 6:
			if Weather.at(42, d, b * 240.0) == &"neve":
				winter_snow = true
	for d: int in range(25, 37):
		for b: int in 6:
			if Weather.at(42, d, b * 240.0) == &"neve":
				spring_snow = true
	check(autumn.has(&"chuva"), "outono tem chuva")
	check(not autumn.has(&"neve"), "outono sem neve")
	check(winter_snow, "inverno tem neve")
	check(not spring_snow, "primavera sem neve")
	check(not fog_afternoon, "neblina só de madrugada e de manhã")
	check(Weather.sight(&"limpo", 0.0) < Weather.sight(&"limpo", 1.0) * 0.5, "de noite se vê bem menos")
	check(Weather.sight(&"neblina", 1.0) < Weather.sight(&"limpo", 1.0), "neblina esconde")


func test_soldo_is_paid_and_sometimes_late() -> void:
	GameState.coins = 0
	GameState.advance_to(0.0)
	check_eq(GameState.coins, 0, "sem alistar, sem soldo:")
	GameState.set_flag(&"alistado", true)
	var paid: int = 0
	var late: int = 0
	for i: int in 20:
		var before: int = GameState.coins
		var owed: int = GameState.soldo_owed
		GameState.advance_minutes(Calendar.MINUTES_PER_DAY)
		if GameState.coins > before:
			paid += 1
			check_eq(GameState.coins - before, Ranks.soldo(0) + owed, "atrasado vem junto:")
		else:
			late += 1
	check(paid > 0 and late > 0, "pagam quase sempre, às vezes atrasa (pagos %d, atrasos %d)" % [paid, late])
	check_eq(GameState.coins + GameState.soldo_owed, (paid + late) * Ranks.soldo(0), "nada some:")


# ---------------------------------------------------------------- facções

func test_factions_words_not_numbers() -> void:
	check_eq(Factions.get_rep(&"graumark"), -30, "Graumark começa malvista:")
	check_eq(Factions.get_rep(&"companhia"), 0, "a Companhia não te conhece:")
	check_eq(Factions.opinion(&"companhia"), "não te conhecem", "em palavras:")
	Factions.change(&"companhia", 30)
	check_eq(Factions.opinion(&"companhia"), "te respeitam", "subiu:")
	check_eq(Factions.change(&"companhia", 500), 100, "limite de +100:")
	check_eq(Factions.change(&"povo", -500), -100, "limite de −100:")
	check(Factions.price_mult(&"povo") > 1.2, "odiado paga mais")
	Factions.change(&"povo", 200)
	check(Factions.price_mult(&"povo") < 1.0, "honrado paga menos")
	var heard: Array = []
	var cb: Callable = func(f: StringName, t: int) -> void: heard.append([f, t])
	EventBus.reputation_tier_changed.connect(cb)
	Factions.change(&"clero", 10)
	EventBus.reputation_tier_changed.disconnect(cb)
	check_eq(heard.size(), 1, "mudou de degrau, avisa:")


func test_graumark_origin_hurts_with_the_people() -> void:
	var s: CharacterSheet = CharacterOptions.murilo()
	s.kingdom = &"graumark"
	GameState.start_new_game(s)
	check(Factions.get_rep(&"povo") < 0, "o povo desconfia de quem veio de Graumark")
	check(Factions.get_rep(&"valdoria") <= -40, "a Coroa também")


func test_dialogue_rep_effect_and_condition() -> void:
	var e: Dictionary = {"tipo": "rep", "alvo": "povo", "valor": 12}
	var icon: Dictionary = DialogueEffects.icon_for(e)
	check_eq(icon["kind"], "brasao", "ícone de brasão:")
	check(String(icon["tip"]).contains("povo de Aldermarch"), "dica com o nome da facção")
	check(not DialogueCond.test("rep:povo>=10"), "começa sem a confiança do povo")
	check_eq(DialogueCond.lock_reason("rep:povo>=10"), "Exige a confiança de o povo de Aldermarch", "motivo do cadeado:")
	DialogueEffects.apply(e)
	check(DialogueCond.test("rep:povo>=10"), "agora tem")
	GameState.minute = 23.0 * 60.0
	check(DialogueCond.test("noite"), "condição de noite")
	check(not DialogueCond.test("aberto:gunilde"), "banca fechada de noite")


# ---------------------------------------------------------------- economia

func test_prices_follow_stock_season_and_skill() -> void:
	var base: int = Market.buy_price(&"gunilde", &"capa_la")
	check(base >= 20 and base <= 30, "capa perto do valor (%d)" % base)
	var inv: Inventory = GameState.inventory
	GameState.coins = 1000
	var bread_before: int = Market.buy_price(&"gunilde", &"carne_seca")
	for i: int in 5:
		check_eq(Market.buy(&"gunilde", &"carne_seca", inv), "", "compra %d:" % i)
	check(Market.buy_price(&"gunilde", &"carne_seca") > bread_before, "acabando, encarece")
	check_eq(Market.stock(&"gunilde", &"carne_seca"), 1, "estoque baixou:")
	Market.restock_all()
	check(Market.stock(&"gunilde", &"carne_seca") > 1, "um dia depois tem mais")
	# Estação: comida mais cara no inverno.
	var autumn: int = Market.rumor_price(&"aldermarch", &"carne_seca")
	GameState.day = Calendar.DAYS_PER_SEASON + 1
	var winter: int = Market.rumor_price(&"aldermarch", &"carne_seca")
	check(winter > autumn, "inverno: %d > outono: %d" % [winter, autumn])
	check(Market.rumor_price(&"tornemor", &"pao") >= 3, "em Tornemor cercada o pão vale 3")
	GameState.day = 1
	# Comércio barateia.
	GameState.market.clear()
	var normal: int = Market.buy_price(&"gunilde", &"escudo_redondo")
	GameState.skills[&"comercio"] = 100
	check(Market.buy_price(&"gunilde", &"escudo_redondo") < normal, "Comércio 100 paga menos")


func test_selling_needs_her_money() -> void:
	var inv: Inventory = GameState.inventory
	var sword: int = inv.add(&"espada_curta")
	var e: Dictionary = inv.get_entry(sword)
	var price: int = Market.sell_price(&"gunilde", e)
	check(price > 0, "ela compra a espada (%d)" % price)
	check(price < ItemCatalog.get_item(&"espada_curta").value, "pagando menos que o valor")
	var st: Dictionary = Market.state(&"gunilde")
	st["cash"] = price - 1
	check_eq(Market.sell(&"gunilde", sword, inv), "Ela não tem dinheiro para isso.", "sem dinheiro, não compra:")
	st["cash"] = 500
	var coins: int = GameState.coins
	check_eq(Market.sell(&"gunilde", sword, inv), "", "vendeu:")
	check_eq(GameState.coins, coins + price, "recebeu:")
	check_eq(Market.cash(&"gunilde"), 500 - price, "saiu da bolsa dela:")
	check(inv.get_entry(sword).is_empty(), "a espada saiu da mochila")
	var worn: int = inv.add(&"espada_curta", 1, 0.5)
	check(Market.sell_price(&"gunilde", inv.get_entry(worn)) < price, "gasta vale menos")
	inv.equip(worn)
	check_eq(Market.sell(&"gunilde", worn, inv), "Tire antes de vender.", "vestido não vende:")


func test_food_restores_stamina() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	player.fighter.stamina = 10.0
	var uid: int = player.inventory.add(&"carne_seca")
	check(player.eat(uid), "comeu")
	check(player.fighter.stamina >= 44.0, "fôlego voltou (%.0f)" % player.fighter.stamina)
	check_eq(player.inventory.count(&"carne_seca"), 0, "gastou a carne:")
	check(not player.eat(player.inventory.equipped_entry(&"arma").get("uid", -1)), "espada não se come")


# ---------------------------------------------------------------- crimes

func test_witness_geometry() -> void:
	var at: Vector3 = Vector3.ZERO
	var fwd: Vector3 = Vector3(0, 0, 1)
	check(Crime.sees(at, fwd, Vector3(0, 0, 8), 15.0, false), "vê na frente")
	check(not Crime.sees(at, fwd, Vector3(0, 0, -8), 15.0, false), "não vê atrás")
	check(Crime.sees(at, fwd, Vector3(0, 0, -1.2), 15.0, false), "colado, ouve")
	check(not Crime.sees(at, fwd, Vector3(0, 0, -1.2), 15.0, true), "colado e agachado, não")
	check(not Crime.sees(at, fwd, Vector3(0, 0, 20), 15.0, false), "longe demais")
	var day: float = Crime.sight_range(Weather.sight(&"limpo", 1.0), false, 0)
	var night: float = Crime.sight_range(Weather.sight(&"limpo", 0.0), false, 0)
	var crouch: float = Crime.sight_range(Weather.sight(&"limpo", 1.0), true, 50)
	check(night < day * 0.5, "de noite a vista cai")
	check(crouch < day * 0.6, "agachado e com Furtividade, também")


func test_punishment_fine_or_lashes() -> void:
	GameState.coins = 50
	var r: Dictionary = Crime.punish(["orrin"] as Array[String], 3, null)
	check_eq(r["fine"], Crime.fine_for(3), "multa paga:")
	check_eq(GameState.coins, 50 - Crime.fine_for(3), "saiu da bolsa:")
	check(not r["lashed"], "sem chibata")
	check(GameState.remembers(&"orrin", "crime"), "o guarda lembra")
	check(Factions.get_rep(&"povo") < 0, "o povo sabe")
	GameState.coins = 2
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var hp: float = player.fighter.health
	var r2: Dictionary = Crime.punish(["gunilde"] as Array[String], 3, player.fighter)
	check(r2["lashed"], "sem dinheiro: chibata")
	check(player.fighter.health < hp * 0.6, "a chibata dói")
	check(player.fighter.wounds.list.size() >= 1, "deixa vergão")
	check_eq(GameState.coins, 2, "não tira o que não tem:")


func test_stealing_in_daylight_with_the_guard_looking() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var life: CampLife = main.get_node("CampLife")
	var player: Player = main.get_node("Player")
	GameState.minute = 11.0 * 60.0
	player.global_position = CampLife.CRATES_SPOT + Vector3(-0.6, 0.1, -0.9)
	# O Orrin vira de frente para os caixotes.
	var to: Vector3 = CampLife.CRATES_SPOT - life.orrin.global_position
	life.orrin.rotation.y = atan2(to.x, to.z)
	life.set(&"_orrin_yaw", life.orrin.rotation.y)
	life.set(&"_look_timer", 100.0)
	await tree.physics_frame
	check(life.prompt_text().contains("Guarda Orrin vendo"), "o aviso diz quem está vendo: %s" % life.prompt_text())
	GameState.coins = 100
	var res: Dictionary = life.steal()
	check(res["caught"], "pego")
	check(GameState.coins < 100, "pagou multa")
	check(GameState.remembers(&"orrin", "crime"), "o Orrin lembra")
	check_eq(GameState.get_flag(&"pego_roubando", 0), 1, "contou:")


func test_stealing_at_night_unseen() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var life: CampLife = main.get_node("CampLife")
	var player: Player = main.get_node("Player")
	GameState.minute = 23.0 * 60.0
	await tree.physics_frame
	check(not life.gunilde.visible, "de noite a Gunilde está na carroça")
	# O guarda olha para o outro lado.
	var away: Vector3 = life.orrin.global_position - CampLife.CRATES_SPOT
	life.orrin.rotation.y = atan2(away.x, away.z)
	life.set(&"_orrin_yaw", life.orrin.rotation.y)
	life.set(&"_look_timer", 100.0)
	player.set_crouching(true)
	player.global_position = CampLife.CRATES_SPOT + Vector3(-0.6, 0.1, -0.9)
	await tree.physics_frame
	check(life.theft_witnesses().is_empty(), "ninguém vendo: %s" % [life.theft_witnesses()])
	var food: int = 0
	for id: StringName in [&"pao", &"carne_seca", &"cerveja", &"ataduras"]:
		food += player.inventory.count(id)
	var res: Dictionary = life.steal()
	check(not res["caught"], "não foi pego")
	var after: int = 0
	for id: StringName in [&"pao", &"carne_seca", &"cerveja", &"ataduras"]:
		after += player.inventory.count(id)
	check_eq(after, food + 1, "levou uma coisa:")
	GameState.advance_to(9.0 * 60.0)
	check(GameState.get_flag(&"furtou_gunilde", false), "de manhã ela deu falta")


# ---------------------------------------------------------------- banca, esperar e dormir

func test_gunilde_opens_her_stall() -> void:
	var main: Node = _main()
	await tree.physics_frame
	GameState.minute = 10.0 * 60.0
	check(main.call("open_dialogue", "gunilde"), "conversa com a Gunilde")
	var box: DialogueBox = main.get(&"_dialogue")
	check_eq(box.find_children("Fala*", "Button", true, false).size(), 4, "4 falas:")
	box.pick(0)
	var shop: ShopScreen = main.get(&"_shop")
	check(shop.visible, "a banca abriu")
	check(tree.paused, "o jogo para na banca")
	GameState.coins = 20
	var buttons: Array = shop.find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text == "Comprar" and not b.disabled)
	check(buttons.size() >= 3, "dá para comprar coisas")
	(buttons[0] as Button).pressed.emit()
	check(GameState.coins < 20, "pagou")
	main.call("set_shop_open", false)
	check(not tree.paused, "fechou")
	GameState.minute = 23.0 * 60.0
	main.call("open_dialogue", "gunilde")
	check(box.runner.text().contains("Fechado"), "de noite: fechado")
	box.pick(3)


func test_wait_passes_time_and_heals() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	player.fighter.health = player.fighter.max_health * 0.5
	var day: int = GameState.day
	check_eq(main.call("pass_time", 240.0), "", "esperou")
	check_eq(Calendar.clock_text(GameState.minute), "12h00", "4 horas depois:")
	check(player.fighter.health > player.fighter.max_health * 0.9, "descansar cura arranhão")
	player.fighter.wounds.add({"kind": &"corte", "part": &"braco", "grave": false, "bleed": 2.0,
		"bandaged": false, "treated": false, "infection": 0.0, "heal": 0.0})
	check(String(main.call("pass_time", 60.0)).contains("sangrando"), "sangrando não dá")
	check_eq(GameState.day, day, "mesmo dia:")


func test_sleeping_in_the_cold_rain() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	check_eq(main.call("sleep", "relento"), "cedo", "de manhã não dorme:")
	# Achar uma noite de inverno com neve ou chuva.
	GameState.day = Calendar.DAYS_PER_SEASON + 2
	var found: bool = false
	for seed: int in 400:
		GameState.world_seed = seed
		var w: StringName = Weather.at(seed, GameState.day, 21.0 * 60.0)
		if Weather.is_wet(w) and Weather.at(seed, GameState.day, 20.0 * 60.0) == w:
			found = true
			break
	check(found, "achou uma noite molhada")
	GameState.minute = 21.0 * 60.0
	check_eq(main.call("sleep", "relento"), "relento", "dormiu")
	check(GameState.minute > 7.0 * 60.0 and GameState.minute < 9.5 * 60.0, "acorda de manhã")
	check(player.fighter.health <= player.fighter.max_health * 0.7 + 0.01, "acorda moído de frio")
	# Com capa de lã, não.
	GameState.minute = 21.0 * 60.0
	GameState.day = Calendar.DAYS_PER_SEASON + 2
	player.inventory.add(&"capa_la")
	player.fighter.health = player.fighter.max_health
	main.call("sleep", "relento")
	check(player.fighter.health > player.fighter.max_health * 0.9, "a capa segura o frio")


func test_bed_and_weekly_tax() -> void:
	check(not GameState.has_bed(), "sem pagar, sem cama")
	GameState.remember(&"tibald", "pagou")
	check(GameState.has_bed(), "pagou, tem cama")
	GameState.coins = 10
	GameState.advance_to(0.0)
	GameState.advance_minutes(Calendar.MINUTES_PER_DAY * 7)
	check(GameState.coins <= 8, "o Tibald cobrou a semana")
	GameState.coins = 0
	GameState.advance_minutes(Calendar.MINUTES_PER_DAY * 7)
	check(not GameState.has_bed(), "sem os dois cobres, sem cama")
	GameState.set_flag(&"tibald_punido", true)
	check(GameState.has_bed(), "Tibald punido: a cama é sua")


func test_night_lights_and_dark_sky() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var dn: DayNight = main.get_node("DayNight")
	GameState.minute = 12.0 * 60.0
	dn.snap()
	check(dn.sun.visible, "sol de dia")
	var lights: Array[Node] = tree.get_nodes_in_group(DayNight.NIGHT_LIGHTS)
	check(lights.size() >= 4, "lanternas, tocha e fogueira (%d)" % lights.size())
	var lit_day: int = lights.filter(func(n: Node) -> bool: return (n as OmniLight3D).visible).size()
	GameState.minute = 23.0 * 60.0
	dn.snap()
	check(not dn.sun.visible, "sem sol de noite")
	check(dn.moon.visible, "lua de noite")
	var lit_night: int = lights.filter(func(n: Node) -> bool: return (n as OmniLight3D).visible).size()
	check(lit_night > lit_day, "de noite acendem (%d > %d)" % [lit_night, lit_day])
	check(dn.env.ambient_light_energy < 0.45, "noite escura")
	GameState.day = Calendar.DAYS_PER_SEASON + 6
	dn.snap()
	check(dn.snow_cover > 0.2, "inverno com neve no chão")


func test_hud_shows_the_clock() -> void:
	var main: Node = _main()
	await tree.process_frame
	await tree.process_frame
	var clock: Label = main.find_child("Clock", true, false)
	check(clock != null and clock.text.begins_with("Dia 1 · Outono · 8h"), "relógio na tela: %s" % (clock.text if clock else "?"))


# ---------------------------------------------------------------- save

func test_world_survives_save() -> void:
	GameState.minute = 19.0 * 60.0 + 15.0
	GameState.day = 5
	GameState.world_seed = 777
	GameState.soldo_owed = 4
	Market.state(&"gunilde")["stock"]["pao"] = 2
	Factions.change(&"companhia", 20)
	var data: Dictionary = GameState.to_dict()
	var sheet: CharacterSheet = GameState.sheet
	GameState.from_dict(JSON.parse_string(JSON.stringify(data)), sheet)
	check_eq(Calendar.clock_text(GameState.minute), "19h15", "hora:")
	check_eq(GameState.world_seed, 777, "semente:")
	check_eq(GameState.soldo_owed, 4, "soldo devido:")
	check_eq(Market.stock(&"gunilde", &"pao"), 2, "estoque:")
	check_eq(Factions.get_rep(&"companhia"), 20, "reputação:")


func test_old_save_gets_factions_and_time() -> void:
	var data: Dictionary = GameState.to_dict()
	for k: String in ["minute", "world_seed", "market", "soldo_owed"]:
		data.erase(k)
	data["reputation"] = {"valdoria": 3, "clero": 5}
	GameState.from_dict(data, GameState.sheet)
	check_eq(GameState.minute, Calendar.START_MINUTE, "hora padrão:")
	check_eq(Factions.get_rep(&"valdoria"), 3, "mantém o que tinha:")
	check_eq(Factions.get_rep(&"graumark"), -30, "ganha as facções novas:")
	check_eq(Market.stock(&"gunilde", &"pao"), 14, "banca cheia:")
