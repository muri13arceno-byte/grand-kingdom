extends TestCase
## Testes do M7 (A cavalo): marchas com inércia e fôlego do cavalo, golpe
## montado mais forte com a velocidade, carga com lança, quintana, argolas,
## o Bertram e as lições de sela, montar e desmontar na cena do jogo.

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


## Monta no Castanho (com a permissão do Bertram) e devolve o cavalo.
func _mounted(main: Node) -> Horse:
	GameState.set_flag(&"cavalo_emprestado", true)
	var tilt: TiltYard = main.get_node("TiltYard")
	var player: Player = main.get_node("Player")
	player.global_position = TiltYard.HORSE_SPOT + Vector3(-1.0, 0.1, -1.0)
	await _frames(3)
	check(tilt.interact(), "E perto do cavalo monta")
	return tilt.horse


func _equip_lance(player: Player) -> int:
	var uid: int = player.inventory.add(&"lanca_freixo")
	player.inventory.equip(uid)
	return uid


# ---------------------------------------------------------------- regras

func test_gaits_go_up_and_down_one_at_a_time() -> void:
	var g: int = HorseRules.Gait.HALT
	g = HorseRules.shift_gait(g, true, 100.0)
	check_eq(g, HorseRules.Gait.WALK, "W: passo")
	g = HorseRules.shift_gait(g, true, 100.0)
	check_eq(g, HorseRules.Gait.TROT, "W de novo: trote")
	g = HorseRules.shift_gait(g, true, 100.0)
	check_eq(g, HorseRules.Gait.CANTER, "e galope")
	check_eq(HorseRules.shift_gait(g, true, 100.0), HorseRules.Gait.CANTER, "W não passa do galope (disparada é Shift):")
	check_eq(HorseRules.effective_gait(g, true, 100.0), HorseRules.Gait.GALLOP, "Shift a galope: disparada")
	check_eq(HorseRules.effective_gait(HorseRules.Gait.TROT, true, 100.0), HorseRules.Gait.TROT, "Shift no trote não muda")
	check_eq(HorseRules.shift_gait(HorseRules.Gait.TROT, true, 5.0), HorseRules.Gait.TROT, "cansado não galopa:")
	check_eq(HorseRules.effective_gait(HorseRules.Gait.CANTER, false, 5.0), HorseRules.Gait.TROT, "cansado cai para o trote:")
	check_eq(HorseRules.shift_gait(HorseRules.Gait.WALK, false, 100.0), HorseRules.Gait.HALT, "S desce até parar")


func test_inertia_and_turning() -> void:
	var s: float = 0.0
	s = HorseRules.approach_speed(s, HorseRules.target_speed(HorseRules.Gait.CANTER), 0.5)
	check(s > 0.5 and s < 3.0, "meio segundo depois ainda não está a galope (%.2f)" % s)
	var t: float = 0.0
	var speed: float = 0.0
	while speed < HorseRules.target_speed(HorseRules.Gait.CANTER) - 0.01 and t < 10.0:
		speed = HorseRules.approach_speed(speed, HorseRules.target_speed(HorseRules.Gait.CANTER), 0.1)
		t += 0.1
	check(t > 2.0 and t < 3.5, "do parado ao galope em uns 2,5 s (%.1f)" % t)
	var brake: float = HorseRules.approach_speed(8.0, 0.0, 0.5)
	check(8.0 - brake > s, "freia mais rápido do que acelera")
	check(HorseRules.turn_rate(0.0) > HorseRules.turn_rate(11.0) * 2.5, "rápido vira bem menos")
	check(HorseRules.turn_rate(8.0, 100) > HorseRules.turn_rate(8.0, 0), "Montaria vira mais")
	check(HorseRules.target_speed(HorseRules.Gait.CANTER, 100) > HorseRules.target_speed(HorseRules.Gait.CANTER, 0), "Montaria corre um pouco mais")


func test_horse_stamina() -> void:
	var st: float = 100.0
	for i: int in 60:
		st = HorseRules.tick_stamina(st, HorseRules.Gait.GALLOP, 0.1)
	check(st < 30.0, "6 s de disparada cansam (%.0f)" % st)
	var st2: float = 100.0
	for i: int in 60:
		st2 = HorseRules.tick_stamina(st2, HorseRules.Gait.GALLOP, 0.1, 100)
	check(st2 > st, "Montaria cansa menos o cavalo")
	check(HorseRules.tick_stamina(50.0, HorseRules.Gait.WALK, 1.0) > 50.0, "no passo o cavalo descansa")
	check_eq(HorseRules.tick_stamina(99.0, HorseRules.Gait.HALT, 10.0), HorseRules.STAMINA_MAX, "não passa do máximo:")


func test_mounted_strike_grows_with_speed() -> void:
	check_eq(HorseRules.mounted_bonus(0.0), 0.0, "parado: sem bônus")
	check(HorseRules.mounted_bonus(4.0) > 0.1, "a trote já ajuda")
	check(HorseRules.mounted_bonus(11.0) > HorseRules.mounted_bonus(8.0), "mais rápido, mais forte")
	check(is_equal_approx(HorseRules.mounted_bonus(11.0), HorseRules.MOUNTED_BONUS_MAX), "disparada dá o máximo")
	var front: float = HorseRules.closing_speed(Vector3(0, 0, 8), Vector3(0, 0, 2))
	var side: float = HorseRules.closing_speed(Vector3(0, 0, 8), Vector3(2, 0, 0))
	var away: float = HorseRules.closing_speed(Vector3(0, 0, 8), Vector3(0, 0, -2))
	check(is_equal_approx(front, 8.0), "de frente conta tudo")
	check(is_equal_approx(side, 8.0 * 0.7), "de lado conta 70%")
	check_eq(away, 0.0, "fugindo do alvo não conta:")
	check_eq(HorseRules.mounted_dir(CombatRules.Dir.DOWN), CombatRules.Dir.UP, "montado, golpe de baixo vira de cima:")
	check_eq(HorseRules.mounted_dir(CombatRules.Dir.LEFT), CombatRules.Dir.LEFT, "de lado continua de lado:")


func test_charge_damage_and_breaking() -> void:
	var slow: float = HorseRules.charge_damage(3.0, 1.0)
	var fast: float = HorseRules.charge_damage(8.0, 1.0)
	var faster: float = HorseRules.charge_damage(11.0, 1.0)
	check(fast > slow * 2.5, "a galope a lança machuca muito mais (%.0f x %.0f)" % [fast, slow])
	check(faster > fast, "disparada mais ainda")
	check(HorseRules.charge_damage(8.0, 0.0) < fast * 0.6, "de raspão bate menos")
	check_eq(HorseRules.charge_damage(0.0, 1.0), 0.0, "parado não fere:")
	check(not HorseRules.is_charge(4.2), "trote não é carga")
	check(HorseRules.is_charge(8.0), "galope é carga")
	check_eq(HorseRules.break_chance(4.0, 1.0), 0.0, "devagar a lança não quebra:")
	check(HorseRules.break_chance(11.0, 1.0) > HorseRules.break_chance(6.5, 1.0), "mais rápido quebra mais")
	check(HorseRules.fall_chance(1.0, 100) < HorseRules.fall_chance(1.0, 0), "Montaria segura na sela")


# ---------------------------------------------------------------- quintana

func test_quintain_spins_slow_when_clean_and_fast_when_crooked() -> void:
	var q: Quintain = Quintain.new()
	tree.root.add_child(q)
	_nodes.append(q)
	var clean: Array = []
	q.struck.connect(func(c: bool, _a: float) -> void: clean.append(c))
	check(q.ready_to_strike(), "parada sobre a pista")
	q.hit(0.05, 8.0)
	var slow_spin: float = absf(q.spin)
	check_eq(clean, [true], "no meio do alvo: em cheio")
	check(not q.ready_to_strike(), "girando, não dá para acertar de novo")
	for i: int in 300:
		q.tick(1.0 / 60.0)
	check(q.ready_to_strike(), "depois de uns segundos volta para a pista")
	q.hit(0.27, 8.0)
	check_eq(clean, [true, false], "na beira: torto")
	check(absf(q.spin) > slow_spin * 2.5, "torto gira muito mais rápido")
	# A ponta passando pelo escudo conta como acerto.
	for i: int in 1200:
		if q.ready_to_strike():
			break
		q.tick(1.0 / 60.0)
	check(q.ready_to_strike(), "o giro forte também para e volta")
	var s: Vector3 = q.shield_center()
	var info: Dictionary = q.lance_contact(s + Vector3(-0.5, 0.02, 0.03), s + Vector3(0.3, 0.02, 0.03), 8.0, null)
	check_eq(info.get("kind"), "quintana", "a ponta atravessando o escudo acerta:")
	check(bool(info.get("clean", false)), "3 cm do meio é em cheio")


# ---------------------------------------------------------------- na cena

func test_mount_ride_and_dismount() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var tilt: TiltYard = main.get_node("TiltYard")
	var player: Player = main.get_node("Player")
	player.global_position = TiltYard.HORSE_SPOT + Vector3(-1.0, 0.1, -1.0)
	await _frames(3)
	check(tilt.prompt_text().contains("Bertram"), "sem permissão: fale com o Bertram (%s)" % tilt.prompt_text())
	check(not tilt.interact(), "sem permissão não monta")
	check(not player.is_mounted(), "continua a pé")
	var horse: Horse = await _mounted(main)
	check(player.is_mounted(), "montou")
	check(horse.rider == player, "o cavalo sabe quem monta")
	check_eq(tilt.prompt_text(), "[E] Desmontar", "parado dá para descer:")
	check_eq(main.call("rest_block_reason"), "Desça do cavalo antes (E, parado).", "montado não espera nem dorme:")
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.CANTER
	var start: Vector3 = horse.global_position
	await _frames(30)
	check(horse.speed > 0.5 and horse.speed < HorseRules.target_speed(HorseRules.Gait.CANTER) - 1.0,
		"meio segundo depois ainda acelerando (%.2f)" % horse.speed)
	check(horse.global_position.x > start.x + 0.2, "andou para frente")
	check(player.global_position.distance_to(horse.global_position) < 0.01, "você vai junto")
	var seat: Vector3 = horse.seat_global()
	var pelvis: Vector3 = player.get_model().to_global(player.get_model().pelvis_local())
	check(pelvis.distance_to(seat) < 0.25, "sentado na sela (%.2f m)" % pelvis.distance_to(seat))
	check_eq(tilt.prompt_text(), "", "andando não mostra desmontar:")
	horse.selected_gait = HorseRules.Gait.HALT
	await _frames(120)
	check(absf(horse.speed) < 0.05, "parou")
	check(tilt.interact(), "E parado desce")
	check(not player.is_mounted(), "desceu")
	check(not (player.get_node("CollisionShape3D") as CollisionShape3D).disabled, "a pé o corpo volta a colidir")
	check(player.global_position.distance_to(horse.global_position) > 0.7, "desce ao lado do cavalo")
	check(horse.rider == null, "cavalo sem cavaleiro")


func test_horse_gets_tired_and_trots() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var horse: Horse = await _mounted(main)
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.CANTER
	horse.stamina = HorseRules.TIRED + 1.0
	var player: Player = main.get_node("Player")
	var said: Array = []
	horse.notice.connect(func(t: String) -> void: said.append(t))
	for i: int in 40:
		player.drive_mounted(1.0 / 60.0, 0.0, false, true)
	check_eq(horse.gait, HorseRules.Gait.TROT, "cansado, só trota:")
	check(not said.is_empty(), "avisa que o cavalo cansou")


func test_mounted_strike_is_stronger_at_speed() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var dummy: NpcFighter = NpcFighter.new()
	dummy.sheet = LevasCamp.pell_sheet(20, 0.0)
	main.add_child(dummy)
	await _frames(2)
	var hits: Array[float] = []
	for vel: Vector3 in [Vector3.ZERO, Vector3(0, 0, 8.0)]:
		player.global_position = Vector3(40, 0.1, 0)
		dummy.global_position = Vector3(40, 0.1, 1.3)
		player.get_model().rotation.y = 0.0
		dummy.recover(true)
		dummy.fighter.health = dummy.fighter.max_health
		player.fighter.reset_full()
		player.fighter.mount_velocity = vel
		await _frames(2)
		var before: float = dummy.fighter.health
		player.fighter.start_attack(CombatRules.Dir.UP)
		player.fighter.release_attack()
		for i: int in 60:
			player.fighter.tick(1.0 / 60.0)
		hits.append(before - dummy.fighter.health)
	player.fighter.mount_velocity = Vector3.ZERO
	check(hits[0] > 0.0, "a pé o golpe pegou (%.0f)" % hits[0])
	check(hits[1] > hits[0] * 1.4, "a galope bate bem mais forte (%.0f x %.0f)" % [hits[1], hits[0]])
	check(player.fighter.last_mount_bonus > 0.5, "o bônus veio da velocidade")


func test_lance_charge_knocks_a_man_down() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var horse: Horse = await _mounted(main)
	_equip_lance(player)
	check(player.has_lance(), "lança na mão")
	var foe: NpcFighter = NpcFighter.new()
	foe.sheet = LevasCamp.pell_sheet(22, 0.2)
	main.add_child(foe)
	horse.global_position = Vector3(26.0, 0.05, 26.0)
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.CANTER
	horse.speed = HorseRules.target_speed(HorseRules.Gait.CANTER)
	foe.global_position = Vector3(36.0, 0.1, 26.0 - Player.LANCE_LEFT)
	var info: Array = []
	player.lance_hit.connect(func(d: Dictionary) -> void: info.append(d))
	player.start_couch()
	check(player.couching, "botão direito montado com lança abaixa a lança")
	var n: int = 0
	while info.is_empty() and n < 240:
		await tree.physics_frame
		n += 1
	check(not info.is_empty(), "a lança pegou o homem")
	if info.is_empty():
		return
	check_eq(info[0].get("kind"), "lutador", "quem foi pego:")
	check(bool(info[0].get("charge")), "foi carga (a galope)")
	check(foe.fighter.health < foe.fighter.max_health - 15.0, "machucou de verdade (%.0f)" % foe.fighter.health)
	check(foe.fighter.state == Fighter.State.STAGGER or foe.fighter.is_down(), "o homem caiu ou cambaleou")
	check(not player.couching and player.couch < 0.01, "depois do acerto a lança sobe")


func test_lance_can_break() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var horse: Horse = await _mounted(main)
	_equip_lance(player)
	horse.speed = 10.0
	var info: Dictionary = {"kind": "quintana", "accuracy": 1.0, "solid": true, "speed": 10.0, "roll": 0.0}
	player._after_lance_hit(info)
	check(bool(info.get("broke", false)), "com azar a lança parte")
	check(not player.has_lance(), "lança quebrada não serve para a carga")
	check(GameState.get_flag(&"lanca_quebrada", false) == true, "o Bertram vai saber")
	player.start_couch()
	check(not player.couching, "lança quebrada não abaixa")


func test_rings_and_quintain_finish_the_lessons() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var tilt: TiltYard = main.get_node("TiltYard")
	var player: Player = main.get_node("Player")
	GameState.set_flag(&"alistado", true)
	check(main.call("open_dialogue", "bertram"), "o Bertram conversa")
	var box: DialogueBox = main.get(&"_dialogue")
	box.pick(0)
	check_eq(GameState.quest_state("licoes_de_sela"), "ativa", "o Bertram passou as lições:")
	check(GameState.get_flag(&"cavalo_emprestado", false) == true, "emprestou o Castanho")
	check_eq(player.inventory.count(&"lanca_freixo"), 1, "e a lança:")
	await _frames(2)
	var horse: Horse = await _mounted(main)
	check(player.swap_lance(), "X põe a lança na mão")
	check(player.has_lance(), "lança equipada")
	# A trote a lança não abaixa: só a galope.
	horse.global_position = Vector3(TiltYard.LANE_X.x - 0.8, 0.05, TiltYard.RING_LANE_Z)
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.TROT
	horse.speed = HorseRules.target_speed(HorseRules.Gait.TROT)
	player.start_couch()
	check(not player.couching, "a trote a lança não abaixa")
	# Uma passada a galope pela pista das argolas, lança abaixada.
	horse.selected_gait = HorseRules.Gait.CANTER
	horse.speed = HorseRules.target_speed(HorseRules.Gait.CANTER)
	player.start_couch()
	check(player.couching, "a galope abaixa")
	# Abaixar leva meio segundo: volta para o começo da pista já de lança baixa.
	for i: int in 40:
		await tree.physics_frame
	horse.global_position = Vector3(TiltYard.LANE_X.x - 0.8, 0.05, TiltYard.RING_LANE_Z)
	player.set(&"_tip_valid", false)
	var n: int = 0
	while horse.global_position.x < TiltYard.RING_XS[2] + 1.0 and n < 600:
		await tree.physics_frame
		n += 1
	check_eq(int(GameState.get_flag(&"sela_argolas", 0)), 3, "as três argolas na lança:")
	check(not tilt.rings[0].available, "a argola sai do poste")
	var tasks: Array[Dictionary] = QuestBook.tasks("licoes_de_sela")
	check(tasks[1]["done"], "diário marca as argolas")
	check(not tasks[0]["done"], "a quintana ainda falta")
	QuestBook.on_ring(0)
	check_eq(int(GameState.get_flag(&"sela_argolas", 0)), 3, "a mesma argola de novo não conta:")
	# Desacelerando com a lança ainda abaixada: abaixo do galope a ponta não conta.
	horse.speed = HorseRules.CHARGE_MIN_SPEED - 0.5
	player.couching = true
	player.couch = 1.0
	player.call(&"_update_couch", 0.0)
	player.call(&"_update_couch", 0.0)
	check(player.couching, "entre o trote e o galope a lança ainda fica baixa")
	check(not bool(player.get(&"_tip_valid")), "mas a ponta não conta contato")
	horse.speed = HorseRules.CHARGE_MIN_SPEED + 1.0
	player.call(&"_update_couch", 0.0)
	player.call(&"_update_couch", 0.0)
	check(bool(player.get(&"_tip_valid")), "a galope volta a contar")
	# Três acertos em cheio na quintana.
	for i: int in 3:
		tilt.quintain.hit(0.02, 8.0)
		for k: int in 400:
			tilt.quintain.tick(1.0 / 60.0)
	check_eq(GameState.find_quest("licoes_de_sela")["stage"], "relatar", "tudo feito: voltar ao Bertram:")
	player.dismount()
	var merit: int = GameState.merit
	check(main.call("open_dialogue", "bertram"), "volta a falar com ele")
	box.pick(0)
	check_eq(GameState.quest_state("licoes_de_sela"), "feita", "lições de sela concluídas:")
	check(GameState.merit > merit, "os superiores notam")


func test_quintain_bag_hits_a_slow_rider() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var tilt: TiltYard = main.get_node("TiltYard")
	var player: Player = main.get_node("Player")
	var horse: Horse = await _mounted(main)
	var q: Quintain = tilt.quintain
	q.rng.seed = 1
	# Parado bem embaixo do escudo, um acerto torto: o saco dá a volta e pega.
	horse.global_position = Vector3(TiltYard.QUINTAIN_X, 0.05, TiltYard.QUINTAIN_LANE_Z)
	horse.rotation.y = PI * 0.5
	await _frames(2)
	var hp: float = player.fighter.health
	var bagged: Array = []
	q.bagged.connect(func(fell: bool) -> void: bagged.append(fell))
	q.hit(0.28, 4.0, player)
	var n: int = 0
	while bagged.is_empty() and n < 120:
		await tree.physics_frame
		n += 1
	check(not bagged.is_empty(), "o saco pegou quem ficou parado")
	check(player.fighter.health < hp, "doeu")


func test_trampling_knocks_people_over() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var horse: Horse = await _mounted(main)
	var foe: NpcFighter = NpcFighter.new()
	foe.sheet = LevasCamp.pell_sheet(22, 0.2)
	main.add_child(foe)
	horse.global_position = Vector3(26.0, 0.05, 26.0)
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.TROT
	horse.speed = HorseRules.target_speed(HorseRules.Gait.TROT)
	foe.global_position = Vector3(31.0, 0.1, 26.0)
	var hit: Array = []
	foe.fighter.hit_taken.connect(func(_a: Fighter, _r: CombatRules.Result, amount: int, _t: CombatRules.DmgType) -> void:
		hit.append(amount))
	var n: int = 0
	while hit.is_empty() and n < 120:
		await tree.physics_frame
		n += 1
	check(not hit.is_empty(), "o cavalo a trote derrubou quem estava na frente")
	check(foe.fighter.knockback.length() > 1.0 or foe.fighter.state == Fighter.State.STAGGER, "foi empurrado")


func test_cannot_duel_or_talk_on_horseback() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var camp: LevasCamp = main.get_node("LevasCamp")
	var yard: TrainingYard = main.get_node("TrainingYard")
	var horse: Horse = await _mounted(main)
	horse.global_position = LevasCamp.ODO_SPOT + Vector3(1.6, 0.05, -1.4)
	await _frames(3)
	check_eq(camp.nearest_talker(), "", "montado não conversa:")
	horse.global_position = yard.dagan.global_position + Vector3(1.5, 0, 0)
	await _frames(3)
	check(not yard.can_challenge(), "montado não duela")
	player.dismount()
	# No meio de uma luta não dá para subir no cavalo.
	player.in_fight = true
	check(not player.mount_horse(horse), "em luta não monta")
	player.in_fight = false
	check(player.mount_horse(horse), "fora da luta monta")
	check(player.dismount(), "descer num lugar livre")


func test_no_dismount_into_a_wall() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	var horse: Horse = await _mounted(main)
	horse.global_position = Vector3(60.0, 0.05, 60.0)
	await tree.physics_frame
	# Caixa em volta do cavalo: nenhum lugar para pôr o pé.
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var ring: CylinderShape3D = CylinderShape3D.new()
	ring.radius = 3.0
	ring.height = 3.0
	shape.shape = ring
	wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = horse.global_position + Vector3(0, 1.5, 0)
	await tree.physics_frame
	check(not player.dismount(), "cercado, não desce por vontade")
	check(player.is_mounted(), "continua montado")
	check(player.dismount(true), "caindo, desce de qualquer jeito")
	check(not player.is_mounted(), "caiu da sela")
	wall.queue_free()


func test_falling_when_downed_on_horseback() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var player: Player = main.get_node("Player")
	await _mounted(main)
	player.fighter.health = 1.0
	player.fighter.receive_trample(player.fighter, 10.0)
	check(not player.is_mounted(), "caído não fica na sela")
