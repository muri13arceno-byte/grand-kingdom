extends TestCase
## Testes do M4: inventário, peso, desgaste e conserto, escudo, feridas
## (sangramento, ossos, infecção, cicatrizes), curandeira, armeiro, save e a
## briga das levas.

const D := CombatRules.Dir
const T := CombatRules.DmgType
const TRAINING: WeaponData = preload("res://data/weapons/espada_treino.tres")
const IRON: WeaponData = preload("res://data/weapons/espada_curta.tres")
const PLAYER: String = "res://scenes/player/player.tscn"
## Saves de teste ficam numa pasta própria, para não apagar os do jogador.
const TEST_DIR: String = "user://test_saves_m4"

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())


func after_each() -> void:
	Engine.time_scale = 1.0
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	GameState.reset()
	if SaveSystem.base_dir == TEST_DIR:
		var dir: DirAccess = DirAccess.open(TEST_DIR)
		if dir != null:
			for f: String in dir.get_files():
				dir.remove(f)
		SaveSystem.base_dir = "user://saves"
		SaveSystem.current_slot = ""
	await tree.process_frame


func _pair(gap: float = 1.2, weapon: WeaponData = TRAINING) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for i: int in 2:
		var body: Node3D = Node3D.new()
		body.position = Vector3(0, 0, gap * i)
		body.rotation.y = 0.0 if i == 0 else PI
		var f: Fighter = Fighter.new()
		f.weapon = weapon
		body.add_child(f)
		tree.root.add_child(body)
		f.set_physics_process(false)
		_nodes.append(body)
		out.append(f)
	out[0].opponents = [out[1]]
	out[1].opponents = [out[0]]
	return out


func _run(fighters: Array[Fighter], seconds: float) -> void:
	for i: int in int(ceil(seconds * 60.0)):
		for f: Fighter in fighters:
			f.tick(1.0 / 60.0)


func _floor() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80, 2, 80)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -1.0
	tree.root.add_child(floor_body)
	_nodes.append(floor_body)


# ---------------------------------------------------------------- inventário

func test_catalog_has_the_m4_items() -> void:
	for id: StringName in [&"espada_treino", &"espada_curta", &"escudo_treino", &"escudo_redondo",
			&"gambeson_velho", &"elmo_amassado", &"ataduras", &"objeto"]:
		check(ItemCatalog.has(id), "falta o item %s" % id)
	check_eq(ItemCatalog.get_item(&"escudo_treino").slot(), &"escudo", "escudo vai no encaixe do escudo:")
	check_eq(ItemCatalog.get_item(&"elmo_amassado").slot(), &"cabeca", "elmo vai na cabeça:")
	check(ItemCatalog.get_item(&"espada_curta").weapon != null, "espada tem os números do golpe")


func test_new_game_inventory_comes_from_the_origin() -> void:
	var inv: Inventory = GameState.inventory
	check_eq(inv.equipped_item(&"arma").id, &"espada_treino", "recruta começa com a espada de treino na mão:")
	check_eq(inv.count(&"ataduras"), 3, "três ataduras:")
	var names: Array[String] = []
	for e: Dictionary in inv.entries:
		names.append(Inventory.entry_name(e))
	check(names.has("Faca de cortar pão"), "pertence da origem vira item (%s)" % ", ".join(names))


func test_stack_equip_and_weight() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"ataduras", 2)
	inv.add(&"ataduras", 3)
	check_eq(inv.entries.size(), 1, "ataduras empilham:")
	check_eq(inv.count(&"ataduras"), 5, "pilha soma:")
	var uid: int = inv.add(&"gambeson_velho")
	check(inv.equip(uid), "equipa o gambeson")
	check_eq(inv.equipped_item(&"corpo").id, &"gambeson_velho", "gambeson no corpo:")
	check(is_equal_approx(inv.total_weight(), 4.5), "peso total 4,5 kg (veio %.2f)" % inv.total_weight())
	check(is_equal_approx(inv.worn_weight(), 4.0), "peso vestido conta o gambeson")
	check(not inv.equip(inv.get_entry(inv.entries[0]["uid"])["uid"]), "atadura não se equipa")
	check(inv.consume(&"ataduras"), "usa uma atadura")
	check_eq(inv.count(&"ataduras"), 4, "sobra 4:")
	inv.remove(uid)
	check(inv.equipped_item(&"corpo") == null, "largar desequipa")


func test_cannot_carry_past_the_limit() -> void:
	check_eq(Inventory.capacity(5), 40.0, "força 5 carrega 40 kg:")
	var inv: Inventory = Inventory.new()
	inv.capacity_kg = 10.0
	check(inv.add(&"escudo_redondo") > 0, "4,5 kg cabem")
	check(inv.add(&"escudo_redondo") > 0, "9 kg cabem")
	check_eq(inv.add(&"escudo_redondo"), -1, "passaria do limite: não pega (escolha 4B):")
	check_eq(inv.count(&"escudo_redondo"), 2, "ficou com dois:")
	check(inv.add(&"ataduras", 5) > 0, "ataduras leves ainda cabem")
	inv.fill_start(["Faca de cortar pão"])
	check(inv.count(&"espada_treino") == 1, "os pertences de casa entram sempre")
	check_eq(inv.capacity_kg, 10.0, "e o limite volta:")
	check(Inventory.regen_mult(12.0) < 1.0, "armadura pesada recupera o fôlego mais devagar")


func test_wear_break_and_repair() -> void:
	var inv: Inventory = Inventory.new()
	var uid: int = inv.add(&"escudo_treino")
	inv.equip(uid)
	check_eq(Inventory.repair_cost(inv.get_entry(uid)), 0, "novo não custa conserto:")
	check(not inv.wear(&"escudo", 60.0), "meio gasto ainda não quebrou")
	check(is_equal_approx(inv.condition(&"escudo"), 0.5), "metade do desgaste")
	check(inv.repair_all_cost() > 0, "gasto custa conserto")
	check(inv.wear(&"escudo", 100.0), "avisa quando quebra")
	check_eq(inv.condition(&"escudo"), 0.0, "quebrado:")
	var cost: int = inv.repair_all_cost()
	check_eq(cost, int(ceil(20 * Inventory.REPAIR_RATE)), "consertar tudo custa 35% do valor:")
	inv.repair_all()
	check_eq(inv.condition(&"escudo"), 1.0, "consertado:")


func test_inventory_save_round_trip_and_bad_data() -> void:
	var inv: Inventory = Inventory.new()
	var a: int = inv.add(&"elmo_amassado", 1, 0.5)
	inv.equip(a)
	inv.add(&"objeto", 1, 1.0, "Odre de água")
	var copy: Inventory = Inventory.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(inv.to_dict())))
	check_eq(copy.entries.size(), 2, "duas entradas voltam:")
	check_eq(copy.equipped_item(&"cabeca").id, &"elmo_amassado", "elmo continua vestido:")
	check(is_equal_approx(copy.condition(&"cabeca"), 0.5), "desgaste volta")
	check_eq(Inventory.entry_name(copy.entries[1]), "Odre de água", "nome do objeto solto volta:")
	copy.from_dict({"entries": [{"uid": 1, "id": "nao_existe"}, "lixo", {"uid": "x", "id": "ataduras"}],
		"equipped": {"cabeca": 1, "foo": 2}})
	check(copy.entries.is_empty(), "itens desconhecidos e lixo somem")
	check(copy.equipped.is_empty(), "equipamento sem item some")
	copy.from_dict("lixo")
	check(copy.entries.is_empty(), "save quebrado vira inventário vazio")


# ---------------------------------------------------------------- escudo

func test_shield_covers_side_and_neighbours_but_not_opposite() -> void:
	# Golpe da direita do atacante chega pela esquerda de quem defende.
	var side: int = CombatRules.incoming_side(D.RIGHT)
	check(CombatRules.covers(side, D.RIGHT, false), "lado certo sem escudo cobre")
	check(not CombatRules.covers(D.UP, D.RIGHT, false), "sem escudo, vizinho não cobre")
	check(CombatRules.covers(D.UP, D.RIGHT, true), "com escudo, cima cobre o golpe lateral")
	check(CombatRules.covers(D.DOWN, D.RIGHT, true), "com escudo, baixo cobre o golpe lateral")
	check(not CombatRules.covers(CombatRules.opposite(side), D.RIGHT, true), "o lado oposto fica aberto")
	var R := CombatRules.Result
	check_eq(CombatRules.resolve(D.RIGHT, D.UP, 0.05, 100.0, 10.0, 0, true), R.BLOCKED,
			"escudo no vizinho bloqueia, mas não apara:")
	check_eq(CombatRules.resolve(D.RIGHT, side, 0.05, 100.0, 10.0, 0, true), R.PARRIED, "lado exato apara:")


func test_shield_block_is_cheaper_and_wears_the_shield() -> void:
	var p: Array[Fighter] = _pair()
	var with_shield: Fighter = p[1]
	with_shield.shield = ItemCatalog.get_item(&"escudo_treino")
	var worn: Array = []
	with_shield.gear_worn.connect(func(slot: StringName, amount: float) -> void: worn.append([slot, amount]))
	with_shield.start_block(D.UP)
	_run(p, 0.5)
	var before: float = with_shield.stamina
	p[0].start_attack(D.LEFT)
	p[0].release_attack()
	_run(p, 0.6)
	check_eq(with_shield.health, with_shield.max_health, "escudo no vizinho segura o golpe lateral:")
	var spent: float = before - with_shield.stamina
	check(spent < CombatRules.COST_BLOCK * TRAINING.weight_factor(), "escudo gasta menos fôlego (%.1f)" % spent)
	check(worn.size() > 0 and worn[0][0] == &"escudo", "o escudo lasca (%s)" % str(worn))
	with_shield.shield_broken = true
	check(not with_shield.has_shield(), "escudo quebrado não cobre mais")


func test_shield_bash_breaks_guard() -> void:
	var p: Array[Fighter] = _pair(1.1)
	p[0].shield = ItemCatalog.get_item(&"escudo_redondo")
	p[1].start_block(D.LEFT)
	_run(p, 0.3)
	var broke: Array = []
	p[0].kicked.connect(func(_t: Fighter, b: bool) -> void: broke.append(b))
	check(p[0].kick(), "F com escudo empurra")
	check(p[0].is_bashing(), "é empurrão de escudo, não chute")
	_run(p, 0.6)
	check(broke == [true], "empurrão quebra a guarda (%s)" % str(broke))
	check_eq(p[1].state, Fighter.State.STAGGER, "quem leva o empurrão cambaleia:")


# ---------------------------------------------------------------- feridas

func test_wound_kinds_by_damage_type() -> void:
	check(Wounds.make(T.CUT, 4, &"braco", 100.0).is_empty(), "golpe fraco não abre ferida")
	var cut: Dictionary = Wounds.make(T.CUT, 30, &"tronco", 100.0)
	check_eq(cut["kind"], &"corte", "lâmina corta:")
	check(cut["grave"] and Wounds.is_bleeding(cut), "corte forte é grave e sangra")
	var pierce: Dictionary = Wounds.make(T.PIERCE, 12, &"tronco", 100.0)
	check_eq(pierce["kind"], &"perfuracao", "ponta fura:")
	check(not pierce["grave"], "furo pequeno é leve")
	check_eq(Wounds.make(T.BLUNT, 25, &"braco", 100.0)["kind"], &"fratura", "pancada forte no braço quebra o osso:")
	check_eq(Wounds.make(T.BLUNT, 25, &"tronco", 100.0)["kind"], &"contusao", "no tronco fica contusão:")
	check_eq(Wounds.make(T.BLUNT, 10, &"perna", 100.0)["kind"], &"contusao", "pancada leve não quebra:")
	check_eq(Wounds.part_for(D.UP, 0.1), &"cabeca", "golpe de cima pega a cabeça:")
	check_eq(Wounds.part_for(D.DOWN, 0.9), &"perna", "estocada baixa pega a perna:")


func test_bleeding_drains_and_bandage_stops_it() -> void:
	var p: Array[Fighter] = _pair(1.2, IRON)
	var w: Wounds = p[1].wounds
	w.add(Wounds.make(T.CUT, 30, &"tronco", 100.0))
	var before: float = p[1].health
	_run(p, 2.0)
	check(p[1].health < before - 1.0, "corte grave tira vida com o tempo")
	check(w.bandage(), "atadura no corte")
	check_eq(w.bleed_rate(), 0.0, "enfaixado não sangra:")
	var after: float = p[1].health
	_run(p, 1.0)
	check(is_equal_approx(p[1].health, after), "parou de perder vida")
	check(not w.bandage(), "nada mais sangrando")


func test_bleeding_out_goes_down() -> void:
	var p: Array[Fighter] = _pair()
	p[1].wounds.add(Wounds.make(T.CUT, 40, &"tronco", 100.0))
	p[1].health = 2.0
	var downs: Array = []
	p[1].downed.connect(func() -> void: downs.append(true))
	_run(p, 3.0)
	check(p[1].is_down(), "sangrou até cair")
	check_eq(downs.size(), 1, "caiu uma vez:")


func test_light_cut_stops_on_its_own() -> void:
	var w: Wounds = Wounds.new()
	w.add(Wounds.make(T.CUT, 10, &"braco", 100.0))
	check(w.bleed_rate() > 0.0, "corte leve sangra")
	w.tick(Wounds.LIGHT_BLEED_HALF_LIFE * 8.0)
	check_eq(w.bleed_rate(), 0.0, "e para sozinho:")


func test_fractures_slow_and_weaken() -> void:
	var f: Fighter = _pair()[0]
	var base_mult: float = f.damage_mult()
	f.wounds.add(Wounds.make(T.BLUNT, 30, &"braco", 100.0))
	check(f.damage_mult() < base_mult, "braço quebrado bate mais fraco")
	f.wounds.add(Wounds.make(T.BLUNT, 30, &"perna", 100.0))
	check(f.wounds.leg_mult() < 1.0, "perna quebrada anda devagar")
	check(not f.wounds.can_sprint(), "perna quebrada não corre")
	var untreated: float = f.wounds.leg_mult()
	f.wounds.treat_all()
	check(f.wounds.leg_mult() > untreated, "tala ajuda")
	f.weapon_condition = 0.0
	check(f.damage_mult() < base_mult * 0.6, "arma quebrada bate pela metade")


func test_grave_wound_needs_treatment_then_scars() -> void:
	var w: Wounds = Wounds.new()
	w.add(Wounds.make(T.CUT, 30, &"cabeca", 100.0))
	w.bandage()
	var healed: Array[Dictionary] = w.tick(Wounds.HEAL_GRAVE * 2.0)
	check(healed.is_empty() and w.list.size() == 1, "grave sem tratamento não sara")
	check(w.fever() > 0.5, "e infecciona")
	check(w.health_cap(100.0) < 100.0, "ferida grave limita a vida")
	check(w.stamina_mult() < 1.0, "febre e cabeça machucada tiram fôlego")
	var cost: int = w.treat_cost()
	check_eq(cost, Wounds.PRICE_GRAVE + Wounds.PRICE_INFECTION, "curandeira cobra ferida grave e infecção:")
	w.treat_all()
	check_eq(w.fever(), 0.0, "tratamento tira a infecção:")
	healed = w.tick(Wounds.HEAL_GRAVE + 1.0)
	check_eq(healed.size(), 1, "tratada, sara:")
	check(w.list.is_empty(), "e sai da lista")
	var marks_before: int = GameState.sheet.marks.size()
	var text: String = GameState.add_scar(healed[0])
	check_eq(GameState.scars.size(), 1, "cicatriz fica para sempre:")
	check(GameState.sheet.marks.size() > marks_before, "na cabeça aparece no rosto")
	check(text.contains("cicatriz"), "avisa da cicatriz (%s)" % text)


func test_hit_with_iron_opens_wound_and_armor_by_part() -> void:
	var p: Array[Fighter] = _pair(1.2, IRON)
	var got: Array = []
	p[1].wounded.connect(func(wd: Dictionary) -> void: got.append(wd))
	p[1].rng.seed = 3
	p[0].start_attack(D.UP)
	p[0].release_attack()
	_run(p, 0.75)
	check_eq(got.size(), 1, "golpe de ferro abre ferida:")
	var bare: int = p[1].last_hit_amount
	# Elmo e gambeson em todas as partes: o mesmo golpe faz menos.
	var helm: Dictionary = ItemCatalog.get_item(&"elmo_amassado").armor()
	p[1].armor_by_part = {&"cabeca": helm, &"tronco": helm, &"braco": helm, &"perna": helm}
	p[1].reset_full()
	p[1].wounds.clear()
	_run(p, 1.0)
	p[0].start_attack(D.UP)
	p[0].release_attack()
	_run(p, 0.75)
	check(p[1].last_hit_amount < bare, "armadura da parte reduz o dano (%d < %d)" % [p[1].last_hit_amount, bare])


func test_wounds_and_scars_survive_the_save() -> void:
	SaveSystem.base_dir = TEST_DIR
	GameState.wounds.add(Wounds.make(T.BLUNT, 30, &"perna", 100.0))
	GameState.scars.append({"part": "braco", "kind": "corte"})
	GameState.inventory.add(&"escudo_redondo")
	check_eq(SaveSystem.save_slot("3"), OK, "salva:")
	GameState.reset()
	check_eq(SaveSystem.load_slot("3"), OK, "carrega:")
	check(GameState.wounds.has(&"fratura", &"perna"), "a perna continua quebrada")
	check_eq(GameState.scars.size(), 1, "cicatriz volta:")
	check_eq(GameState.inventory.count(&"escudo_redondo"), 1, "escudo volta:")


func test_old_save_items_become_inventory() -> void:
	var old: Dictionary = {"version": 1, "sheet": CharacterOptions.murilo().to_dict(),
		"state": {"coins": 7, "items": ["Faca de cortar pão", "Espada velha da família"]}}
	var data: Dictionary = SaveSystem.migrate(old)
	check_eq(data["version"], SaveSystem.VERSION, "versão nova:")
	var inv: Inventory = Inventory.new()
	inv.from_dict(data["state"]["inventory"])
	check_eq(inv.count(&"espada_velha"), 1, "espada da família virou item de verdade:")
	check(inv.equipped_item(&"arma") != null, "começa armado")
	check(not (data["state"] as Dictionary).has("items"), "lista antiga sai")


# ---------------------------------------------------------------- jogador e pátio

func test_player_wears_gear_and_feels_the_weight() -> void:
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	tree.root.add_child(player)
	_nodes.append(player)
	await tree.process_frame
	var inv: Inventory = GameState.inventory
	check(player.fighter.wounds == GameState.wounds, "o jogador usa as feridas do jogo")
	inv.equip(inv.add(&"escudo_treino"))
	inv.equip(inv.add(&"elmo_amassado"))
	inv.equip(inv.add(&"gambeson_velho"))
	check(player.fighter.has_shield(), "escudo no braço")
	check(player.get_model().find_child("Helmet", true, false) != null, "elmo aparece no corpo")
	check(player.get_model().find_child("Gambeson", true, false) != null, "gambeson aparece no corpo")
	check(player.get_model().find_child("Shield", true, false) != null, "escudo feito por código")
	check(not (player.fighter.armor_for(&"cabeca") as Dictionary).is_empty(), "elmo protege a cabeça")
	check((player.fighter.armor_for(&"perna") as Dictionary).is_empty(), "perna sem armadura")
	check(player.fighter.regen_mult < 1.0, "armadura pesa no fôlego")
	inv.wear(&"cabeca", 9999.0)
	check((player.fighter.armor_for(&"cabeca") as Dictionary).is_empty(), "elmo quebrado não protege")
	inv.unequip(&"arma")
	check_eq(player.fighter.weapon.id, &"punhos", "sem arma, luta no punho:")
	check_eq(inv.capacity_kg, Inventory.capacity(player.fighter.forca), "limite pela Força:")
	for i: int in 30:
		inv.add(&"escudo_redondo")
	check(inv.total_weight() <= inv.capacity_kg, "não passa do limite")
	check(inv.count(&"ataduras") == 3 and not player.use_bandage(), "atadura sem sangramento não é gasta")
	GameState.wounds.add(Wounds.make(T.CUT, 30, &"braco", 100.0))
	check(player.use_bandage(), "B enfaixa")
	check_eq(inv.count(&"ataduras"), 2, "gastou uma:")


func _yard_with_player(recruits: int) -> Array:
	_floor()
	var yard: TrainingYard = TrainingYard.new()
	yard.recruit_count = recruits
	tree.root.add_child(yard)
	_nodes.append(yard)
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	tree.root.add_child(player)
	_nodes.append(player)
	yard.setup(player)
	return [yard, player]


func test_rack_gives_kit_then_repairs_and_healer_treats() -> void:
	var pair: Array = _yard_with_player(0)
	var yard: TrainingYard = pair[0]
	var player: Player = pair[1]
	await tree.physics_frame
	player.global_position = yard.global_transform * TrainingYard.RACK_SPOT
	check(yard.near_rack(), "perto da bancada")
	yard.use_rack()
	var inv: Inventory = GameState.inventory
	check_eq(inv.equipped_item(&"corpo").id, &"gambeson_velho", "gambeson vestido:")
	check_eq(inv.equipped_item(&"escudo").id, &"escudo_treino", "escudo no braço:")
	check(GameState.get_flag(&"kit_levas", false), "o kit só sai uma vez")
	var cost: int = inv.repair_all_cost()
	check(cost > 0, "o kit usado pede conserto")
	GameState.add_coins(-GameState.coins)
	yard.use_rack()
	check_eq(inv.repair_all_cost(), cost, "sem cobre, sem conserto:")
	GameState.add_coins(cost + 5)
	var coins: int = GameState.coins
	yard.use_rack()
	check_eq(GameState.coins, coins - cost, "pagou o conserto:")
	check_eq(inv.repair_all_cost(), 0, "consertado:")
	GameState.wounds.add(Wounds.make(T.BLUNT, 30, &"braco", 100.0))
	GameState.add_coins(20)
	coins = GameState.coins
	player.global_position = yard.global_transform * TrainingYard.HEALER_SPOT + Vector3(0, 0, 0.8)
	check(yard.near_healer(), "perto da curandeira")
	yard.use_healer()
	check_eq(GameState.coins, coins - Wounds.PRICE_FRACTURE, "a tala custa cobres:")
	check(GameState.wounds.list[0]["treated"], "braço tratado")


func test_brawl_two_teams_fight_and_remember() -> void:
	var pair: Array = _yard_with_player(5)
	var yard: TrainingYard = pair[0]
	var player: Player = pair[1]
	for i: int in 30:
		if yard.recruits_ready():
			break
		await tree.physics_frame
	check(yard.recruits_ready(), "recrutas no pátio")
	check_eq(yard.recruits.size(), 5, "cinco recrutas:")
	player.global_position = yard.dagan.global_position + Vector3(0, 0, 2.0)
	await tree.physics_frame
	check(yard.can_brawl(), "perto do Dagan dá para pedir a briga")
	yard.start_brawl()
	check_eq(yard.team_red.size(), 3, "vermelho com metade (arredondada para cima):")
	check_eq(yard.blue_standing(), 3, "azul: você e dois:")
	check(player.fighter.opponents.size() == 3, "você só acerta o vermelho")
	check(yard.team_red[0].fighter.opponents.has(player.fighter), "o vermelho te ataca")
	check(not yard.team_blue[0].fighter.opponents.has(player.fighter), "o seu grupo não te ataca")
	Engine.time_scale = 4.0
	var swings: Array = []
	for n: NpcFighter in yard.team_red + yard.team_blue:
		n.fighter.attack_resolved.connect(func(_t: Fighter, r: CombatRules.Result, _a: int) -> void: swings.append(r))
	for i: int in 60 * 4:
		await tree.physics_frame
	check_eq(yard.phase, TrainingYard.Phase.FIGHT, "a briga está rolando:")
	check(swings.size() > 0, "os recrutas brigam sozinhos")
	var coins: int = GameState.coins
	for n: NpcFighter in yard.team_red:
		n.fighter.call("_take", 999.0, 0.1)
	for i: int in 10:
		await tree.physics_frame
	check_eq(yard.phase, TrainingYard.Phase.OUTRO, "vermelho todo no chão encerra:")
	check_eq(GameState.get_flag(&"briga_levas"), "venceu", "o pátio lembra:")
	check_eq(GameState.coins, coins + TrainingYard.BRAWL_PRIZE, "prêmio da briga:")


func test_untreated_fracture_weighs_more() -> void:
	var w: Wounds = Wounds.new()
	var old: Dictionary = Wounds.make(T.BLUNT, 30, &"perna", 100.0)
	old["treated"] = true
	w.add(old)
	check_eq(w.leg_mult(), 0.8, "perna tratada:")
	w.add(Wounds.make(T.BLUNT, 30, &"perna", 100.0))
	check_eq(w.leg_mult(), 0.55, "uma fratura nova sem tratar pesa mais:")


func test_cancel_attack_strikes_no_one() -> void:
	var p: Array[Fighter] = _pair()
	p[0].start_attack(D.UP)
	p[0].release_attack()
	p[0].cancel_attack()
	var before: float = p[1].health
	_run(p, 0.75)
	check_eq(p[1].health, before, "golpe cancelado não acerta:")


func test_cancel_attack_in_release_strikes_no_one() -> void:
	var p: Array[Fighter] = _pair()
	p[0].start_attack(D.UP)
	p[0].release_attack()
	for i: int in 120:
		if p[0].state == Fighter.State.RELEASE:
			break
		p[0].tick(1.0 / 60.0)
	check_eq(p[0].state, Fighter.State.RELEASE, "chegou a soltar o golpe:")
	p[0].cancel_attack()
	var before: float = p[1].health
	_run(p, 0.75)
	check_eq(p[1].health, before, "golpe cancelado já solto não acerta:")
