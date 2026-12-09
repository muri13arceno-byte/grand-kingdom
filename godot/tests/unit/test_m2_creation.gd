extends TestCase
## Testes do M2: ficha, regras da origem, save/load com slots e a tela de criação.

const TEST_DIR: String = "user://test_saves"
const CREATION: String = "res://scenes/creation/character_creation.tscn"
const TITLE: String = "res://scenes/menu/title_screen.tscn"
const MAIN: String = "res://scenes/main.tscn"
const MURILO_TRES: String = "res://data/characters/murilo_corvaz.tres"

var _nodes: Array[Node] = []


func _gs() -> Node:
	return tree.root.get_node(^"GameState")


func _saves() -> Node:
	return tree.root.get_node(^"SaveSystem")


func before_each() -> void:
	_gs().call("reset")
	_saves().set(&"base_dir", TEST_DIR)
	_saves().set(&"current_slot", "")
	_clear_dir()


func after_each() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	await tree.process_frame
	_clear_dir()
	_saves().set(&"base_dir", "user://saves")
	_gs().call("reset")
	tree.paused = false


func _clear_dir() -> void:
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for f: String in dir.get_files():
		dir.remove(f)


func _spawn(path: String, props: Dictionary = {}) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	for k: String in props:
		node.set(k, props[k])
	tree.root.add_child(node)
	_nodes.append(node)
	return node


func _random_sheet(seed_value: int) -> CharacterSheet:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var s: CharacterSheet = CharacterSheet.new()
	CharacterOptions.randomize_all(s, rng)
	return s


# ---------------------------------------------------------------- ficha

func test_sheet_survives_json() -> void:
	var s: CharacterSheet = _random_sheet(3)
	s.marks = [&"sardas", &"pinta"]
	var text: String = JSON.stringify(s.to_dict())
	var back: CharacterSheet = CharacterSheet.from_dict(JSON.parse_string(text))
	check_eq(JSON.stringify(back.to_dict()), JSON.stringify(s.to_dict()), "ficha depois do JSON:")


func test_sheet_ignores_wrong_types() -> void:
	var s: CharacterSheet = CharacterSheet.from_dict({"age": "velho", "marks": [1, "sardas"], "first_name": 5,
			"height": 0.3, "codigo_malicioso": "x"})
	check_eq(s.age, 16, "idade de tipo errado fica no padrão:")
	check_eq(s.marks, [&"sardas"] as Array[StringName], "só marcas em texto:")
	check_eq(s.first_name, "", "nome de tipo errado:")
	check(is_equal_approx(s.height, 0.3), "altura deveria ser lida")


func test_murilo_matches_the_lore_sheet() -> void:
	var m: CharacterSheet = CharacterOptions.murilo()
	var d: Dictionary = CharacterOptions.derive(m)
	check_eq(d["coins"], 7, "Murilo chega com 7 cobres:")
	check((d["items"] as Array).has("Faca de cortar pão"), "faltando a faca de pão")
	check((d["items"] as Array).has("Pingente de chama de ferro num cordão de couro"), "faltando o pingente")
	for skill: StringName in [&"esgrima", &"montaria", &"lideranca"]:
		check_eq(d["skills"][skill], 0, "%s do Murilo:" % skill)
	check(String(d["quest"]["title"]).contains("2 pratas"), "missão pessoal da mentira")
	check(CharacterOptions.story(m).begins_with("Murilo Corvaz, 16 anos, filho de camponeses de Valdória"),
			"frase de história: %s" % CharacterOptions.story(m))
	check(CharacterOptions.validate(m).is_empty(), "Murilo deveria ser válido: %s" % CharacterOptions.validate(m))


func test_murilo_tres_matches_preset() -> void:
	var res: CharacterSheet = load(MURILO_TRES) as CharacterSheet
	check(res != null, "CharacterSheet.tres do Murilo não carregou")
	if res != null:
		check_eq(res.to_dict(), CharacterOptions.murilo().to_dict(), "murilo_corvaz.tres:")


func test_eleven_steps_cover_every_field() -> void:
	check_eq(CharacterOptions.STEPS.size(), 11, "etapas:")
	var seen: Array[StringName] = []
	for st: Dictionary in CharacterOptions.STEPS:
		for field: StringName in st["fields"]:
			check(CharacterOptions.FIELDS_UI.has(field), "campo sem interface: %s" % field)
			check(CharacterSheet.FIELDS.has(field), "campo fora da ficha: %s" % field)
			seen.append(field)
	for field: StringName in CharacterSheet.FIELDS:
		check(seen.has(field), "campo da ficha sem etapa: %s" % field)


func test_option_lists_are_complete() -> void:
	for field: StringName in CharacterOptions.FIELDS_UI:
		var kind: String = CharacterOptions.FIELDS_UI[field]["kind"]
		if kind not in ["choice", "color", "multi"]:
			continue
		var ids: Array[StringName] = []
		for opt: Dictionary in CharacterOptions.options(field):
			check(not ids.has(opt["id"]), "id repetido em %s: %s" % [field, opt["id"]])
			ids.append(opt["id"])
			check(not String(opt.get("label", "")).is_empty(), "opção sem rótulo em %s" % field)
			if kind == "color":
				check(opt.get("color") is Color, "opção sem cor em %s" % field)
		check(ids.size() >= 2, "poucas opções em %s" % field)


func test_locks_fix_impossible_choices() -> void:
	var s: CharacterSheet = CharacterOptions.murilo()
	s.beard = &"cheia"
	s.sex = &"feminino"
	CharacterOptions.fix(s)
	check_eq(s.beard, &"nenhuma", "mulher sem barba:")
	check(CharacterOptions.lock_reason(s, &"fight_exp", &"veterano") != "", "16 anos não pode ser veterano")
	s.social_class = &"orfao"
	CharacterOptions.fix(s)
	check_eq(s.parents, &"ambos_mortos", "órfão sem pais:")
	s.keepsake = &"fita"
	s.siblings = 0
	CharacterOptions.fix(s)
	check(s.keepsake != &"fita", "fita da irmã exige irmãos")
	s.secret = &"letrado"
	CharacterOptions.fix(s)
	check(s.secret != &"letrado", "segredo de leitura exige o ofício leitura")


func test_random_sheets_are_always_valid() -> void:
	for i: int in 150:
		var s: CharacterSheet = _random_sheet(1000 + i)
		var problems: PackedStringArray = CharacterOptions.validate(s)
		check(problems.is_empty(), "ficha sorteada %d inválida: %s" % [i, problems])
		check(not CharacterOptions.story(s).is_empty(), "sem frase de história")


func test_origin_changes_the_start() -> void:
	var poor: CharacterSheet = CharacterOptions.murilo()
	var rich: CharacterSheet = CharacterOptions.murilo()
	rich.social_class = &"nobre"
	check(CharacterOptions.derive(rich)["coins"] > CharacterOptions.derive(poor)["coins"], "nobre tem mais moedas")
	check(CharacterOptions.derive(rich)["skills"][&"esgrima"] > 0, "nobre sabe esgrima")
	var enemy: CharacterSheet = CharacterOptions.murilo()
	enemy.kingdom = &"graumark"
	check(CharacterOptions.derive(enemy)["reputation"][&"valdoria"] < 0, "graumarkiano é malvisto em Valdória")
	var hungry: CharacterSheet = CharacterOptions.murilo()
	hungry.social_class = &"mercador"
	var before: int = CharacterOptions.derive(hungry)["coins"]
	hungry.reason = &"fome"
	check(CharacterOptions.derive(hungry)["coins"] < before, "fome tira moedas")


func test_validate_requires_names() -> void:
	var s: CharacterSheet = CharacterOptions.murilo()
	s.first_name = "  "
	s.family_name = ""
	check_eq(CharacterOptions.validate(s).size(), 2, "faltam nome e apelido:")


func test_money_text() -> void:
	check_eq(CharacterOptions.money_text(7), "7 cobres", "")
	check_eq(CharacterOptions.money_text(150), "1 prata e 50 cobres", "")
	check_eq(CharacterOptions.money_text(200), "2 pratas", "")


# ---------------------------------------------------------------- save/load

func test_save_and_load_slot() -> void:
	var gs: Node = _gs()
	var saves: Node = _saves()
	var s: CharacterSheet = _random_sheet(42)
	gs.call("start_new_game", s)
	gs.call("add_coins", 5)
	gs.call("set_flag", &"conheceu_dagan", true)
	gs.set(&"day", 4)
	gs.set(&"player_position", Vector3(1, 2, 3))
	var coins: int = gs.get(&"coins")
	check_eq(saves.call("save_slot", "2"), OK, "salvar:")
	check(saves.call("has_save", "2"), "save não existe")
	check_eq(saves.get(&"current_slot"), "2", "slot atual:")
	gs.call("reset")
	check_eq(saves.call("load_slot", "2"), OK, "carregar:")
	check_eq(JSON.stringify((gs.get(&"sheet") as CharacterSheet).to_dict()), JSON.stringify(s.to_dict()), "ficha carregada:")
	check_eq(gs.get(&"coins"), coins, "moedas:")
	check_eq(gs.get(&"day"), 4, "dia:")
	check(gs.call("get_flag", &"conheceu_dagan") == true, "flag perdida")
	check_eq(gs.get(&"player_position"), Vector3(1, 2, 3), "posição:")
	check_eq((gs.get(&"skills") as Dictionary).size(), CharacterOptions.SKILLS.size(), "habilidades:")
	var info: Dictionary = saves.call("slot_info", "2")
	check_eq(info["name"], s.full_name(), "nome no slot:")
	check_eq(saves.call("delete_slot", "2"), OK, "apagar:")
	check(not saves.call("has_save", "2"), "save deveria ter sumido")


func test_save_rejects_bad_requests() -> void:
	var saves: Node = _saves()
	check_eq(saves.call("save_slot", "1"), ERR_UNCONFIGURED, "sem jogo começado:")
	_gs().call("start_new_game", CharacterOptions.murilo())
	check_eq(saves.call("save_slot", "../fora"), ERR_INVALID_PARAMETER, "slot inválido:")
	check_eq(saves.call("load_slot", "3"), ERR_FILE_NOT_FOUND, "slot vazio:")


func _write(slot: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var f: FileAccess = FileAccess.open(TEST_DIR.path_join("slot_%s.json" % slot), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_old_save_is_migrated() -> void:
	var old: Dictionary = {"character": CharacterOptions.murilo().to_dict(), "coins": 12, "day": 3}
	_write("1", JSON.stringify(old))
	var migrated: Dictionary = _saves().call("read_slot", "1")
	check_eq(migrated["version"], SaveSystem.VERSION, "versão depois de migrar:")
	check_eq(_saves().call("load_slot", "1"), OK, "carregar save antigo:")
	check_eq(_gs().get(&"coins"), 12, "moedas do save antigo:")
	check_eq((_gs().get(&"sheet") as CharacterSheet).first_name, "Murilo", "ficha do save antigo:")
	check(not (_gs().get(&"skills") as Dictionary).is_empty(), "save antigo ganha habilidades da origem")


func test_newer_or_broken_save_is_refused() -> void:
	_write("1", JSON.stringify({"version": 99, "sheet": {}, "state": {}}))
	check_eq(_saves().call("load_slot", "1"), ERR_FILE_CORRUPT, "versão do futuro:")
	_write("2", "isto não é json {")
	check_eq(_saves().call("load_slot", "2"), ERR_FILE_CORRUPT, "arquivo quebrado:")
	_write("3", JSON.stringify({"version": 1, "sheet": [], "state": {}}))
	check_eq(_saves().call("load_slot", "3"), ERR_FILE_CORRUPT, "ficha de tipo errado:")
	_write("auto", JSON.stringify({"version": 1}))
	check_eq(_saves().call("load_slot", "auto"), ERR_FILE_CORRUPT, "save sem ficha nem estado:")
	var info: Dictionary = _saves().call("slot_info", "3")
	check(info["exists"] and not info["valid"], "save quebrado tem que poder ser apagado, mas não carregado")
	check(not info["newer"], "save quebrado não é de versão nova")
	check((_saves().call("slot_info", "1") as Dictionary)["newer"], "versão 99 aparece como versão mais nova")
	# Substituir um save de versão mais nova pede confirmação.
	_gs().call("start_new_game", CharacterOptions.murilo())
	check_eq(_saves().call("save_slot", "1"), ERR_ALREADY_EXISTS, "não substitui save mais novo sem confirmar:")
	check_eq(_saves().call("save_slot", "1", true), OK, "substitui com confirmação:")


func test_save_keeps_backup_during_swap() -> void:
	_gs().call("start_new_game", CharacterOptions.murilo())
	check_eq(_saves().call("save_slot", "1"), OK, "primeiro save:")
	# Simula a troca parada no meio: o save antigo virou .bak e o novo não entrou.
	DirAccess.rename_absolute(TEST_DIR.path_join("slot_1.json"), TEST_DIR.path_join("slot_1.json.bak"))
	check(_saves().call("has_save", "1"), "o .bak conta como save")
	_gs().call("reset")
	check_eq(_saves().call("load_slot", "1"), OK, "carregar pelo .bak:")
	check_eq(_saves().call("save_slot", "1"), OK, "salvar de novo:")
	check(not FileAccess.file_exists(TEST_DIR.path_join("slot_1.json.bak")), "o .bak some depois de um save bom")
	check_eq(_saves().call("delete_slot", "1"), OK, "apagar:")
	check(not _saves().call("has_save", "1"), "apagar leva o .bak junto")


# ---------------------------------------------------------------- telas

func test_creation_screen_flow() -> void:
	var c: Node = _spawn(CREATION, {"auto_start": false})
	await tree.process_frame
	check_eq((c.get(&"_step_buttons") as Array).size(), 11, "botões de etapa:")
	for i: int in 3:
		c.call("next_step")
	check_eq(c.get(&"step"), 3, "etapa depois de 3 próximos:")
	c.call("previous_step")
	check_eq(c.get(&"step"), 2, "etapa depois de voltar:")
	var sheet: CharacterSheet = c.get(&"sheet")
	c.call("set_field", &"sex", &"feminino")
	c.call("set_field", &"hair_style", &"longo")
	c.call("_rebuild_preview")
	var model: PlayerModel = c.get(&"_model")
	check(model.skeleton.get_node_or_null(^"Superhero_Female") != null, "prévia deveria trocar para o corpo feminino")
	check(model.skeleton.get_node_or_null(^"HeadAttachment/Hair") != null, "prévia sem cabelo")
	sheet.first_name = "Ada"
	sheet.family_name = "Cardo"
	c.call("go_to_step", 10)
	check(String((c.find_child("Sheet", true, false) as RichTextLabel).text).contains("Ada Cardo"), "ficha final sem o nome")
	check_eq(c.call("finish", "3"), OK, "terminar:")
	check(_saves().call("has_save", "3"), "terminar deveria salvar no espaço 3")
	check_eq((_gs().get(&"sheet") as CharacterSheet).full_name(), "Ada Cardo", "ficha no GameState:")


func test_creation_needs_a_name() -> void:
	var c: Node = _spawn(CREATION, {"auto_start": false})
	await tree.process_frame
	(c.get(&"sheet") as CharacterSheet).first_name = ""
	check_eq(c.call("finish", "1"), ERR_INVALID_DATA, "sem nome não termina:")
	check(not _saves().call("has_save", "1"), "não deveria salvar sem nome")
	check_eq(c.get(&"step"), 10, "volta para a ficha mostrando o erro:")


func test_random_button_changes_only_current_step() -> void:
	var c: Node = _spawn(CREATION, {"auto_start": false})
	await tree.process_frame
	c.call("go_to_step", 3)
	var sheet: CharacterSheet = c.get(&"sheet")
	var name_before: String = sheet.full_name()
	var changed: bool = false
	for i: int in 10:
		c.call("randomize_current")
		if sheet.kingdom != &"valdoria" or sheet.social_class != &"campones":
			changed = true
	check(changed, "Aleatório não mudou a origem")
	check_eq(sheet.full_name(), name_before, "Aleatório da origem não mexe no nome:")


func test_preview_shows_beard_and_marks() -> void:
	var s: CharacterSheet = CharacterOptions.murilo()
	s.age = 30
	s.beard = &"cheia"
	s.marks = [&"sardas", &"cicatriz_bochecha", &"pinta"]
	var m: PlayerModel = PlayerModel.new()
	m.sheet = s
	tree.root.add_child(m)
	_nodes.append(m)
	check(m.skeleton.get_node_or_null(^"HeadAttachment/Beard") != null, "faltando a barba")
	check(m.skeleton.get_node_or_null(^"ScarCheek") != null, "faltando a cicatriz")
	check(m.skeleton.get_node_or_null(^"Mole") != null, "faltando a pinta")
	check(m.skeleton.find_children("*Freckle*", "MeshInstance3D", false, false).size() > 5, "faltando sardas")
	var t0: int = Time.get_ticks_msec()
	s.beard = &"por_fazer"
	m.apply_sheet(s)
	var ms: int = Time.get_ticks_msec() - t0
	check(ms < 1500, "remontar a prévia demorou %d ms" % ms)
	print("        (remontar a prévia: %d ms)" % ms)


func test_title_screen_continue_and_slots() -> void:
	var t: Node = _spawn(TITLE, {"auto_start": false})
	await tree.process_frame
	check_eq(t.call("latest_slot"), "", "sem saves:")
	_gs().call("start_new_game", CharacterOptions.murilo())
	_saves().call("save_slot", "2")
	check_eq(t.call("latest_slot"), "2", "save mais recente:")
	_write("3", JSON.stringify({"version": 1, "saved_at": 9999999999, "sheet": [], "state": {}}))
	check_eq(t.call("latest_slot"), "2", "save quebrado mais novo não ganha:")
	_gs().call("reset")
	check_eq(t.call("load_game", "2"), OK, "carregar pelo título:")
	check_eq((_gs().get(&"sheet") as CharacterSheet).first_name, "Murilo", "ficha carregada:")


func test_pause_menu_saves_position() -> void:
	_gs().call("start_new_game", CharacterOptions.murilo())
	var main: Node = _spawn(MAIN)
	await tree.process_frame
	main.call("set_menu_open", true)
	check(tree.paused, "menu deveria pausar o jogo")
	check(_saves().call("has_save", "auto"), "abrir o menu faz autosave")
	_write("2", JSON.stringify({"version": 99, "sheet": {}, "state": {}}))
	check_eq(main.call("save_to", "2"), ERR_ALREADY_EXISTS, "primeiro clique só avisa:")
	main.call("set_menu_open", false)
	main.call("set_menu_open", true)
	check_eq(main.call("save_to", "2"), ERR_ALREADY_EXISTS, "fechar o menu cancela a confirmação:")
	check_eq(main.call("save_to", "2"), OK, "segundo clique seguido substitui:")
	_write("auto", JSON.stringify({"version": 99, "sheet": {}, "state": {}}))
	check_eq(main.call("autosave"), ERR_ALREADY_EXISTS, "autosave não apaga save mais novo:")
	check((main.get(&"_pause_status") as Label).text.contains("versão mais nova"), "menu avisa do autosave")
	check((main.get(&"_notice") as Label).visible, "aviso do autosave aparece também fora do menu")
	_write("3", "isto não é json {")
	main.call("_refresh_slots")
	check(((main.get(&"_slot_buttons") as Dictionary)["3"] as Button).text.contains("danificado"),
			"save quebrado aparece como danificado no menu")
	check_eq(main.call("save_to", "1"), OK, "salvar pelo menu:")
	var data: Dictionary = _saves().call("read_slot", "1")
	check(data["state"].has("position"), "save sem a posição do jogador")
	main.call("set_menu_open", false)
	check(not tree.paused, "fechar o menu despausa")
