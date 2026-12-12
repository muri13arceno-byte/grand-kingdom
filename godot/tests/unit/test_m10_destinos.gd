extends TestCase
## Testes do M10 (Destinos): fama e honra, escolha do fim, morte na batalha,
## textos da crônica, a página do destino em gravura, ajuda (H), opções de
## acessibilidade, sons (espadas, cascos, gritos) com limite e legendas, e a
## luz/neblina de cada região.

const MAIN: String = "res://scenes/main.tscn"
const SETTINGS_TEST: String = "user://settings_testes.cfg"

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())
	GameState.set_flag(&"alistado", true)
	GameState.minute = 9.0 * 60.0
	GameSettings.use_path(SETTINGS_TEST)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST))
	GameSettings.use_path(SETTINGS_TEST)


func after_each() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			var b: Battle = n.get_node_or_null(^"Battle") as Battle
			if b != null and b.is_busy():
				b.cleanup()
			n.queue_free()
	_nodes.clear()
	await tree.process_frame
	tree.root.content_scale_factor = 1.0
	tree.root.disable_3d = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST))
	GameSettings.use_path(GameSettings.PATH)
	PlayerModel.clear_body_cache()
	Campaign.active = ""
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
		await tree.process_frame


## As duas batalhas chamando agora (como nos testes do M9).
func _open_war() -> void:
	Campaign.ensure()
	GameState.war["invasion_at"] = Campaign.now_abs() - 60.0
	GameState.war["siege_at"] = Campaign.now_abs() - 60.0


func _m(fame: int, honor: int, wealth: int, rank: int, alive: bool = true, war: bool = false, povo: int = 0) -> Dictionary:
	return {"fame": fame, "honor": honor, "wealth": wealth, "rank": rank, "alive": alive, "war_won": war, "povo": povo}


# ---------------------------------------------------------------- regras do destino

func test_each_ending_has_a_path() -> void:
	check_eq(Destiny.pick(_m(80, 45, 100, 4, true, true)), &"lorde", "de camponês a lorde")
	check_eq(Destiny.pick(_m(80, 45, 100, 4, true, false)), &"cavaleiro", "sem Rocabrava não vira lorde")
	check_eq(Destiny.pick(_m(45, 20, 0, 3)), &"cavaleiro", "cavaleiro")
	check_eq(Destiny.pick(_m(60, 0, 420, 2)), &"mercenario", "mercenário lendário")
	check_eq(Destiny.pick(_m(10, 5, 520, 1)), &"mercador", "mercador")
	check_eq(Destiny.pick(_m(20, 30, 40, 1, true, false, 40)), &"heroi_povo", "herói do povo")
	check_eq(Destiny.pick(_m(10, 5, 20, 1)), &"veterano", "o resto volta ao arado")
	check_eq(Destiny.pick(_m(40, 20, 30, 2, false)), &"martir", "mártir em batalha")
	check_eq(Destiny.pick(_m(5, -10, 5, 0, false)), &"vala", "morto sem honra")
	check_eq(Destiny.pick(_m(90, -60, 900, 4, true, true)), &"fora_da_lei", "sem honra, nem a fama salva")
	for id: StringName in Destiny.ENDINGS:
		check(not Destiny.title(id).is_empty() and not Destiny.tagline(id).is_empty(), "título e frase: %s" % id)


func test_measures_come_from_the_game() -> void:
	GameState.coins = 120
	GameState.own_horse = {"base": 300}
	GameState.fame = 30
	GameState.honor = -5
	GameState.rank = 2
	var m: Dictionary = Destiny.measures()
	check_eq(int(m["wealth"]), 420, "riqueza conta o cavalo")
	check_eq(int(m["fame"]), 30, "fama")
	check_eq(int(m["honor"]), -5, "honra")
	check(bool(m["alive"]), "vivo")
	GameState.add_fame(500)
	GameState.add_honor(-500)
	check_eq(GameState.fame, Destiny.FAME_MAX, "fama tem teto")
	check_eq(GameState.honor, Destiny.HONOR_MIN, "honra tem chão")
	check_eq(Destiny.ledger().size(), 5, "cinco linhas no livro do destino")


func test_honor_and_fame_follow_what_you_do() -> void:
	# Pego roubando.
	Crime.punish([] as Array[String], 10, null)
	check_eq(GameState.honor, -10, "roubo pego tira honra")
	# Dar comida a desertores.
	GameState.inventory.add(&"pao")
	var enc: Dictionary = {"kind": "desertores", "a": &"aldermarch", "b": &"vau_cinzento"}
	Encounters.resolve(enc, "comida", false)
	check_eq(GameState.honor, -6, "dar comida devolve honra")
	# Promoção dá fama.
	var f0: int = GameState.fame
	GameState.promote(4)
	check_eq(GameState.fame, f0 + 5, "promoção espalha o nome")
	# Batalha vencida: fama, honra e abates.
	var f1: int = GameState.fame
	var h1: int = GameState.honor
	Battle.apply_report({"id": "campo_sorvale", "result": "venceu", "kills": 4, "fallen": [], "troop_kills": {}})
	check_eq(GameState.fame, f1 + 8 + 4, "vitória e abates")
	check_eq(GameState.honor, h1 + 2, "lutou do lado certo")
	# Faltar à batalha.
	var h2: int = GameState.honor
	Campaign._fought_without_you(Campaign.INVASION)
	check_eq(GameState.honor, h2 - 5, "faltar à batalha tira honra")


func test_save_keeps_fame_and_honor() -> void:
	GameState.fame = 42
	GameState.honor = -17
	var d: Dictionary = GameState.to_dict()
	GameState.from_dict(d, GameState.sheet)
	check_eq(GameState.fame, 42, "fama no save")
	check_eq(GameState.honor, -17, "honra no save")
	d.erase("fame")
	d.erase("honor")
	GameState.from_dict(d, GameState.sheet)
	check_eq(GameState.fame, 0, "save antigo: fama zero")
	check_eq(GameState.honor, 0, "save antigo: honra zero")
	d["fame"] = 999
	d["honor"] = "muita"
	GameState.from_dict(d, GameState.sheet)
	check_eq(GameState.fame, Destiny.FAME_MAX, "fama do save limitada")
	check_eq(GameState.honor, 0, "honra com tipo errado vira zero")


func test_death_chance_grows_with_grave_wounds() -> void:
	var w: Wounds = Wounds.new()
	var base: float = Destiny.death_chance(w, 0)
	check(is_equal_approx(base, Destiny.DEATH_BASE), "sem ferida grave: chance pequena")
	w.add({"kind": &"corte", "part": &"tronco", "grave": true, "bleed": 1.0, "bandaged": false, "treated": false, "infection": 0.0, "heal": 0.0})
	var one: float = Destiny.death_chance(w, 0)
	check(one > base, "ferida grave aumenta")
	check(Destiny.death_chance(w, 3) > one, "quem já caiu tem menos sorte")
	check(Destiny.death_chance(w, 0, &"dente_lobo") < one, "o dente de lobo ajuda um pouco")
	for i: int in 6:
		w.add({"kind": &"corte", "part": &"braco", "grave": true, "bleed": 1.0, "bandaged": false, "treated": false, "infection": 0.0, "heal": 0.0})
	check(is_equal_approx(Destiny.death_chance(w, 9), Destiny.DEATH_MAX), "nunca é certeza")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var died: bool = Destiny.roll_death(w, "campo_sorvale", rng)
	check_eq(int(GameState.get_flag(&"quedas_guerra", 0)), 1, "a queda conta")
	check_eq(GameState.has_flag(&"morreu"), died, "morte marcada só se morreu")
	if died:
		check_eq(Destiny.current() in [&"martir", &"vala"], true, "morto vira mártir ou vala")


func test_chronicle_uses_the_player_story() -> void:
	GameState.rank = 4
	GameState.war["rocabrava"] = true
	for id: StringName in Destiny.ENDINGS:
		var t: String = Destiny.chronicle(id)
		check(t.length() > 120, "texto de verdade: %s" % id)
		check(t.contains("Murilo"), "usa o nome: %s" % id)
		check(not t.contains("%"), "sem marcador sobrando: %s" % id)
	check(Destiny.chronicle(&"lorde").contains("Senhor"), "lorde")
	var s: CharacterSheet = CharacterOptions.murilo()
	s.sex = &"feminino"
	s.first_name = "Alda"
	GameState.sheet = s
	check(Destiny.chronicle(&"lorde").contains("Senhora"), "no feminino")
	check(Destiny.chronicle(&"cavaleiro").contains("Alda"), "nome da personagem")


# ---------------------------------------------------------------- a página do destino

func test_destiny_page_draws_every_ending() -> void:
	var main: Node = _main()
	await _frames(2)
	var page: DestinyScreen = main.get(&"_destiny")
	for id: StringName in Destiny.ENDINGS:
		main.call(&"open_destiny", &"aposentar", id)
		await _frames(1)
		check(page.visible, "página aberta: %s" % id)
		check_eq(page.ending, id, "fim pedido")
		check_eq(page.diorama.scene_id, Destiny.scene_of(id), "cena da gravura")
		check(page.diorama.camera != null, "câmera da gravura")
		if id != &"martir":
			check(page.diorama.hero != null, "o protagonista está na gravura: %s" % id)
		check((page.find_child("Engraving", true, false) as TextureRect).material is ShaderMaterial, "shader de gravura")
		check_eq((page.find_child("Ledger", true, false) as GridContainer).get_child_count(), 10, "livro com 5 linhas")
		check(not (page.find_child("Continue", true, false) as Button).visible, "espada pendurada não continua")
		check(GameState.paused, "o jogo para")
		check(tree.root.disable_3d, "o mundo atrás não é desenhado")
		page.close()
		check(not tree.root.disable_3d, "o mundo volta")
	# Os figurantes da gravura não viram alvo de ninguém.
	for f: Node in tree.get_nodes_in_group(Fighter.GROUP):
		check(not page.is_ancestor_of(f), "lutador da gravura fora do grupo de alvos")


func test_death_in_battle_ends_the_story() -> void:
	var main: Node = _main()
	await _frames(2)
	GameState.set_flag(&"morreu", true)
	main.call(&"_on_battle_finished", {"id": "campo_sorvale", "title": "Campo", "result": "perdeu", "kills": 0,
		"lost": [10, 3], "fallen": [], "troop_kills": {}, "player_fell": true, "player_died": true})
	var page: DestinyScreen = main.get(&"_destiny")
	check(page.visible, "a última página")
	check_eq(page.mode, &"morte", "modo morte")
	check(page.ending == &"martir" or page.ending == &"vala", "fim de quem morreu")
	check(not (page.find_child("Continue", true, false) as Button).visible, "morto não continua")
	var hud: BattleHud = main.find_child("BattleHud", true, false)
	check(not hud.is_report_open(), "sem relatório da batalha")


func test_war_end_opens_destiny_after_the_report() -> void:
	var main: Node = _main()
	await _frames(2)
	Campaign.ensure()
	main.call(&"_on_battle_finished", {"id": "cerco_rocabrava", "title": "Cerco", "result": "venceu", "kills": 2,
		"lost": [8, 20], "fallen": [], "troop_kills": {}, "player_fell": false, "player_died": false})
	check(bool(GameState.war.get("rocabrava", false)), "Rocabrava retomada")
	var hud: BattleHud = main.find_child("BattleHud", true, false)
	check(hud.is_report_open(), "primeiro o relatório")
	(hud.find_child("Continue", true, false) as Button).pressed.emit()
	var page: DestinyScreen = main.get(&"_destiny")
	check(page.visible and page.mode == &"fim_guerra", "depois o fim da guerra")
	check(GameState.has_flag(&"fim_guerra_visto"), "só uma vez")
	var cont: Button = page.find_child("Continue", true, false) as Button
	check(cont.visible, "dá para seguir jogando")
	cont.pressed.emit()
	check(not page.visible and not GameState.paused, "de volta ao jogo")


func test_retire_from_the_war_table() -> void:
	var main: Node = _main()
	await _frames(2)
	main.call(&"set_war_open", true)
	var war: WarCouncilScreen = main.get(&"_war")
	var retire: Button = war.find_child("Retire", true, false) as Button
	retire.pressed.emit()
	var page: DestinyScreen = main.get(&"_destiny")
	check(not page.visible, "o primeiro clique só pergunta")
	retire.pressed.emit()
	check(page.visible and page.mode == &"aposentar", "espada pendurada")
	check(not war.visible, "a mesa fecha")


func test_battle_fall_can_kill() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	var player: Player = main.get_node("Player")
	_open_war()
	main.call(&"start_battle", "campo_sorvale", true)
	check(b.is_busy(), "batalha começou")
	# Cinco feridas graves abertas: a chance chega no máximo.
	for i: int in 5:
		player.fighter.wounds.add({"kind": &"corte", "part": &"tronco", "grave": true, "bleed": 0.0,
			"bandaged": true, "treated": false, "infection": 0.0, "heal": 0.0})
	player.fighter.health = 0.0
	player.fighter._set_state(Fighter.State.DOWN)
	b._check_end()
	check(b.player_fell, "caiu")
	check_eq(b.report().get("player_died"), GameState.has_flag(&"morreu"), "o relatório diz o mesmo que o estado")
	check_eq(int(GameState.get_flag(&"quedas_guerra", 0)), 1, "queda contada")
	b.cleanup()


# ---------------------------------------------------------------- ajuda e opções

func test_help_replaces_the_key_list() -> void:
	var main: Node = _main()
	await _frames(2)
	check(not (main.get_node("UI/Help/Keys") as Control).visible, "lista fixa escondida")
	check((main.get_node("UI/Help/Mode") as Control).visible, "a câmera continua escrita")
	var hint: Button = main.find_child("HelpHint", true, false) as Button
	check(hint != null and hint.text.contains("H"), "botão de ajuda na tela")
	hint.pressed.emit()
	var help: HelpScreen = main.get(&"_help")
	check(help.visible and GameState.paused, "ajuda aberta e jogo parado")
	for t: String in ["Andar e câmera", "Combate a pé", "A cavalo", "Batalha", "Viagem"]:
		check(help.section_titles().has(t), "seção %s" % t)
	main.call(&"set_help_open", false)
	check(not help.visible and not GameState.paused, "fecha e volta")
	help.refresh(true, false)
	var first: Label = help.find_children("*", "Label", true, false)[1] as Label
	check(first.text.begins_with("Batalha"), "na batalha, as ordens vêm primeiro")
	check(InputMap.has_action(&"help"), "tecla H")


func test_options_are_saved_and_applied() -> void:
	var main: Node = _main()
	await _frames(2)
	main.call(&"set_menu_open", true)
	(main.find_child("Options", true, false) as Button).pressed.emit()
	var opt: OptionsScreen = main.get(&"_options")
	check(opt.visible, "opções abertas pelo menu")
	(opt.find_child("TextSize", true, false) as OptionButton).item_selected.emit(2)
	check(is_equal_approx(tree.root.content_scale_factor, GameSettings.TEXT_SCALES[2]), "texto muito grande")
	(opt.find_child("Captions", true, false) as CheckButton).toggled.emit(true)
	(opt.find_child("InvertY", true, false) as CheckButton).toggled.emit(true)
	(opt.find_child("Sensitivity", true, false) as HSlider).value = 150.0
	(opt.find_child("VolumeFx", true, false) as HSlider).value = 40.0
	# Relê do arquivo.
	GameSettings.use_path(SETTINGS_TEST)
	check(GameSettings.sound_captions(), "legendas salvas")
	check(GameSettings.invert_y(), "eixo invertido salvo")
	check(is_equal_approx(GameSettings.look_sensitivity(), 1.5), "sensibilidade salva")
	check(is_equal_approx(GameSettings.volume(&"efeitos"), 0.4), "volume dos efeitos salvo")
	check_eq(GameSettings.text_size(), 2, "tamanho do texto salvo")
	check(is_equal_approx(CameraRig._y_sign(), -1.0), "câmera inverte")
	var idx: int = AudioServer.get_bus_index(Sfx.BUS)
	check(idx >= 0 and is_equal_approx(AudioServer.get_bus_volume_db(idx), linear_to_db(0.4)), "volume aplicado no barramento")
	main.call(&"set_options_open", false)
	check(not opt.visible, "volta ao menu")


# ---------------------------------------------------------------- sons

func test_sound_files_exist_and_are_limited() -> void:
	for set_name: String in Sfx.SETS:
		check(Sfx.has_set(set_name), "som %s carregado" % set_name)
		for i: int in Sfx.SETS[set_name]:
			check(ResourceLoader.exists("%s%s_%d.wav" % [Sfx.DIR, set_name, i + 1]), "arquivo %s_%d" % [set_name, i + 1])
	var main: Node = _main()
	await _frames(3)
	var player: Player = main.get_node("Player")
	var at: Vector3 = player.global_position
	var before: int = Sfx.played
	var ok: int = 0
	for i: int in 20:
		if Sfx.play_at("espada_choque", at):
			ok += 1
	check_eq(ok, Sfx.MAX_IN_WINDOW["espada_choque"], "limite de toques por janela (batalha não vira barulho)")
	check_eq(Sfx.played - before, ok, "contou os toques")
	check(not Sfx.play_at("golpe_corpo", at + Vector3(0, 0, Sfx.MAX_DISTANCE * 3.0)), "longe demais não toca")


func test_captions_follow_the_option() -> void:
	var main: Node = _main()
	await _frames(3)
	var caps: SoundCaptions = main.get(&"_captions")
	var player: Player = main.get_node("Player")
	GameSettings.set_sound_captions(false)
	Sfx._caption_at.clear()
	Sfx._recent.clear()
	Sfx.play_at("grito_guerra", player.global_position)
	check(caps.lines().is_empty(), "sem legenda com a opção desligada")
	GameSettings.set_sound_captions(true)
	Sfx._recent.clear()
	Sfx.play_at("grito_guerra", player.global_position)
	check(caps.lines().has("[Gritos de guerra]"), "legenda do grito")


func test_combat_and_hooves_make_noise() -> void:
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	_nodes.append(holder)
	var cam: Camera3D = Camera3D.new()
	holder.add_child(cam)
	cam.make_current()
	var a: Node3D = Node3D.new()
	holder.add_child(a)
	var fa: Fighter = Fighter.new()
	a.add_child(fa)
	var b: Node3D = Node3D.new()
	b.position = Vector3(0, 0, 1.0)
	holder.add_child(b)
	var fb: Fighter = Fighter.new()
	b.add_child(fb)
	await _frames(1)
	Sfx._recent.clear()
	var before: int = Sfx.played
	fb.hit_taken.emit(fa, CombatRules.Result.BLOCKED, 0, CombatRules.DmgType.CUT)
	check(Sfx.played == before + 1 and Sfx.last == "espada_choque", "bloqueio sem escudo: lâmina na lâmina")
	fb.hit_taken.emit(fa, CombatRules.Result.HIT, 12, CombatRules.DmgType.CUT)
	check_eq(Sfx.last, "golpe_corpo", "golpe que entra")
	fa.attack_resolved.emit(null, CombatRules.Result.MISS, 0)
	check_eq(Sfx.last, "golpe_vento", "golpe no vento")
	var h: HorseModel = HorseModel.new()
	h.position = Vector3(2, 0, 0)
	holder.add_child(h)
	await _frames(1)
	for i: int in 120:
		h.animate(1.0 / 60.0, 3.4, HorseRules.Gait.TROT)
	check(h.hoof_falls >= 4, "cascos no trote (%d)" % h.hoof_falls)
	var quiet: HorseModel = HorseModel.new()
	quiet.hoof_sounds = false
	holder.add_child(quiet)
	await _frames(1)
	for i: int in 120:
		quiet.animate(1.0 / 60.0, 3.4, HorseRules.Gait.TROT)
	check_eq(quiet.hoof_falls, 0, "cavalo de enfeite fica quieto")


func test_battle_starts_with_horn_and_cries() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	Sfx._recent.clear()
	var before: int = Sfx.played
	_open_war()
	main.call(&"start_battle", "campo_sorvale", true)
	check(Sfx.played > before, "trompa e gritos no começo")
	b.cleanup()


# ---------------------------------------------------------------- luz e neblina

func test_regions_have_their_own_light_and_fog() -> void:
	var main: Node = _main()
	await _frames(2)
	var dn: DayNight = main.get_node("DayNight")
	dn.advance_time = false
	var dens: Dictionary = {}
	for r: StringName in [&"aldermarch", &"vau_cinzento", &"marco_velho", &"acampamento"]:
		GameState.region = r
		dn.snap()
		dens[r] = dn.env.fog_density
		check_eq(dn.mood_key, r, "clima do lugar %s" % r)
	check(float(dens[&"marco_velho"]) > float(dens[&"aldermarch"]), "a mata é mais fechada")
	check(float(dens[&"vau_cinzento"]) > float(dens[&"aldermarch"]), "névoa do rio")
	GameState.region = &"vau_cinzento"
	dn.snap()
	check(dn.env.fog_height_density > 0.0, "névoa rasteira no rio")
	Campaign.active = Campaign.SIEGE
	dn.snap()
	check_eq(dn.mood_key, &"batalha_cerco_rocabrava", "a batalha manda na luz")
	check(dn.env.adjustment_saturation < 1.0, "fumaça tira a cor")
	Campaign.active = ""
	# Troca suave: um quadro depois ainda está entre os dois.
	GameState.region = &"aldermarch"
	dn.snap()
	var clear: float = dn.env.fog_density
	GameState.region = &"marco_velho"
	dn.refresh(0.1)
	check(dn.env.fog_density > clear and dn.env.fog_density < float(dens[&"marco_velho"]), "não pula de uma vez")
	var half: Dictionary = RegionMood.blend(RegionMood.get_mood(&"aldermarch"), RegionMood.get_mood(&"marco_velho"), 0.5)
	check(is_equal_approx(float(half["fog"]), float(RegionMood.MOODS[&"marco_velho"]["fog"]) * 0.5), "mistura pela metade")


# ---------------------------------------------------------------- revisão do PR

func test_war_won_without_you_still_shows_the_end() -> void:
	var main: Node = _main()
	await _frames(2)
	Campaign.ensure()
	GameState.war["rocabrava"] = true  # o cerco venceu enquanto você viajava
	await _frames(3)
	var page: DestinyScreen = main.get(&"_destiny")
	check(page.visible and page.mode == &"fim_guerra", "a página do fim aparece sozinha")
	check(GameState.has_flag(&"fim_guerra_visto"), "uma vez só")


func test_fall_when_the_plaza_falls_is_counted() -> void:
	var main: Node = _main()
	await _frames(2)
	var b: Battle = main.get_node(^"Battle")
	var player: Player = main.get_node("Player")
	_open_war()
	main.call(&"start_battle", "cerco_rocabrava", true)
	check(b.is_busy(), "cerco começou")
	b.allow_death = true  # a rolagem é que soma a queda
	b.siege_phase = WarRules.SiegePhase.PRACA
	b.capture = 1.0
	player.fighter.health = 0.0
	player.fighter._set_state(Fighter.State.DOWN)
	b._check_end()
	check(b.player_fell, "a queda conta mesmo com a praça tomada")
	check_eq(int(GameState.get_flag(&"quedas_guerra", 0)), 1, "queda somada")
	check_eq(String(b.report().get("result")), "venceu", "a vitória continua")
	b.cleanup()


func test_help_fits_with_very_large_text_and_not_over_inventory() -> void:
	var main: Node = _main()
	await _frames(2)
	tree.root.content_scale_factor = GameSettings.TEXT_SCALES[2]
	main.call(&"set_help_open", true)
	await _frames(3)
	var help: HelpScreen = main.get(&"_help")
	var r: Rect2 = help.get_global_rect()
	var view: Rect2 = help.get_viewport_rect()
	check(view.encloses(r), "a ajuda cabe na tela com texto muito grande")
	main.call(&"set_help_open", false)
	main.call(&"set_inventory_open", true)
	main.call(&"set_help_open", true)
	check(not help.visible, "a ajuda não abre por cima do inventário")
	main.call(&"set_inventory_open", false)

