extends SceneTree
## Prints do M8 (Estrada para o leste): mapa de viagem, Vau Cinzento, Marco
## Velho, acampamento do exército, encontro e luta com bandidos na estrada,
## curral do Yesun, feira de cavalos, montado no cavalo próprio e o quadro de
## ordens. Uso:
##   Godot.exe --path godot -s res://tools/m8_shot.gd -- <pasta_saida> [nomes...]

var _failed: bool = false
var _out: String = "user://"
var _only: PackedStringArray = []
var _cam: Camera3D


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
	gs.set(&"coins", 260)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = main.get_node("Player")
	var j: Node = main.get_node("Journey")
	var dn: Node = main.get_node("DayNight")
	dn.set(&"advance_time", false)
	gs.set(&"minute", 10.5 * 60.0)
	dn.call(&"snap")
	_cam = Camera3D.new()
	_cam.fov = 45.0
	main.add_child(_cam)
	_cam.add_child(ScreenOutline.new())
	(main.get_node("UI/Help") as Control).modulate.a = 0.0
	await _physics(20)

	# Ordens aceitas (para o mapa e o diário mostrarem).
	var orders: Script = load("res://scripts/travel/orders.gd")
	var offers: Array = orders.call(&"offers")
	for o: Dictionary in offers:
		if o["kind"] == "despacho" or o["kind"] == "caca":
			orders.call(&"accept", o)

	# 1. Quadro de ordens ao lado do sargento.
	if _want("m8_quadro") or _want("m8_ordens"):
		var board: Vector3 = j.get(&"BOARD_SPOT")
		player.global_position = board + Vector3(1.6, 0.1, 1.8)
		await _physics(10)
		_look(board + Vector3(4.2, 2.0, 4.6), board + Vector3(0, 1.3, 0))
		await _frames(8)
		if _want("m8_quadro"):
			_save("m8_quadro.png")
		main.call(&"set_orders_open", true)
		await _frames(8)
		if _want("m8_ordens"):
			_save("m8_ordens.png")
		main.call(&"set_orders_open", false)

	# 2. Curral do Yesun e a feira.
	var corral_script: Script = load("res://scenes/world/horse_corral.gd")
	var center: Vector3 = corral_script.get(&"CENTER")
	var yesun: Vector3 = corral_script.get(&"YESUN_SPOT")
	if _want("m8_curral"):
		player.global_position = yesun + Vector3(-0.6, 0.1, 2.0)
		await _physics(10)
		_look(center + Vector3(14.5, 5.0, 6.5), center + Vector3(2.5, 0.8, 0.5))
		await _frames(8)
		_save("m8_curral.png")
	if _want("m8_feira"):
		main.call(&"set_fair_open", true)
		await _frames(8)
		_save("m8_feira.png")
		main.call(&"set_fair_open", false)

	# Compra o rocim (vai junto na viagem).
	var market: Script = load("res://scripts/mount/horse_market.gd")
	var horses: Array = market.call(&"offers")
	market.call(&"buy", horses[1])
	j.call(&"place_horse")
	await _physics(10)
	var horse: Horse = j.get(&"horse")
	if _want("m8_cavalo_proprio"):
		player.global_position = horse.global_position + Vector3(-1.0, 0.1, 0.6)
		await _physics(4)
		player.mount_horse(horse)
		player.frozen = true
		await _physics(40)
		var at: Vector3 = horse.global_position + Vector3(0, 1.5, 0)
		_look(at + Vector3(-3.6, 0.6, -3.4), at)
		await _frames(8)
		_save("m8_cavalo_proprio.png")
		player.frozen = false
		player.dismount(false, true)

	# 3. Mapa de viagem.
	if _want("m8_mapa"):
		main.call(&"set_map_open", true)
		await _frames(4)
		main.get(&"_map").call(&"select", &"acampamento")
		await _frames(8)
		_save("m8_mapa.png")
		main.call(&"set_map_open", false)

	# 4. As regiões.
	for spec: Array in [[&"vau_cinzento", "m8_vau", Vector3(-26, 13.0, 30), Vector3(0, 0.0, -4)],
			[&"marco_velho", "m8_marco", Vector3(14, 6.5, 30), Vector3(-2, 1.0, 4)],
			[&"acampamento", "m8_acampamento", Vector3(12, 8.0, 34), Vector3(0, 1.0, 0)]]:
		if not _want(spec[1]) and not (spec[0] == &"vau_cinzento" and _want("m8_vau_gente")):
			continue
		gs.set(&"road", {})
		j.call(&"enter_region", spec[0])
		gs.set(&"minute", 10.5 * 60.0)
		dn.call(&"snap")
		await _physics(20)
		var o: Vector3 = load("res://scripts/travel/world_map.gd").call(&"origin", spec[0])
		_look(o + spec[2], o + spec[3])
		await _frames(10)
		if _want(spec[1]):
			_save(spec[1] + ".png")
		# Perto do contato / das pessoas.
		if spec[0] == &"vau_cinzento" and _want("m8_vau_gente"):
			var region: Node = j.get(&"region")
			var talkers: Dictionary = region.get(&"talkers")
			if talkers.has("hanne"):
				var hn: Node3D = talkers["hanne"]["node"]
				var hp: Vector3 = hn.global_position
				_look(hp + hn.global_transform.basis.z * 5.5 + Vector3(1.6, 2.2, 0), hp + Vector3(0, 1.3, 0))
				await _frames(8)
				_save("m8_vau_gente.png")

	# 5. Encontro na estrada e luta com bandidos.
	if _want("m8_encontro") or _want("m8_bandidos"):
		gs.set(&"road", {"a": &"vau_cinzento", "b": &"marco_velho", "f": 0.5, "dest": &"marco_velho"})
		j.call(&"enter_region", &"estrada")
		gs.set(&"minute", 16.5 * 60.0)
		dn.call(&"snap")
		await _physics(10)
		var enc: Dictionary = load("res://scripts/travel/encounters.gd").call(&"make", "bandidos", &"vau_cinzento", &"marco_velho", 0.5)
		j.call(&"_start_encounter", enc)
		var p: Vector3 = player.global_position
		_look(p + Vector3(2.5, 2.2, 4.5), p + Vector3(0, 1.0, -4.0))
		await _frames(8)
		if _want("m8_encontro"):
			_save("m8_encontro.png")
		main.call(&"_on_encounter_choice", "lutar")
		await _physics(50)
		var fight: Node = j.get(&"fight")
		var foes: Array = fight.get(&"foes")
		if not foes.is_empty():
			var fp: Vector3 = (foes[0] as Node3D).global_position
			var mid: Vector3 = (fp + player.global_position) * 0.5 + Vector3(0, 1.1, 0)
			_look(mid + Vector3(-5.5, 1.6, 3.0), mid)
			await _frames(4)
			if _want("m8_bandidos"):
				_save("m8_bandidos.png")

	quit(1 if _failed else 0)


func _look(from: Vector3, at: Vector3) -> void:
	_cam.look_at_from_position(from, at)
	_cam.make_current()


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
