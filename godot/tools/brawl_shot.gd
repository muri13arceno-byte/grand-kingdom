extends SceneTree
## Prints do M4 (equipamento das levas, escudo, briga 10×10, inventário). Uso:
##   Godot.exe --path godot -s res://tools/brawl_shot.gd -- <pasta_saida>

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
	for i: int in 40:
		await physics_frame
	# Pega o kit na bancada.
	player.global_position = yard.global_transform * TrainingYard.RACK_SPOT
	yard.use_rack()
	await _physics(10)
	# Retrato com o kit: câmera de frente.
	var ui: CanvasLayer = main.get_node("UI")
	ui.visible = false
	var cam: Camera3D = Camera3D.new()
	cam.fov = 35.0
	main.add_child(cam)
	cam.add_child(ScreenOutline.new())
	player.global_position = yard.global_transform * Vector3(-2.0, 0.1, 4.0)
	await _physics(10)
	player.fighter.start_block(CombatRules.Dir.LEFT)
	await _physics(20)
	var model: PlayerModel = player.get_model()
	var fwd: Vector3 = model.global_basis.z
	var chest: Vector3 = player.global_position + Vector3(0, 1.2, 0)
	cam.look_at_from_position(chest + Vector3(fwd.x, 0.1, fwd.z).normalized() * 3.2 + Vector3(0.8, 0.3, 0), chest)
	cam.make_current()
	await _frames(6)
	_save("m4_kit.png")
	player.fighter.stop_block()
	# Briga.
	while not yard.recruits_ready():
		await physics_frame
	ui.visible = true
	player.get_camera_rig().get_camera().make_current()
	player.global_position = yard.dagan.global_position + Vector3(0, 0, 2.0)
	await _physics(5)
	yard.start_brawl()
	await _physics(int(TrainingYard.INTRO_TIME * 60) + 200)
	ui.visible = false
	var center: Vector3 = yard.global_position + Vector3(0, 1.0, 0)
	cam.fov = 50.0
	cam.look_at_from_position(center + Vector3(9.0, 6.0, 9.0), center)
	cam.make_current()
	await _frames(6)
	_save("m4_briga.png")
	ui.visible = true
	player.get_camera_rig().get_camera().make_current()
	await _physics(30)
	_save("m4_briga_hud.png")
	# Inventário.
	player.fighter.wounds.add(Wounds.make(CombatRules.DmgType.CUT, 30, &"braco", 100.0))
	player.fighter.wounds.add(Wounds.make(CombatRules.DmgType.BLUNT, 28, &"perna", 100.0))
	main.call(&"set_inventory_open", true)
	await _frames(8)
	_save("m4_inventario.png")
	main.call(&"set_inventory_open", false)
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
