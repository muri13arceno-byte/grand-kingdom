extends TestCase
## Testes do M0: autoloads, input map e configuração do projeto.

const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right",
	&"look_up", &"look_down", &"look_left", &"look_right",
	&"sprint", &"jump", &"interact", &"attack", &"block",
	&"camera_toggle", &"pause",
]


func _game_state() -> Node:
	return tree.root.get_node_or_null(^"GameState")


func before_each() -> void:
	var gs: Node = _game_state()
	if gs != null:
		gs.call("reset")


func test_autoloads_exist() -> void:
	check(tree.root.get_node_or_null(^"EventBus") != null, "EventBus não está carregado")
	check(_game_state() != null, "GameState não está carregado")


func test_input_actions_have_events() -> void:
	for action: StringName in ACTIONS:
		check(InputMap.has_action(action), "ação faltando: %s" % action)
		if InputMap.has_action(action):
			check(not InputMap.action_get_events(action).is_empty(), "ação sem tecla: %s" % action)


func test_renderer_is_forward_plus() -> void:
	check_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "forward_plus", "renderer:")


func test_coins_cannot_go_negative() -> void:
	var gs: Node = _game_state()
	check(gs.call("add_coins", 10), "deveria aceitar +10")
	check(not gs.call("add_coins", -20), "não deveria aceitar -20")
	check_eq(gs.get("coins"), 10, "moedas:")


func test_flags_emit_signal() -> void:
	var bus: Node = tree.root.get_node(^"EventBus")
	var got: Array = []
	var cb: Callable = func(flag: StringName, value: Variant) -> void: got.append([flag, value])
	bus.connect(&"flag_changed", cb)
	_game_state().call("set_flag", &"met_dagan", true)
	bus.disconnect(&"flag_changed", cb)
	check_eq(got.size(), 1, "sinais recebidos:")
	check(_game_state().call("get_flag", &"met_dagan") == true, "flag não ficou salva")


func test_main_scene_loads() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(path) as PackedScene
	check(packed != null, "cena principal não carregou: %s" % path)
	if packed != null:
		var node: Node = packed.instantiate()
		check(node != null, "cena principal não instanciou")
		if node != null:
			node.free()
