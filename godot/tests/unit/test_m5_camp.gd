extends TestCase
## Testes do M5 na cena do jogo: conversar com o pessoal do acampamento (caixa
## com 4 falas, jogo parado), brigas pedidas pelas falas, diário e as regras das
## primeiras lições ligadas ao duelo e à briga do pátio.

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


func _press(action: StringName) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	var up: InputEventAction = InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func test_talk_to_the_friar_with_number_keys() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var camp: LevasCamp = main.get_node("LevasCamp")
	var player: Player = main.get_node("Player")
	player.global_position = LevasCamp.ODO_SPOT + Vector3(1.6, 0.1, -1.4)
	for i: int in 3:
		await tree.physics_frame
	check_eq(camp.nearest_talker(), "frei_odo", "perto do frei:")
	check(main.call("open_dialogue", "frei_odo"), "a conversa abre")
	var box: DialogueBox = main.get(&"_dialogue")
	check(box.visible, "caixa na tela")
	check(tree.paused, "o mundo para durante a conversa")
	var buttons: Array = box.find_children("Fala*", "Button", true, false)
	check_eq(buttons.size(), 4, "4 falas na tela:")
	check((buttons[1] as Button).text.contains("cinco cobres"), "a fala do suborno aparece")
	check(not (buttons[1] as Button).disabled, "7 cobres: dá para subornar")
	check((buttons[2] as Button).disabled, "ler a lista: trancado para o Murilo")
	check(not main.call("open_dialogue", "gamell"), "não abre duas conversas")
	_press(&"dialogue_1")
	await tree.process_frame
	check_eq(GameState.quest_state("alistamento"), "feita", "tecla 1 escolheu dar o nome:")
	check(box.visible, "o frei ainda fala")
	box.pick(3)
	check(not box.visible, "a conversa fecha")
	check(not tree.paused, "o mundo volta")
	main.call("open_dialogue", "gamell")
	box.pick(0)
	check_eq(GameState.quest_state("primeiras_licoes"), "ativa", "o sargento deu as ordens:")


func test_icons_can_be_hidden() -> void:
	var was: bool = GameSettings.dialogue_icons()
	var main: Node = _main()
	await tree.physics_frame
	var box: DialogueBox = main.get(&"_dialogue")
	GameSettings.set_dialogue_icons(true)
	main.call("open_dialogue", "frei_odo")
	var with_icons: int = box.find_children("*", "ImpactIcon", true, false).size()
	box.pick(3)
	GameSettings.set_dialogue_icons(false)
	main.call("open_dialogue", "frei_odo")
	await tree.process_frame
	var icons: Array = box.find_children("*", "ImpactIcon", true, false).filter(
		func(i: ImpactIcon) -> bool: return not i.is_queued_for_deletion())
	check(with_icons >= 6, "com ícones: %d" % with_icons)
	check(icons.all(func(i: ImpactIcon) -> bool: return i.kind == "cadeado"), "modo imersivo: só os cadeados ficam")
	box.pick(3)
	GameSettings.set_dialogue_icons(was)


func test_refusing_the_bed_tax_starts_a_real_fight() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var camp: LevasCamp = main.get_node("LevasCamp")
	var player: Player = main.get_node("Player")
	var hud: CombatHud = main.get(&"_hud")
	GameState.finish_quest("alistamento")
	player.global_position = LevasCamp.TIBALD_SPOT + Vector3(0, 0.1, -1.8)
	await tree.physics_frame
	main.call("open_dialogue", "tibald")
	var box: DialogueBox = main.get(&"_dialogue")
	box.pick(1)
	await tree.physics_frame
	check_eq(camp.phase, LevasCamp.Phase.FIGHT, "recusar a taxa vira briga:")
	check_eq(GameState.quest_state("taxa_de_cama"), "ativa", "missão começou:")
	check(camp.hob.active and camp.dick.active, "os dois Pell vêm")
	check(player.fighter.opponents.has(camp.hob.fighter), "você acerta os Pell")
	check(hud.foes.size() == 2, "o HUD mostra a briga")
	var yard: TrainingYard = main.get_node("TrainingYard")
	player.global_position = yard.dagan.global_position + Vector3(0, 0, 1.5)
	check(not yard.can_challenge(), "sem duelo no meio da briga do acampamento")
	player.global_position = LevasCamp.TIBALD_SPOT + Vector3(0, 0.1, -1.8)
	var coins: int = GameState.coins
	check(coins > 0, "tem bolsa para perder")
	player.fighter.call("_take", 9999.0, 0.1)
	await tree.physics_frame
	check_eq(camp.phase, LevasCamp.Phase.OUTRO, "perdeu:")
	check_eq(GameState.coins, 0, "a taxa saiu da bolsa inteira")
	check_eq(GameState.find_quest("taxa_de_cama")["stage"], "apanhou", "o diário conta")
	check(GameState.remembers(&"tibald", "apanhou"), "o cabo lembra")
	Engine.time_scale = 8.0
	for i: int in int(LevasCamp.OUTRO_TIME * 60 / 8.0) + 30:
		await tree.physics_frame
	Engine.time_scale = 1.0
	check_eq(camp.phase, LevasCamp.Phase.IDLE, "a briga acabou:")
	check(not player.fighter.is_down(), "você levanta")
	check(not camp.hob.active, "os Pell param")
	check(hud.foes.is_empty(), "HUD limpo")
	check(not yard.blocked, "o pátio volta a aceitar duelo")


func test_beating_the_pells_closes_the_quest() -> void:
	var main: Node = _main()
	await tree.physics_frame
	var camp: LevasCamp = main.get_node("LevasCamp")
	var player: Player = main.get_node("Player")
	GameState.finish_quest("alistamento")
	player.global_position = LevasCamp.TIBALD_SPOT + Vector3(0, 0.1, -1.8)
	await tree.physics_frame
	check(camp.start_fight("pell"), "briga começa")
	for n: NpcFighter in [camp.hob, camp.dick]:
		n.fighter.call("_take", 9999.0, 0.1)
	await tree.physics_frame
	await tree.physics_frame
	check_eq(GameState.quest_state("taxa_de_cama"), "feita", "taxa resolvida no porrete:")
	check(GameState.get_flag(&"pell_vencidos", false), "o pátio lembra")
	check_eq(GameState.relation(&"wim"), 2, "o Wim gosta")
	main.call("open_dialogue", "tibald")
	var box: DialogueBox = main.get(&"_dialogue")
	check_eq(box.runner.node.id, "resolvido", "o Tibald muda de tom")
	box.pick(3)


func test_journal_shows_quests_rank_and_memories() -> void:
	var main: Node = _main()
	await tree.physics_frame
	GameState.remember(&"wim", "prometeu")
	GameState.change_relation(&"wim", 2)
	main.call("set_journal_open", true)
	check(tree.paused, "o diário pausa")
	var journal: JournalScreen = main.get(&"_journal")
	var texts: String = ""
	for l: Label in journal.find_children("*", "Label", true, false):
		texts += l.text + "\n"
	check(texts.contains("Alistamento"), "missão principal")
	check(texts.contains("Mandar 2 pratas"), "missão pessoal da ficha")
	check(texts.contains("Recruta de Infantaria"), "patente")
	check(texts.contains("batata"), "o que o sargento acha")
	check(texts.contains("Wim — simpatiza"), "relação com o Wim")
	check(texts.contains("prometeu pegar"), "o que o Wim lembra")
	main.call("set_journal_open", false)
	check(not tree.paused, "fechar despausa")


func test_duel_and_brawl_count_for_the_lessons() -> void:
	GameState.finish_quest("alistamento")
	GameState.start_quest("primeiras_licoes")
	GameState.set_flag(&"kit_levas", true)
	QuestBook.on_duel("fugiu")
	check_eq(GameState.merit, -2, "fugir do duelo pesa")
	QuestBook.on_duel("perdeu")
	check(GameState.get_flag(&"duelo_aguentou", false), "perder sem fugir conta")
	QuestBook.on_duel("venceu")
	check_eq(GameState.merit, 1, "aguentar +1, ganhar +2")
	QuestBook.on_duel("venceu")
	check_eq(GameState.merit, 1, "ganhar de novo não soma")
	check_eq(GameState.find_quest("primeiras_licoes")["stage"], "", "falta a briga")
	QuestBook.on_brawl("perdeu")
	check_eq(GameState.find_quest("primeiras_licoes")["stage"], "relatar", "hora de voltar ao sargento")
