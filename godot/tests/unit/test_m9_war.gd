extends TestCase
## Testes do M9 (Guerra): formações, moral, flechas, LOD, esquadrões com líder,
## a sua lança, a batalha no campo (100+ soldados), o cerco por fases, a mesa
## do Marechal e o save.

const MAIN: String = "res://scenes/main.tscn"

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())
	GameState.set_flag(&"alistado", true)
	GameState.minute = 9.0 * 60.0
	_open_war()


## As duas batalhas chamando agora (a guerra de verdade marca sozinha).
func _open_war() -> void:
	Campaign.ensure()
	GameState.war["invasion_at"] = Campaign.now_abs() - 60.0
	GameState.war["siege_at"] = Campaign.now_abs() - 60.0


func after_each() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			var b: Battle = n.get_node_or_null(^"Battle") as Battle
			if b != null and b.is_busy():
				b.cleanup()
			n.queue_free()
	_nodes.clear()
	await tree.process_frame
	PlayerModel.clear_body_cache()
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


# ---------------------------------------------------------------- regras

func test_formations_have_shape() -> void:
	# Linha de 20: 3 fileiras, a primeira com 7, o líder (0) no meio da frente.
	var front: Array[float] = []
	for i: int in 20:
		var o: Vector2 = WarRules.slot_offset(WarRules.Formation.LINHA, i, 20)
		if is_zero_approx(o.y):
			front.append(o.x)
	check_eq(front.size(), 7, "linha de 20 tem 7 na frente")
	check_eq(WarRules.slot_offset(WarRules.Formation.LINHA, 0, 20), Vector2.ZERO, "líder no meio da frente (linha de 20)")
	check_eq(WarRules.slot_offset(WarRules.Formation.COLUNA, 0, 20), Vector2.ZERO, "líder no meio da frente (coluna)")
	# Todos os lugares são diferentes.
	var seen: Dictionary = {}
	for f: int in [WarRules.Formation.LINHA, WarRules.Formation.PAREDE, WarRules.Formation.SOLTA,
			WarRules.Formation.COLUNA, WarRules.Formation.CUNHA]:
		seen.clear()
		for i: int in 14:
			var o2: Vector2 = WarRules.slot_offset(f, i, 14)
			var k: Vector2i = Vector2i(roundi(o2.x * 10.0), roundi(o2.y * 10.0))
			check(not seen.has(k), "lugar repetido na formação %d" % f)
			seen[k] = true
	# Parede é mais apertada que a linha; solta, mais larga.
	var line: float = WarRules.front_width(WarRules.Formation.LINHA, 20)
	check(WarRules.front_width(WarRules.Formation.PAREDE, 20) < line, "parede é mais apertada")
	check(WarRules.front_width(WarRules.Formation.SOLTA, 20) > line, "solta é mais larga")
	# Cunha: a ponta sozinha na frente, depois 3, depois 5.
	check_eq(WarRules.slot_offset(WarRules.Formation.CUNHA, 0, 9), Vector2.ZERO, "ponta da cunha")
	check(WarRules.slot_offset(WarRules.Formation.CUNHA, 1, 9).y > 0.0, "segunda fileira atrás")
	check(WarRules.slot_offset(WarRules.Formation.CUNHA, 4, 9).y > WarRules.slot_offset(WarRules.Formation.CUNHA, 3, 9).y,
		"terceira fileira mais atrás")
	# Coluna: 3 de largura.
	check(WarRules.front_width(WarRules.Formation.COLUNA, 12) < 3.0, "coluna estreita")
	# Parede anda devagar; cavalaria carrega rápido.
	check(WarRules.march_speed(WarRules.Formation.PAREDE, WarRules.Kind.INFANTARIA) < WarRules.march_speed(WarRules.Formation.LINHA, WarRules.Kind.INFANTARIA), "parede é lenta")
	check(WarRules.march_speed(WarRules.Formation.CUNHA, WarRules.Kind.CAVALARIA, true) > 6.0, "carga a galope")
	check_eq(WarRules.next_formation(WarRules.Kind.INFANTARIA, WarRules.Formation.LINHA), WarRules.Formation.PAREDE, "linha → parede")


func test_morale_and_presence() -> void:
	var m: float = WarRules.morale_after_loss(100.0, 20, 5)
	check(m < 100.0 and m > 70.0, "5 de 20 abala (%.1f)" % m)
	var with_you: float = WarRules.morale_after_loss(100.0, 20, 5, 1.0)
	check(with_you > m, "você perto segura a moral")
	check(WarRules.presence(30.0, 50) == 0.0, "longe não conta")
	check(WarRules.presence(5.0, 80) > WarRules.presence(5.0, 0), "Liderança conta")
	check(WarRules.routs(10.0) and not WarRules.routs(60.0), "foge abaixo do limite")


func test_arrow_flight_reaches_target() -> void:
	for target: Vector3 in [Vector3(0, 1, -40), Vector3(10, 8, -60), Vector3(-5, 0, -15)]:
		var from: Vector3 = Vector3(0, 1.5, 0)
		var v: Vector3 = WarRules.arrow_velocity(from, target)
		var p: Vector3 = from
		var best: float = INF
		for i: int in 600:
			v.y -= WarRules.ARROW_GRAVITY / 120.0
			p += v / 120.0
			best = minf(best, p.distance_to(target))
		check(best < 0.6, "flecha passa no alvo %s (erro %.2f)" % [target, best])
	check(WarRules.arrow_spread(60.0, 0) > WarRules.arrow_spread(20.0, 0), "longe espalha mais")
	check(WarRules.arrow_spread(60.0, 90) < WarRules.arrow_spread(60.0, 0), "Arco acerta mais")
	check(WarRules.formation_arrow_mult(WarRules.Formation.SOLTA) < 1.0, "solta sofre menos")


func test_shield_stops_arrow_from_front() -> void:
	check(WarRules.shield_stops_arrow(Vector3.FORWARD, Vector3(0, 0, -10), true), "escudo erguido de frente")
	check(not WarRules.shield_stops_arrow(Vector3.FORWARD, Vector3(0, 0, 10), true), "por trás passa")
	check(not WarRules.shield_stops_arrow(Vector3.FORWARD, Vector3(0, 0, -10), false), "abaixado passa")
	# No lutador: com escudo na parede de escudos, bloqueia; sem, fere.
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	_nodes.append(holder)
	var f: Fighter = Fighter.new()
	f.weapon = load("res://data/weapons/espada_curta.tres")
	f.shield = ItemCatalog.get_item(&"escudo_redondo")
	holder.add_child(f)
	var front: Vector3 = holder.global_position + holder.global_basis.z * 30.0
	check_eq(f.receive_missile(null, 26.0, front, true), CombatRules.Result.BLOCKED, "parede segura a flecha")
	var hp: float = f.health
	check_eq(f.receive_missile(null, 26.0, holder.global_position - holder.global_basis.z * 30.0, true), CombatRules.Result.HIT, "pelas costas fere")
	check(f.health < hp, "perdeu vida")


func test_lod_tiers() -> void:
	check_eq(WarRules.lod_tier(5.0), 0, "perto")
	check_eq(WarRules.lod_tier(35.0), 1, "meio")
	check_eq(WarRules.lod_tier(90.0), 2, "longe")
	# Folga: quem estava perto continua perto um pouco além do limite.
	check_eq(WarRules.lod_tier(WarRules.LOD_NEAR + 1.0, 0), 0, "folga na borda")
	check_eq(WarRules.lod_tier(WarRules.LOD_NEAR + 1.0, 1), 1, "sem pular de volta")
	check(WarRules.anim_every(2) > WarRules.anim_every(1) and WarRules.anim_every(1) > WarRules.anim_every(0), "longe anima menos")
	check(WarRules.real_shadow(0) and not WarRules.real_shadow(1), "sombra de verdade só perto")
	check(WarRules.OUTLINE_FADE.y <= WarRules.LOD_FAR, "contorno some antes do longe")


func test_siege_rules() -> void:
	check_eq(WarRules.ram_speed(1), 0.0, "um só não empurra")
	check(WarRules.ram_speed(6) > WarRules.ram_speed(3), "mais gente, mais rápido")
	check_eq(WarRules.ram_damage(1), 0.0, "um só não bate")
	check(WarRules.ram_damage(6) > WarRules.ram_damage(2), "tripulação cheia bate mais")
	var c: float = WarRules.capture_step(0.0, 4, 0, 1.0)
	check(c > 0.0, "praça começa a ser tomada")
	check_eq(WarRules.capture_step(0.5, 4, 0, 0.0), 0.5, "sem tempo não muda")
	check(WarRules.capture_step(0.5, 10, 2, 1.0) < 0.5, "com defensor na praça, perde")
	check_eq(WarRules.SIEGE_PHASES.size(), 3, "três momentos")


func test_auto_resolve_favors_stronger() -> void:
	var strong: Array[Dictionary] = []
	var weak: Array[Dictionary] = []
	for i: int in 20:
		strong.append({"kind": WarRules.Kind.INFANTARIA, "health": 100.0, "morale": 90.0})
	for i: int in 5:
		weak.append({"kind": WarRules.Kind.INFANTARIA, "health": 50.0, "morale": 30.0})
	var a: float = WarRules.side_strength(strong)
	var b: float = WarRules.side_strength(weak)
	check(a > b * 4.0, "força pesa")
	check_eq(WarRules.auto_winner(a, b, 0.5), 0, "o mais forte ganha no meio")
	check_eq(WarRules.auto_winner(0.0, 0.0, 0.1), 1, "ninguém de pé: perde")


# ---------------------------------------------------------------- esquadrão

func test_squad_leader_and_orders() -> void:
	var s: Squad = Squad.new(&"t", "Teste", 0, WarRules.Kind.INFANTARIA)
	s.place(Vector3.ZERO, Vector3.FORWARD)
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	_nodes.append(holder)
	for i: int in 4:
		var u: BattleSoldier = BattleSoldier.new()
		u.sheet = CharacterOptions.murilo()
		u.model_key = "teste_squad"
		u.squad = s
		holder.add_child(u)
		s.members.append(u)
	s.size_at_start = 4
	var first: Node3D = s.leader()
	check(first == s.members[0], "o primeiro é o líder")
	(s.members[0] as BattleSoldier).fighter._take(9999.0, 0.0)
	check(s.leader() == s.members[1], "o próximo assume")
	check(s.morale < WarRules.MORALE_START, "perder o líder pesa")
	# Avançar: 20 m para a frente. O âncora anda até lá aos poucos.
	s.set_order(WarRules.Order.AVANCAR)
	check(s.hold_point.distance_to(Vector3.FORWARD * 20.0) < 0.01, "avançar 20 m")
	for i: int in 30:
		s.tick(0.1, [], Vector3.ZERO, Vector3.FORWARD)
	check(s.anchor.z < -1.0, "o âncora foi para a frente")
	# Slots ficam à frente/atrás do âncora segundo a frente do esquadrão.
	var slot0: Vector3 = s.slot_world(0, 3)
	check(slot0.distance_to(s.anchor) < 0.01, "líder no âncora")
	# A cavalaria prefere arqueiros.
	var cav: Squad = Squad.new(&"c", "Cav", 0, WarRules.Kind.CAVALARIA)
	cav.place(Vector3.ZERO, Vector3.FORWARD)
	var inf: Squad = Squad.new(&"i", "Inf", 1, WarRules.Kind.INFANTARIA)
	inf.place(Vector3(0, 0, -30), Vector3.BACK)
	var arq: Squad = Squad.new(&"a", "Arq", 1, WarRules.Kind.ARQUEIROS)
	arq.place(Vector3(0, 0, -42), Vector3.BACK)
	for e: Squad in [inf, arq]:
		var u2: BattleSoldier = BattleSoldier.new()
		u2.sheet = CharacterOptions.murilo()
		u2.model_key = "teste_squad"
		holder.add_child(u2)
		u2.global_position = e.anchor
		e.members.append(u2)
	check(cav.nearest_enemy([inf, arq]) == arq, "cavalaria vai nos arqueiros")


# ---------------------------------------------------------------- tropas

func test_troops_recruit_pay_and_veterans() -> void:
	GameState.coins = 100
	GameState.rank = 0
	check(Troops.recruit_block("infantaria").is_empty(), "dá para recrutar")
	for i: int in 3:
		Troops.recruit("infantaria")
	check_eq(Troops.count(), 3, "3 homens")
	check(not Troops.recruit_block("infantaria").is_empty(), "recruta só tem 3")
	GameState.rank = 1
	GameState.coins = 100
	check(Troops.recruit_block("arqueiro").is_empty(), "soldado tem mais lugar")
	Troops.recruit("arqueiro")
	check_eq(Troops.daily_wage(), 5, "1 por infante, 2 por arqueiro")
	var names: Array[String] = []
	for t: Dictionary in GameState.troops:
		check(not names.has(String(t["name"])), "nomes diferentes")
		names.append(String(t["name"]))
	var coins: int = GameState.coins
	Troops.pay_wages()
	check_eq(GameState.coins, coins - 5, "pagou o soldo da lança")
	GameState.coins = 0
	Troops.pay_wages()
	check_eq(Troops.count(), 3, "sem dinheiro, um desertou")
	# Depois da batalha: quem caiu sai, quem voltou ganha experiência.
	var fallen: Array[String] = [names[0]]
	Troops.after_battle(fallen, {names[1]: 3})
	check_eq(Troops.count(), 2, "caiu um")
	check(Troops.is_veteran(GameState.troops[0]), "quem matou 3 vira veterano")
	check(Troops.dismiss(0).contains("dispensado"), "dispensar")


func test_war_promotions() -> void:
	check_eq(Troops.rank_for_merit(40, 0), 0, "recruta só sobe com o sargento")
	check_eq(Troops.rank_for_merit(9, 1), 1, "mérito baixo não sobe")
	check_eq(Troops.rank_for_merit(10, 1), 2, "veterano")
	check_eq(Troops.rank_for_merit(40, 2), 3, "uma de cada vez")
	check_eq(Troops.rank_for_merit(99, Ranks.MAX_RANK_WAR), Ranks.MAX_RANK_WAR, "para em sargento")
	GameState.rank = 1
	check(not GameState.promote(), "o sargento não promove além de Soldado")
	check(GameState.promote(Ranks.MAX_RANK_WAR), "a guerra promove")


func test_save_roundtrip_m9() -> void:
	GameState.coins = 200
	GameState.rank = 1
	Troops.recruit("infantaria")
	Troops.recruit("arqueiro")
	GameState.troops[0]["xp"] = 4
	GameState.battles["campo_sorvale"] = "venceu"
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(d, sheet)
	check_eq(GameState.troops.size(), 2, "a lança volta do save")
	check_eq(int(GameState.troops[0]["xp"]), 4, "experiência volta")
	check_eq(String(GameState.battles.get("campo_sorvale", "")), "venceu", "batalha vencida volta")
	# Save antigo (sem os campos novos) abre.
	d.erase("troops")
	d.erase("battles")
	GameState.reset()
	GameState.from_dict(d, sheet)
	check(GameState.troops.is_empty(), "save antigo: lança vazia")
	check(GameState.battles.is_empty(), "save antigo: sem batalhas")


func test_save_with_bad_troops() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	d["troops"] = [{"name": "", "kind": "infantaria"}, {"name": "X", "kind": "mago"}, 7,
		{"name": "Odo", "kind": "infantaria", "xp": [], "kills": {"a": 1}},
		{"name": "Ivo", "kind": "arqueiro", "xp": "3", "kills": 2.0}]
	GameState.reset()
	GameState.from_dict(d, sheet)
	check_eq(GameState.troops.size(), 2, "só os homens válidos voltam")
	check_eq(int(GameState.troops[0]["xp"]), 0, "xp estranho vira 0")
	check_eq(int(GameState.troops[1]["xp"]), 3, "xp em texto vale")
	check_eq(int(GameState.troops[1]["kills"]), 2, "abates decimais valem")


# ---------------------------------------------------------------- batalha

func test_field_battle_spawns_squads_with_lod() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	check(Battle.start_block("campo_sorvale").is_empty(), "dá para lutar de dia")
	check_eq(String(main.call(&"start_battle", "campo_sorvale", true)), "", "começou")
	check(b.is_busy(), "batalha em andamento")
	check(b.soldiers.size() >= 100, "100+ soldados (%d)" % b.soldiers.size())
	check_eq(b.mine.size(), 4, "4 esquadrões seus (F1–F4)")
	check(PlayerModel.cached_bodies() < b.soldiers.size() / 2, "corpos reaproveitados (%d moldes)" % PlayerModel.cached_bodies())
	var riders: int = 0
	for u: BattleSoldier in b.soldiers:
		if u is BattleRider:
			riders += 1
	check_eq(riders, 16, "8 cavaleiros de cada lado")
	var player: Player = main.get_node("Player")
	check(player.in_fight, "você está na luta")
	check(player.fighter.opponents.size() >= 50, "os de Graumark são seus inimigos")
	await _frames(20)
	var counts: Array[int] = b.lod_counts()
	check(counts[0] <= WarRules.NEAR_CAP, "detalhe cheio só para os mais perto (%s)" % [counts])
	check(counts[2] > 0, "os de longe ficam simples")
	for u: BattleSoldier in b.soldiers:
		if u.tier == 2:
			var shadow: bool = false
			for g: Node in u.model.find_children("*", "GeometryInstance3D", true, false):
				if (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					shadow = true
			check(not shadow, "longe sem sombra de verdade")
			check(u.poser.process_mode == Node.PROCESS_MODE_DISABLED, "longe sem braço por IK")
			break
	# Arma: some longe, volta no meio (em guarda) e fica guardada fora de guarda.
	var w: BattleSoldier = b.soldiers[0]
	var blade: Node3D = w.poser.find_child("Weapon", true, false) as Node3D
	w.poser.stance_target = 1.0
	w.apply_tier(2)
	check(not blade.visible, "longe sem arma")
	w.apply_tier(1)
	check(blade.visible, "a arma volta no meio")
	w.poser.stance_target = 0.0
	w.apply_tier(2)
	w.apply_tier(1)
	check(not blade.visible, "fora de guarda a arma fica guardada")
	# Sem trocar de nível: o passo do soldado acompanha a guarda.
	var f: int = (WarRules.anim_every(1) - w.lod_frame % WarRules.anim_every(1)) % WarRules.anim_every(1)
	w.poser.stance_target = 1.0
	w.step(0.016, f)
	check(blade.visible, "voltou à guarda no meio: arma à vista")
	w.poser.stance_target = 0.0
	w.step(0.016, f)
	check(not blade.visible, "saiu da guarda no meio: arma guardada")
	w.poser.stance_target = 1.0
	w.step(0.016, f)
	w.fighter._take(9999.0, 0.0)
	check(w.fighter.is_down() and w.tier == 1, "caiu sem trocar de nível")
	w.step(0.016, f)
	check(not blade.visible, "caído no meio: arma some")
	# Contorno some mais cedo na batalha.
	var cam: Camera3D = player.get_camera_rig().find_child("Camera3D", true, false)
	var outline: ScreenOutline = cam.find_child("ScreenOutline", true, false) as ScreenOutline
	var mat: ShaderMaterial = outline.material_override as ShaderMaterial
	check(is_equal_approx(float(mat.get_shader_parameter(&"fade_start")), WarRules.OUTLINE_FADE.x), "contorno some de perto")
	# Não dá para salvar no meio da batalha.
	check_eq(main.call(&"save_to", "1"), ERR_BUSY, "sem save na batalha")
	check_eq(main.call(&"autosave"), ERR_BUSY, "sem autosave na batalha")


func test_orders_and_formations() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	GameState.rank = 4  # Sargento com muito mérito: manda em quase todos
	GameState.merit = 99
	main.call(&"start_battle", "campo_sorvale", true)
	b.select_squad(0)
	check(b.give_order(1) == "Carregar!", "carregar")
	check_eq(b.mine[0].order, WarRules.Order.CARREGAR, "infantaria carrega")
	check_eq(b.mine[1].order, WarRules.Order.SEGURAR, "os outros ficam")
	b.give_order(6)
	check_eq(b.mine[0].formation, WarRules.Formation.PAREDE, "parede de escudos")
	b.select_squad(1)
	b.give_order(7)
	check(not b.mine[1].fire_at_will, "segurar o fogo")
	b.select_squad(-1)
	b.give_order(3)
	for s: Squad in b.mine:
		if s.kind == WarRules.Kind.CAVALARIA:
			check(s.order != WarRules.Order.SEGUIR, "a cavalaria é do Sir Aldric")
		else:
			check_eq(s.order, WarRules.Order.SEGUIR, "os seus seguem você")
	# A infantaria carregando chega até o inimigo e a luta começa.
	b.select_squad(0)
	b.give_order(1)
	var start: Vector3 = b.mine[0].anchor
	await _frames(240)
	check(b.mine[0].anchor.distance_to(start) > 4.0, "a infantaria andou")


func test_battle_report_and_rewards() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	var player: Player = main.get_node("Player")
	var before: Vector3 = player.global_position
	GameState.rank = 1
	GameState.merit = 8
	var coins: int = GameState.coins
	main.call(&"start_battle", "campo_sorvale", true)
	b.player_kills = 3
	b.finish_now("venceu")
	check_eq(b.state, Battle.State.OUTRO, "fim com a tropa comemorando")
	await _frames(int(Battle.OUTRO_TIME * 60.0) + 10)
	check(not b.is_busy(), "acabou")
	check(b.soldiers.is_empty() and b.stage == null, "desmontou tudo")
	check(player.global_position.distance_to(before) < 1.0, "voltou para onde estava")
	check(not player.in_fight, "fora de luta")
	check_eq(String(GameState.battles.get("campo_sorvale", "")), "venceu", "vitória anotada")
	check(GameState.coins > coins, "parte do saque")
	check_eq(GameState.rank, 2, "promovido a Veterano")
	var hud: BattleHud = main.find_child("BattleHud", true, false)
	check(hud.visible and (hud.find_child("Report", true, false) as Control).visible, "relatório na tela")
	(hud.find_child("Continue", true, false) as Button).pressed.emit()
	check(not GameState.paused, "volta ao jogo")


func test_siege_phases() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	GameState.rank = 4
	GameState.merit = 99
	main.call(&"start_battle", "cerco_rocabrava", true)
	check_eq(b.siege_phase, WarRules.SiegePhase.APROXIMACAO, "fase 1")
	var ram: Squad = b.mine[2]
	check_eq(ram.kind, WarRules.Kind.ARIETE, "F3 é o aríete")
	var z0: float = b.ram_z
	await _frames(60)
	check_eq(b.ram_z, z0, "sem ordem o aríete fica")
	# Quem defende a muralha está lá em cima.
	var on_wall: int = 0
	for u: BattleSoldier in b.soldiers:
		if u.side == 1 and u.on_wall and u.global_position.y > Battle.ORIGIN.y + BattleStage.WALL_H - 0.1:
			on_wall += 1
	check(on_wall >= 10, "defensores na muralha (%d)" % on_wall)
	b.select_squad(2)
	b.give_order(1)
	await _frames(120)
	check(b.ram_z < z0, "o aríete anda empurrado")
	# Pula até o portão: fase 2, e as pancadas derrubam o portão.
	b.ram_z = BattleStage.WALL_HALF + 3.7
	var ci: int = 0
	for m: BattleSoldier in ram.alive():
		m.global_position = b._ram_slot(ci)
		m._pos_valid = false
		ci += 1
	await _frames(30)
	check_eq(b.siege_phase, WarRules.SiegePhase.PORTAO, "fase 2 no portão")
	b.gate_hp = 1.0
	await _frames(int(WarRules.RAM_SWING_TIME * 60.0) + 30)
	check(b.gate_hp <= 0.0, "o portão caiu")
	await _frames(int(Battle.CUT_TIME * 60.0) + 20)
	check_eq(b.siege_phase, WarRules.SiegePhase.PRACA, "fase 3: a praça")
	var wall_left: int = 0
	var garrison: int = 0
	for u: BattleSoldier in b.soldiers:
		if u.side == 1 and u.on_wall and u.is_fighting():
			wall_left += 1
		if u.squad != null and u.squad.id == &"g_guarnicao":
			garrison += 1
	check_eq(wall_left, 0, "a muralha fica para trás")
	check_eq(garrison, 18, "a guarnição espera na praça")
	var player: Player = main.get_node("Player")
	check(player.global_position.z < Battle.ORIGIN.z, "você está do lado de dentro")
	# Tomar a praça termina o cerco.
	b.capture = 1.0
	await _frames(3)
	check_eq(b.result, "venceu", "Rocabrava tomada")


func test_war_table_in_camp() -> void:
	var main: Node = _main()
	await _frames(2)
	var j: Journey = main.get_node(^"Journey")
	j.enter_region(&"acampamento")
	await _frames(2)
	var player: Player = main.get_node("Player")
	player.global_position = j.region.to_global(j.region.war_spot) + Vector3(0, 0.1, 0.5)
	await _frames(2)
	check_eq(j.prompt_text(), RegionStage.WAR_LABEL, "prompt da mesa de guerra")
	check(j.interact(), "E abre a mesa")
	var war: WarCouncilScreen = main.find_child("WarCouncilScreen", true, false)
	check(war.visible and GameState.paused, "mesa aberta com o jogo parado")
	var hire: Button = war.find_child("Recrutar_infantaria", true, false)
	GameState.coins = 100
	war.refresh()
	hire = war.find_child("Recrutar_infantaria", true, false)
	hire.pressed.emit()
	check_eq(Troops.count(), 1, "recrutou pela mesa")
	main.call(&"set_war_open", false)
	# Sem hora marcada: chamou, vai, mesmo de noite.
	GameState.minute = 22.0 * 60.0
	_open_war()
	check(Battle.start_block("campo_sorvale").is_empty(), "de noite também, se o exército chamou")
	GameState.reset()
	GameState.minute = 9.0 * 60.0
	check(not Battle.start_block("campo_sorvale").is_empty(), "sem alistar não")


# ---------------------------------------------------------------- mudanças do usuário

func test_war_comes_in_its_own_time() -> void:
	GameState.war = {}
	GameState.merit = 5
	Campaign.ensure()
	check(not Campaign.is_open(Campaign.INVASION), "no começo, nada de batalha")
	check(not Battle.start_block(Campaign.INVASION).is_empty(), "sem invasão não se luta")
	check(not Battle.start_block(Campaign.SIEGE).is_empty(), "sem vencer em Sorvale, nada de cerco")
	var wait: float = Campaign.opens_at(Campaign.INVASION) - Campaign.now_abs()
	check(wait >= Calendar.MINUTES_PER_DAY, "a coluna leva dias para chegar")
	# O tempo passa até Graumark chegar: o Marechal chama.
	var heard: Array[String] = []
	var catch: Callable = func(t: String) -> void: heard.append(t)
	EventBus.world_notice.connect(catch)
	GameState.advance_minutes(wait + 61.0)
	check(Campaign.is_open(Campaign.INVASION), "invasão: o exército chama")
	check(heard.any(func(t: String) -> bool: return t.contains("Toque de reunir")), "aviso do toque de reunir")
	check(Battle.start_block(Campaign.INVASION).is_empty(), "agora dá para lutar")
	# Ninguém apareceu: a batalha acontece sem você e custa mérito.
	GameState.advance_minutes(Campaign.WINDOW_HOURS[Campaign.INVASION] * 60.0 + 60.0)
	EventBus.world_notice.disconnect(catch)
	check(not Campaign.is_open(Campaign.INVASION), "a janela fechou")
	check(heard.any(func(t: String) -> bool: return t.contains("sem você")), "lutaram sem você")
	check_eq(GameState.merit, 4, "o Marechal deu pela falta")
	check(Campaign.opens_at(Campaign.INVASION) > Campaign.now_abs(), "a próxima invasão já tem data")
	# Vencer em Sorvale abre o cerco 2 dias depois; tomar Rocabrava encerra.
	GameState.war["siege_at"] = -1.0
	Campaign.after_battle(Campaign.INVASION, "venceu")
	var siege: float = Campaign.opens_at(Campaign.SIEGE)
	check(siege > Campaign.now_abs() + Calendar.MINUTES_PER_DAY, "o contra-ataque sai depois")
	Campaign.after_battle(Campaign.SIEGE, "venceu")
	check(bool(GameState.war["rocabrava"]), "Rocabrava retomada")
	check_eq(Campaign.opens_at(Campaign.SIEGE), -1.0, "não tem outro cerco")
	# O save guarda a guerra.
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(d, sheet)
	check(bool(GameState.war.get("rocabrava", false)), "a guerra volta do save")


func test_command_goes_by_rank_and_merit() -> void:
	check(WarRules.outranks(4, 10, 3, 50), "patente mais alta manda")
	check(WarRules.outranks(4, 31, 4, 30), "mesma patente: mais mérito manda")
	check(not WarRules.outranks(4, 30, 4, 30), "empate não tira o comando")
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	GameState.rank = 1
	GameState.merit = 6
	main.call(&"start_battle", "campo_sorvale", true)
	var band: Squad = b.mine[3]
	check(band.is_player_band and b.player_commands(band), "a sua lança é sua")
	for i: int in 3:
		check(not b.player_commands(b.mine[i]), "%s tem oficial acima de você" % b.mine[i].label)
	check(b.select_squad(0).contains("Sargento Brunn"), "F1: quem manda é o sargento")
	check_eq(b.give_order(4), "Ninguém para ouvir a ordem.", "F1 recusado: a ordem não vira para todos")
	check(band.order != WarRules.Order.RECUAR, "a sua lança não recuou por engano")
	b.select_squad(-1)
	b.give_order(1)
	check_eq(band.order, WarRules.Order.CARREGAR, "F5 vale para os seus")
	check(b.mine[1].order != WarRules.Order.CARREGAR, "os arqueiros não ouvem você")
	# O Marechal manda nos outros: a infantaria sai sozinha.
	b.elapsed = 20.0
	b._marshal_general(1.0)
	check_eq(b.mine[0].order, WarRules.Order.CARREGAR, "o Marechal soltou a infantaria")
	b.cleanup()
	# Sargento com muito mérito: manda em infantaria e arqueiros, não no cavaleiro.
	GameState.rank = 4
	GameState.merit = 31
	_open_war()
	main.call(&"start_battle", "campo_sorvale", true)
	check(b.player_commands(b.mine[0]) and b.player_commands(b.mine[1]), "agora você manda neles")
	check(not b.player_commands(b.mine[2]), "a cavalaria é do Sir Aldric")


func test_ride_after_rank_and_merit() -> void:
	GameState.rank = 1
	Campaign.set_ride(true)
	check(not Campaign.can_ride() and not Campaign.rides(), "no começo, a pé")
	GameState.rank = 2
	GameState.merit = Campaign.RIDE_VETERAN_MERIT
	check(Campaign.can_ride(), "veterano com muito mérito pode ir a cavalo")
	GameState.rank = 3
	GameState.merit = 0
	check(Campaign.can_ride(), "cabo pode ir a cavalo")
	Campaign.set_ride(true)
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	var player: Player = main.get_node("Player")
	main.call(&"start_battle", "campo_sorvale", true)
	check(player.is_mounted(), "na batalha a cavalo (emprestado da Companhia)")
	b.cleanup()
	check(not player.is_mounted(), "desce no fim")
	Campaign.set_ride(false)
	_open_war()
	main.call(&"start_battle", "campo_sorvale", true)
	check(not player.is_mounted(), "escolheu ir a pé")


## Revisão do PR 11: o cavalo não atropela os seus, a batalha em curso não é
## resolvida "sem você", e quem sobe a escada fica fora da pedra.
func test_mounted_battle_guards() -> void:
	GameState.rank = 3
	Campaign.set_ride(true)
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	var player: Player = main.get_node("Player")
	main.call(&"start_battle", "campo_sorvale", true)
	check(player.is_mounted(), "a cavalo")
	check_eq(Campaign.active, Campaign.INVASION, "a batalha em curso fica marcada")
	# Um aliado e um inimigo bem na frente do cavalo, a galope.
	var h: Horse = player.mount
	h.speed = HorseRules.TRAMPLE_SPEED + 4.0
	var ally: BattleSoldier = b.mine[0].alive()[0]
	var foe: BattleSoldier = null
	for u: BattleSoldier in b.soldiers:
		if u.side == 1 and u.fighter != null and not u.fighter.is_down():
			foe = u
			break
	check(ally.fighter.is_ally(player.fighter), "aliado é do mesmo lado")
	check(not foe.fighter.is_ally(player.fighter), "Graumark não")
	for u: BattleSoldier in [ally, foe]:
		u.global_position = h.global_position + h.forward() * 1.0
		u.fighter.health = u.fighter.max_health
	var ally_hp: float = ally.fighter.health
	var foe_hp: float = foe.fighter.health
	player._trample(h)
	check_eq(ally.fighter.health, ally_hp, "o cavalo não atropela os seus")
	check(foe.fighter.health < foe_hp, "mas atropela Graumark")
	# O relógio passa do fim da janela durante a luta: nada de "sem você".
	var merit: int = GameState.merit
	var heard: Array[String] = []
	var catch: Callable = func(t: String) -> void: heard.append(t)
	EventBus.world_notice.connect(catch)
	GameState.advance_minutes(Campaign.WINDOW_HOURS[Campaign.INVASION] * 60.0 + 120.0)
	EventBus.world_notice.disconnect(catch)
	check(not heard.any(func(t: String) -> bool: return t.contains("sem você")), "não lutaram sem você")
	check_eq(GameState.merit, merit, "sem perder mérito por uma batalha em que você está")
	b.cleanup()
	check_eq(Campaign.active, "", "fim da batalha libera")
	check_eq(player.fighter.team, -1, "fora da batalha o jogador não tem lado")
	# Escada: o caminho todo fica fora da muralha até chegar no alto.
	for li: int in 2:
		var low: Vector3 = BattleStage.climb_foot(li)
		var high: Vector3 = BattleStage.climb_rail_top(li)
		for k: int in 11:
			var p: Vector3 = low.lerp(high, k / 10.0)
			check(p.z > BattleStage.WALL_HALF, "escada %d, %d%%: fora da pedra (z=%.2f)" % [li, k * 10, p.z])
		check(absf(high.y - BattleStage.WALL_H) < 0.2, "o alto da escada está no adarve")
