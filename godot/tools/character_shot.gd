extends SceneTree
## Prints de perto do personagem (frente, lado, costas e andando). Uso:
##   Godot.exe --path godot -s res://tools/character_shot.gd -- <pasta_saida>

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	(main.get_node("UI") as CanvasLayer).visible = false
	var player: Player = main.get_node("Player")
	var cam: Camera3D = Camera3D.new()
	cam.fov = 35.0
	main.add_child(cam)
	var outline: ScreenOutline = ScreenOutline.new()
	cam.add_child(outline)
	cam.make_current()
	for i: int in 30:
		await process_frame
	var model: Node3D = player.get_node("Model")
	var center: Vector3 = player.global_position + Vector3(0, 1.05, 0)
	var shots: Dictionary[String, float] = {"frente": 0.0, "lado": PI * 0.5, "costas": PI}
	for shot: String in shots:
		var yaw: float = model.global_rotation.y + shots[shot]
		var dir: Vector3 = Vector3(sin(yaw), 0.12, cos(yaw)).normalized()
		cam.look_at_from_position(center + dir * 4.2, center)
		for i: int in 4:
			await process_frame
		_save(out_dir.path_join("char_%s.png" % shot))
	# Rosto de perto.
	var head: Vector3 = player.global_position + Vector3(0, 1.68, 0)
	var fy: float = model.global_rotation.y
	cam.look_at_from_position(head + Vector3(sin(fy), 0.05, cos(fy)) * 1.1, head)
	for i: int in 4:
		await process_frame
	_save(out_dir.path_join("char_rosto.png"))
	# Andando e correndo (câmera de lado, acompanhando).
	Input.action_press(&"move_back")
	for i: int in 50:
		await physics_frame
	await _side_shot(player, model, cam, out_dir.path_join("char_andando.png"))
	Input.action_press(&"sprint")
	for i: int in 40:
		await physics_frame
	await _side_shot(player, model, cam, out_dir.path_join("char_correndo.png"))
	Input.action_release(&"sprint")
	Input.action_release(&"move_back")
	quit(1 if _failed else 0)


func _side_shot(player: Player, model: Node3D, cam: Camera3D, path: String) -> void:
	# A imagem do viewport chega com alguns quadros de atraso: segue o jogador antes.
	for i: int in 4:
		var yaw: float = model.global_rotation.y + PI * 0.5
		var center: Vector3 = player.global_position + Vector3(0, 1.0, 0)
		cam.look_at_from_position(center + Vector3(sin(yaw), 0.1, cos(yaw)) * 4.5, center)
		await process_frame
	_save(path)


func _save(path: String) -> void:
	var err: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		printerr("Falhou ao salvar %s (erro %d)" % [path, err])
		_failed = true
		return
	print("Salvo: ", path)
