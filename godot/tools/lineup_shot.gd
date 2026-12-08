extends SceneTree
## Prints de vários personagens da criação lado a lado (corpo inteiro e rosto),
## para conferir variedade e qualidade. Uso:
##   Godot.exe --path godot -s res://tools/lineup_shot.gd -- <pasta_saida> [semente] [extremos]
## Com "extremos", mostra o Murilo com os ajustes de rosto no limite.

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _extremes() -> Array[CharacterSheet]:
	var out: Array[CharacterSheet] = []
	for i: int in 5:
		out.append(CharacterOptions.murilo())
	out[0].face_shape = &"quadrado"
	out[0].nose_width = 1.0
	out[0].nose_length = 1.0
	out[0].mouth_width = 1.0
	out[0].ear_size = 1.0
	out[1].face_shape = &"fino"
	out[1].nose_width = -1.0
	out[1].nose_length = -1.0
	out[1].mouth_width = -1.0
	out[1].ear_size = -1.0
	out[2].face_shape = &"redondo"
	out[2].eye_shape = &"grande"
	out[2].brows = &"grossa"
	out[2].eye_color = &"azul"
	out[3].age = 48
	out[3].beard = &"cheia"
	out[3].eye_color = &"verde"
	out[4].age = 26
	out[4].beard = &"por_fazer"
	out[4].marks = [&"sardas", &"cicatriz_bochecha", &"cicatriz_sobrancelha", &"pinta"]
	return out


func _sheets(seed_value: int) -> Array[CharacterSheet]:
	if OS.get_cmdline_user_args().has("extremos"):
		return _extremes()
	var out: Array[CharacterSheet] = [CharacterOptions.murilo()]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in 4:
		var s: CharacterSheet = CharacterOptions.murilo()
		CharacterOptions.randomize_all(s, rng)
		if i % 2 == 0:
			s.sex = &"feminino"
			CharacterOptions.fix(s)
		out.append(s)
	return out


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var seed_value: int = int(args[1]) if args.size() > 1 else 7
	var stage: Node3D = (load("res://scenes/world/village_stage.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 30.0
	stage.add_child(cam)
	cam.add_child(ScreenOutline.new())
	cam.make_current()
	var models: Array[PlayerModel] = []
	var sheets: Array[CharacterSheet] = _sheets(seed_value)
	var base: Vector3 = Vector3(3.5, 0.1, 18.0)
	for i: int in sheets.size():
		var m: PlayerModel = PlayerModel.new()
		m.sheet = sheets[i]
		m.position = base + Vector3((i - (sheets.size() - 1) * 0.5) * 1.1, 0, 0)
		stage.add_child(m)
		models.append(m)
		print("%d: %s" % [i, CharacterOptions.story(sheets[i])])
	for i: int in 20:
		await process_frame
	var center: Vector3 = base + Vector3(0, 0.95, 0)
	cam.look_at_from_position(center + Vector3(0, 0.25, 9.5), center)
	for i: int in 4:
		await process_frame
	_save(out_dir.path_join("lineup_corpo.png"))
	cam.fov = 14.0
	for i: int in models.size():
		var head: Vector3 = models[i].global_position + Vector3(0, CharacterOptions.height_m(sheets[i]) - 0.13, 0)
		cam.look_at_from_position(head + Vector3(0.25, 0.04, 1.6), head)
		for f: int in 4:
			await process_frame
		_save(out_dir.path_join("lineup_rosto_%d.png" % i))
	quit(1 if _failed else 0)


func _save(path: String) -> void:
	var err: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		printerr("Falhou ao salvar %s (erro %d)" % [path, err])
		_failed = true
		return
	print("Salvo: ", path)
