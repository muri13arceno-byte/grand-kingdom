extends SceneTree
## Tira prints da cena principal (fora do headless). Uso:
##   Godot.exe --path godot -s res://tools/screenshot.gd -- <pasta_saida>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i: int in 40:
		await process_frame
	if not _save(out_dir.path_join("m1_distante.png")):
		return
	var rig: CameraRig = main.get_node("Player").get_camera_rig()
	rig.set_mode(CameraRig.Mode.SHOULDER, true)
	rig.rotate_view(0.6, 0.0)
	for i: int in 10:
		await process_frame
	if not _save(out_dir.path_join("m1_ombro.png")):
		return
	quit(0)


func _save(path: String) -> bool:
	var err: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		printerr("Falhou ao salvar %s (erro %d)" % [path, err])
		quit(1)
		return false
	print("Salvo: ", path)
	return true
