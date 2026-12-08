extends SceneTree
## Prints da tela de criação (algumas etapas) e da tela de título. Uso:
##   Godot.exe --path godot -s res://tools/creation_shot.gd -- <pasta_saida>

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	# Saves de mentira numa pasta à parte (não mexe nos saves de verdade).
	root.get_node(^"SaveSystem").set(&"base_dir", "user://saves_print")
	var title: Node = (load("res://scenes/menu/title_screen.tscn") as PackedScene).instantiate()
	title.set(&"auto_start", false)
	root.add_child(title)
	await _frames(20)
	_save(out_dir.path_join("tela_titulo.png"))
	title.queue_free()
	await _frames(2)
	# Sem tipo estático: com -s os autoloads ainda não existem na compilação.
	var creation: Node = (load("res://scenes/creation/character_creation.tscn") as PackedScene).instantiate()
	creation.set(&"auto_start", false)
	root.add_child(creation)
	for step: int in [0, 1, 3, 10]:
		creation.call(&"go_to_step", step)
		await _frames(60)
		_save(out_dir.path_join("criacao_etapa_%02d.png" % (step + 1)))
	quit(1 if _failed else 0)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _save(path: String) -> void:
	var err: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		printerr("Falhou ao salvar %s (erro %d)" % [path, err])
		_failed = true
		return
	print("Salvo: ", path)
