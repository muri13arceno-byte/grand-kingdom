extends SceneTree
## Prints do M7 (a cavalo): estrebaria com o Bertram e o Castanho, montado
## parado, galope no campo da liça, carga na quintana, argolas com a mira da
## lança, carga num recruta e o diário com as lições de sela. Uso:
##   Godot.exe --path godot -s res://tools/m7_shot.gd -- <pasta_saida> [nomes...]

var _failed: bool = false
var _out: String = "user://"
var _only: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://"
	_only = args.slice(1)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"start_new_game", CharacterOptions.murilo())
	gs.set(&"world_seed", 1187)
	gs.call(&"set_flag", &"alistado", true)
	gs.call(&"set_flag", &"cavalo_emprestado", true)
	gs.call(&"start_quest", "licoes_de_sela")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = main.get_node("Player")
	# Sem tipos das classes que usam o GameState (ver m6_shot.gd): carregadas aqui.
	var tilt: Node = main.get_node("TiltYard")
	var ty: Script = load("res://scenes/world/tilt_yard.gd")
	var horse_spot: Vector3 = ty.get(&"HORSE_SPOT")
	var lane_x: Vector2 = ty.get(&"LANE_X")
	var q_lane: float = ty.get(&"QUINTAIN_LANE_Z")
	var q_x: float = ty.get(&"QUINTAIN_X")
	var r_lane: float = ty.get(&"RING_LANE_Z")
	var ring_xs: Array = ty.get(&"RING_XS")
	var horse: Horse = tilt.get(&"horse")
	var dn: Node = main.get_node("DayNight")
	dn.set(&"advance_time", false)
	gs.set(&"minute", 10.5 * 60.0)
	dn.call(&"snap")
	var cam: Camera3D = Camera3D.new()
	cam.fov = 45.0
	main.add_child(cam)
	cam.add_child(ScreenOutline.new())
	var inv: Inventory = player.inventory
	var lance_uid: int = inv.add(&"lanca_freixo")

	# 1. Estrebaria: o Bertram, o Castanho amarrado e você chegando.
	player.global_position = horse_spot + Vector3(-1.6, 0.1, -1.4)
	await _physics(30)
	if _want("m7_estrebaria"):
		var at: Vector3 = horse_spot + Vector3(-1.0, 1.0, 0.8)
		cam.look_at_from_position(at + Vector3(5.5, 1.4, -4.5), at)
		cam.make_current()
		await _frames(10)
		_save("m7_estrebaria.png")

	# 2. Montado, parado, com a lança em pé.
	inv.equip(lance_uid)
	player.mount_horse(horse)
	player.frozen = true
	await _physics(40)
	if _want("m7_montado"):
		var at2: Vector3 = horse.global_position + Vector3(0, 1.6, 0)
		cam.look_at_from_position(at2 + Vector3(-1.5, 0.5, -4.2), at2)
		cam.make_current()
		await _frames(10)
		_save("m7_montado.png")

	# 3. Galope no campo: vista de lado acompanhando.
	horse.global_position = Vector3(25.0, 0.05, 26.0)
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.CANTER
	horse.speed = HorseRules.target_speed(HorseRules.Gait.CANTER)
	for i: int in 22:
		await physics_frame
	if _want("m7_galope"):
		var at3: Vector3 = horse.global_position + Vector3(0.4, 1.2, 0)
		cam.look_at_from_position(at3 + Vector3(-1.0, 0.4, 6.0), at3)
		cam.make_current()
		await _frames(2)
		_save("m7_galope.png")

	# 4. Carga na quintana: lança abaixada, um instante antes do escudo.
	horse.global_position = Vector3(lane_x.x + 1.0, 0.05, q_lane)
	horse.rotation.y = PI * 0.5
	horse.speed = HorseRules.target_speed(HorseRules.Gait.CANTER)
	player.couching = true
	var q: Node = tilt.get(&"quintain")
	await _ride_until(horse, q_x - 4.2)
	if _want("m7_quintana"):
		var at4: Vector3 = Vector3(q_x - 2.4, 1.6, q_lane - 0.6)
		cam.look_at_from_position(at4 + Vector3(-1.2, 0.8, -6.4), at4)
		cam.make_current()
		await _frames(2)
		_save("m7_quintana.png")
	await _ride_until(horse, q_x + 1.0)
	await _physics(4)
	if _want("m7_quintana_gira"):
		var at5: Vector3 = Vector3(q_x, 1.6, q_lane - 0.6)
		cam.look_at_from_position(at5 + Vector3(-3.0, 1.0, -6.0), at5)
		cam.make_current()
		await _frames(2)
		_save("m7_quintana_gira.png")
	print("Quintana: giro %.2f, acertos em cheio %s" % [float(q.get(&"spin")), str(gs.call(&"get_flag", &"sela_quintana", 0))])

	# A lança pode ter partido na quintana: outra, nova.
	inv.get_entry(lance_uid)["dur"] = 60.0
	inv.changed.emit()
	# 5. Argolas: pela câmera do jogo, com a mira da ponta da lança.
	horse.global_position = Vector3(lane_x.x - 0.8, 0.05, r_lane)
	horse.rotation.y = PI * 0.5
	horse.speed = HorseRules.target_speed(HorseRules.Gait.CANTER)
	horse.selected_gait = HorseRules.Gait.CANTER
	player.couching = true
	player.couch = 1.0
	var rig: CameraRig = player.get_camera_rig()
	rig.rotation.y = horse.rotation.y + PI
	rig.pitch = deg_to_rad(-10.0)
	rig.set_mode(CameraRig.Mode.SHOULDER, true)
	rig.get_camera().make_current()
	await _ride_until(horse, float(ring_xs[0]) - 3.0, rig)
	if _want("m7_argolas"):
		await _frames(2)
		_save("m7_argolas.png")
	await _ride_until(horse, float(ring_xs[2]) + 1.0, rig)
	print("Argolas: ", gs.call(&"get_flag", &"sela_argolas", 0))

	inv.get_entry(lance_uid)["dur"] = 60.0
	inv.changed.emit()
	# 6. Carga num recruta de escudo: derruba.
	var foe: NpcFighter = NpcFighter.new()
	foe.name = "Alvo"
	foe.sheet = load("res://scenes/world/levas_camp.gd").call(&"pell_sheet", 22, 0.2)
	foe.display_name = "Hob"
	add_child_to(main, foe)
	foe.global_position = Vector3(38.0, 0.1, 26.0 - Player.LANCE_LEFT)
	foe.face(foe.global_position + Vector3(-1, 0, 0), 0.0)
	rig.set_mode(CameraRig.Mode.DISTANT, true)
	horse.global_position = Vector3(26.0, 0.05, 26.0)
	horse.rotation.y = PI * 0.5
	horse.selected_gait = HorseRules.Gait.CANTER
	horse.speed = HorseRules.target_speed(HorseRules.Gait.CANTER)
	player.couching = true
	await _physics(2)
	await _ride_until(horse, 33.6)
	if _want("m7_carga"):
		var at6: Vector3 = Vector3(36.5, 1.4, 26.0)
		cam.look_at_from_position(at6 + Vector3(0.8, 0.9, 6.4), at6)
		cam.make_current()
		await _frames(2)
		_save("m7_carga.png")
	await _physics(30)
	print("Carga: vida do Hob %.0f, estado %d" % [foe.fighter.health, foe.fighter.state])

	# 7. Diário com as lições de sela.
	player.frozen = false
	player.dismount()
	if _want("m7_diario"):
		main.call(&"set_journal_open", true)
		await _frames(8)
		_save("m7_diario.png")
		main.call(&"set_journal_open", false)
	quit(1 if _failed else 0)


func add_child_to(parent: Node, n: Node) -> void:
	parent.add_child(n)


## Deixa o cavalo andar até passar de x (no máximo 15 s).
func _ride_until(horse: Horse, x: float, rig: CameraRig = null) -> void:
	var n: int = 0
	while horse.global_position.x < x and n < 900:
		if rig != null:
			rig.rotation.y = horse.rotation.y + PI
		await physics_frame
		n += 1
	if horse.global_position.x < x:
		_failed = true
		printerr("O cavalo não chegou em x=%.1f (parou em %.1f)" % [x, horse.global_position.x])


func _want(n: String) -> bool:
	return _only.is_empty() or _only.has(n)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await physics_frame


func _save(file: String) -> void:
	if _failed:
		printerr("Pulando %s: um passo anterior falhou." % file)
		return
	var path: String = _out.path_join(file)
	var err: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		printerr("Falhou ao salvar %s (erro %d)" % [path, err])
		_failed = true
		return
	print("Salvo: ", path)
