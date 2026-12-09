extends SceneTree
## Prints do M5 (acampamento, conversas com ícones, diário, promoção, briga com
## os Pell). Uso:
##   Godot.exe --path godot -s res://tools/m5_shot.gd -- <pasta_saida>

var _failed: bool = false
var _out: String = "user://"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://"
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"start_new_game", CharacterOptions.murilo())
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = main.get_node("Player")
	var camp: LevasCamp = main.get_node("LevasCamp")
	var ui: CanvasLayer = main.get_node("UI")
	# Sem tipo: a caixa usa o GameState, que ainda não existe quando esta ferramenta compila.
	var box: Node = main.get(&"_dialogue")
	await _physics(40)
	# Visão geral do acampamento.
	ui.visible = false
	var cam: Camera3D = Camera3D.new()
	cam.fov = 50.0
	main.add_child(cam)
	cam.add_child(ScreenOutline.new())
	cam.look_at_from_position(Vector3(6.0, 7.5, 30.0), Vector3(-11.0, 0.5, 17.0))
	cam.make_current()
	await _frames(8)
	_save("m5_acampamento.png")
	# Conversa com o Frei Odo (câmera do jogo, de perto).
	ui.visible = true
	player.get_camera_rig().get_camera().make_current()
	player.global_position = LevasCamp.ODO_SPOT + Vector3(3.6, 0.1, 0.6)
	await _physics(10)
	_look_from_behind(cam, player, camp.talkers["frei_odo"]["node"])
	main.call(&"open_dialogue", "frei_odo")
	await _frames(8)
	_save("m5_frei_odo.png")
	box.call(&"pick", 0)
	box.call(&"pick", 3)
	main.call(&"open_dialogue", "gamell")
	box.call(&"pick", 0)
	# Cabo Tibald cobrando a taxa (teste de Fala, briga, ampulheta).
	player.global_position = LevasCamp.TIBALD_SPOT + Vector3(0.4, 0.1, -2.2)
	await _physics(10)
	_look_from_behind(cam, player, camp.talkers["tibald"]["node"])
	main.call(&"open_dialogue", "tibald")
	await _frames(8)
	_save("m5_tibald.png")
	box.call(&"pick", 1)
	# Briga com os Pell.
	cam.make_current()
	await _physics(150)
	var mid: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	cam.look_at_from_position(mid + Vector3(4.5, 3.0, -5.5), mid)
	ui.visible = true
	await _frames(6)
	_save("m5_briga_pell.png")
	# Diário.
	while camp.is_busy():
		await physics_frame
	gs.call(&"remember", &"wim", "prometeu")
	gs.call(&"change_relation", &"wim", 2)
	main.call(&"set_journal_open", true)
	await _frames(8)
	_save("m5_diario.png")
	main.call(&"set_journal_open", false)
	# Promoção por Sir Edric.
	for f: StringName in [&"kit_levas", &"duelo_aguentou", &"briga_aguentou", &"dagan_duelos"]:
		gs.call(&"set_flag", f, true)
	gs.call(&"add_merit", 5)
	player.global_position = LevasCamp.GAMELL_SPOT + Vector3(2.4, 0.1, 0.2)
	await _physics(10)
	_look_from_behind(cam, player, camp.talkers["gamell"]["node"])
	main.call(&"open_dialogue", "gamell")
	box.call(&"pick", 0)
	box.call(&"pick", 3)
	await _frames(8)
	_save("m5_promocao.png")
	box.call(&"pick", 3)
	quit(1 if _failed else 0)


## Câmera atrás do ombro do jogador, olhando quem fala.
func _look_from_behind(cam: Camera3D, player: Player, who: Node3D) -> void:
	var to: Vector3 = who.global_position - player.global_position
	to.y = 0.0
	to = to.normalized()
	var side: Vector3 = to.cross(Vector3.UP)
	var eye: Vector3 = player.global_position - to * 2.4 + side * 0.9 + Vector3(0, 1.9, 0)
	cam.fov = 45.0
	cam.look_at_from_position(eye, who.global_position + Vector3(0, 1.3, 0) - side * 0.6)
	cam.make_current()


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await physics_frame


func _save(file: String) -> void:
	var path: String = _out.path_join(file)
	var err: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		printerr("Falhou ao salvar %s (erro %d)" % [path, err])
		_failed = true
		return
	print("Salvo: ", path)
