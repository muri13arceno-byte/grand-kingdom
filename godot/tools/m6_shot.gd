extends SceneTree
## Prints do M6 (dia e noite, chuva, neve, banca da Gunilde, diário com as
## facções, furto à noite). Uso:
##   Godot.exe --path godot -s res://tools/m6_shot.gd -- <pasta_saida>

var _failed: bool = false
var _out: String = "user://"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://"
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"start_new_game", CharacterOptions.murilo())
	gs.set(&"world_seed", 1187)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Sem tipos das classes do M6: elas usam o GameState, que ainda não existe
	# quando esta ferramenta compila. Carregadas aqui, já com o jogo de pé.
	var weather: Script = load("res://scripts/world/weather.gd")
	var factions: Script = load("res://scripts/world/factions.gd")
	var life_script: Script = load("res://scenes/world/camp_life.gd")
	var stall: Vector3 = life_script.get(&"STALL_SPOT")
	var gunilde_spot: Vector3 = life_script.get(&"GUNILDE_SPOT")
	var crates: Vector3 = life_script.get(&"CRATES_SPOT")
	var player: Player = main.get_node("Player")
	var dn: Node = main.get_node("DayNight")
	dn.set(&"advance_time", false)
	var ui: CanvasLayer = main.get_node("UI")
	var cam: Camera3D = Camera3D.new()
	cam.fov = 50.0
	main.add_child(cam)
	cam.add_child(ScreenOutline.new())
	cam.make_current()
	player.global_position = stall + Vector3(-3.0, 0.1, 0.5)
	await _physics(30)
	# Mesma vista: o acampamento e a banca, de dia, ao pôr do sol, de noite.
	var eye: Vector3 = Vector3(4.0, 5.5, 36.0)
	var at: Vector3 = Vector3(-4.0, 1.0, 20.0)
	cam.look_at_from_position(eye, at)
	await _shot(gs, dn, 1, 11.0 * 60.0, 0, "m6_dia.png")
	await _shot(gs, dn, 1, 18.0 * 60.0 + 25.0, 0, "m6_entardecer.png")
	await _shot(gs, dn, 1, 22.5 * 60.0, 0, "m6_noite.png")
	# Chuva de outono e neve no inverno: acha um dia com esse clima.
	await _shot(gs, dn, _find_day(weather, gs, &"chuva", 2, 12), 13.0 * 60.0, 0, "m6_chuva.png")
	await _shot(gs, dn, _find_day(weather, gs, &"neve", 15, 24), 13.0 * 60.0, 0, "m6_neve.png")
	# Banca da Gunilde.
	gs.set(&"day", 3)
	gs.set(&"minute", 10.0 * 60.0)
	dn.call(&"snap")
	player.global_position = gunilde_spot + Vector3(-2.2, 0.1, 0.0)
	player.get_camera_rig().get_camera().make_current()
	await _physics(10)
	main.call(&"open_dialogue", "gunilde")
	var box: Node = main.get(&"_dialogue")
	box.call(&"pick", 0)
	await _frames(8)
	_save("m6_banca.png")
	main.call(&"set_shop_open", false)
	# Diário com as facções.
	factions.call(&"change", &"companhia", 12)
	factions.call(&"change", &"povo", -10)
	main.call(&"set_journal_open", true)
	await _frames(8)
	_save("m6_diario.png")
	main.call(&"set_journal_open", false)
	# Furto à noite, agachado, perto dos caixotes.
	gs.set(&"minute", 23.0 * 60.0)
	dn.call(&"snap")
	player.set_crouching(true)
	player.global_position = crates + Vector3(-0.6, 0.1, -0.9)
	await _physics(20)
	var mid: Vector3 = player.global_position + Vector3(0, 0.8, 0)
	cam.look_at_from_position(mid + Vector3(-3.5, 2.6, -3.8), mid + Vector3(1.0, 0, 1.0))
	cam.make_current()
	await _frames(8)
	_save("m6_furto_noite.png")
	quit(1 if _failed else 0)


func _find_day(weather: Script, gs: Node, want: StringName, from: int, to: int) -> int:
	for d: int in range(from, to + 1):
		if weather.call(&"at", int(gs.get(&"world_seed")), d, 13.0 * 60.0) == want:
			return d
	printerr("Sem %s entre os dias %d e %d" % [want, from, to])
	return from


func _shot(gs: Node, dn: Node, day: int, minute: float, _x: int, file: String) -> void:
	gs.set(&"day", day)
	gs.set(&"minute", minute)
	dn.call(&"snap")
	await _frames(20)
	_save(file)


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
