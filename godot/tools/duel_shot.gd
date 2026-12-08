extends SceneTree
## Prints do M3 (pátio, golpes, bloqueio, chute e o Dagan). Uso:
##   Godot.exe --path godot -s res://tools/duel_shot.gd -- <pasta_saida>

var _failed: bool = false
var _out: String = "user://"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = main.get_node("Player")
	var yard: TrainingYard = main.get_node("TrainingYard")
	var dagan: Dagan = yard.dagan
	for i: int in 20:
		await process_frame
	# Chega perto do Dagan: aparece o aviso.
	player.global_position = dagan.global_position + Vector3(0.6, 0, 2.2)
	player.get_camera_rig().rotate_view(-0.5, 0.05)
	await _frames(20)
	_save("m3_patio.png")
	yard.start_duel()
	await _frames(6)
	_save("m3_intro.png")
	await _physics(int(TrainingYard.INTRO_TIME * 60) + 10)
	# Câmera de lado para ver os golpes.
	(main.get_node("UI") as CanvasLayer).visible = false
	dagan.active = false
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	main.add_child(cam)
	cam.add_child(ScreenOutline.new())
	cam.make_current()
	var mid: Vector3 = (player.global_position + dagan.global_position) * 0.5 + Vector3(0, 1.1, 0)
	var side: Vector3 = (dagan.global_position - player.global_position).cross(Vector3.UP).normalized()
	cam.look_at_from_position(mid + side * 4.6 + Vector3(0, 0.3, 0), mid)
	# Câmera lenta: a imagem do viewport chega uns quadros atrasada.
	Engine.time_scale = 0.2
	for d: int in [CombatRules.Dir.RIGHT, CombatRules.Dir.LEFT, CombatRules.Dir.UP, CombatRules.Dir.DOWN]:
		var n: String = CombatRules.DIR_NAMES[d]
		player.fighter.reset_full()
		dagan.fighter.start_block(CombatRules.incoming_side(d))
		player.fighter.start_attack(d)
		await _physics(int((CombatRules.WINDUP_TIME + 0.05) * 300))
		await _frames(3)
		_save("m3_armar_%s.png" % n)
		player.fighter.release_attack()
		await _physics(36)
		await _frames(2)
		print("  ", n, ": estado ", Fighter.State.keys()[player.fighter.state], " Dagan ", Fighter.State.keys()[dagan.fighter.state])
		_save("m3_golpe_%s.png" % n)
		await _physics(200)
		dagan.fighter.stop_block()
		dagan.fighter.reset_full()
	player.fighter.kick()
	await _physics(int(CombatRules.KICK_TIME * 150))
	await _frames(2)
	_save("m3_chute.png")
	Engine.time_scale = 1.0
	await _physics(60)
	# HUD com o Dagan armando.
	(main.get_node("UI") as CanvasLayer).visible = true
	player.get_camera_rig().get_camera().make_current()
	dagan.fighter.reset_full()
	player.fighter.reset_full()
	player.fighter.start_block(CombatRules.Dir.LEFT)
	dagan.fighter.start_attack(CombatRules.Dir.RIGHT)
	await _physics(18)
	_save("m3_hud.png")
	# Rosto do Dagan.
	(main.get_node("UI") as CanvasLayer).visible = false
	cam.make_current()
	var head: Vector3 = dagan.global_position + Vector3(0, 1.78, 0)
	dagan.fighter.reset_full()
	await _physics(30)
	var fwd: Vector3 = dagan.model.global_basis.z
	cam.fov = 30.0
	cam.look_at_from_position(head + Vector3(fwd.x, 0.05, fwd.z).normalized() * 1.3, head)
	await _frames(6)
	_save("m3_dagan_rosto.png")
	quit(1 if _failed else 0)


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
