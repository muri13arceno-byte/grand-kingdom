extends SceneTree
## Prints do M9 (Guerra): mesa do Marechal, batalha no campo com 100+ soldados,
## o choque das linhas, o cerco (aríete, escadas, praça) e o relatório.
## Uso:
##   Godot.exe --path godot -s res://tools/m9_shot.gd -- <pasta_saida> [nomes...]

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
	gs.set(&"rank", 4)
	gs.set(&"merit", 99)
	# A guerra chamando agora (no jogo ela marca sozinha).
	var campaign: Script = load("res://scripts/war/campaign.gd")
	campaign.call(&"ensure")
	var now: float = campaign.call(&"now_abs")
	(gs.get(&"war") as Dictionary)["invasion_at"] = now - 60.0
	(gs.get(&"war") as Dictionary)["siege_at"] = now - 60.0
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = main.get_node("Player")
	var j: Node = main.get_node("Journey")
	var dn: Node = main.get_node("DayNight")
	dn.set(&"advance_time", false)
	gs.set(&"minute", 10.0 * 60.0)
	dn.call(&"snap")
	_cam = Camera3D.new()
	_cam.fov = 45.0
	main.add_child(_cam)
	_cam.add_child(ScreenOutline.new())
	(main.get_node("UI/Help") as Control).modulate.a = 0.0
	await _physics(20)
	var troops: Script = load("res://scripts/war/troops.gd")
	for k: String in ["infantaria", "infantaria", "arqueiro"]:
		troops.call(&"recruit", k)

	# 1. Mesa de guerra no acampamento.
	if _want("m9_mesa") or _want("m9_conselho"):
		j.call(&"enter_region", &"acampamento")
		gs.set(&"minute", 10.0 * 60.0)
		dn.call(&"snap")
		await _physics(20)
		var region: Node3D = j.get(&"region")
		var spot: Vector3 = region.to_global(region.get(&"war_spot"))
		player.global_position = spot + Vector3(1.4, 0.1, 2.2)
		await _physics(10)
		_look(spot + Vector3(6.5, 3.0, -2.5), spot + Vector3(-0.8, 1.1, 0.4))
		await _frames(8)
		if _want("m9_mesa"):
			_save("m9_mesa.png")
		main.call(&"set_war_open", true)
		await _frames(8)
		if _want("m9_conselho"):
			_save("m9_conselho.png")
		main.call(&"set_war_open", false)
		await _frames(2)

	var b: Node = main.get_node(^"Battle")
	var origin: Vector3 = b.get(&"ORIGIN")
	player.fighter.max_health = 9999
	player.fighter.health = 9999

	# 2. Batalha no campo do Sorvale.
	if _want("m9_campo") or _want("m9_choque") or _want("m9_perto") or _want("m9_relatorio"):
		gs.set(&"rank", 1)  # soldado: manda só na lança, o resto é do Marechal
		gs.set(&"merit", 6)
		_look(origin + Vector3(0, 30, 80), origin)
		var err: String = main.call(&"start_battle", "campo_sorvale", true)
		if not err.is_empty():
			printerr("Batalha não começou: ", err)
			_failed = true
		await _physics(30)
		var c0: Vector3 = _side_center(b, 0)
		var c1: Vector3 = _side_center(b, 1)
		var dir: Vector3 = (c1 - c0).normalized()
		var side: Vector3 = dir.cross(Vector3.UP)
		_look(c0 - dir * 16.0 + side * 12.0 + Vector3(0, 13, 0), c0.lerp(c1, 0.45))
		await _frames(6)
		if _want("m9_campo"):
			_save("m9_campo.png")
		# Todos carregam (F5 + 1).
		b.call(&"select_squad", 5)
		b.call(&"give_order", 1)
		for k: int in 60:
			await _physics(30)
			if _engaged(b) >= 20:
				break
		await _physics(60)
		var mid: Vector3 = _fight_center(b)
		_look(mid + Vector3(-22, 13, 20), mid)
		await _frames(6)
		if _want("m9_choque"):
			_save("m9_choque.png")
		_look(mid + Vector3(-6, 3.2, 6.5), mid + Vector3(0, 1.0, 0))
		await _frames(6)
		if _want("m9_perto"):
			_save("m9_perto.png")
		if _want("m9_relatorio"):
			b.call(&"finish_now", "venceu")
			await _physics(int((b.get(&"OUTRO_TIME") as float) * 60.0) + 30)
			_look(player.global_position + Vector3(4, 3, 5), player.global_position + Vector3(0, 1, 0))
			await _frames(8)
			_save("m9_relatorio.png")
			var hud: Node = main.get(&"_battle_hud")
			var cont: Button = hud.find_child("Continue", true, false) as Button
			if cont != null:
				cont.pressed.emit()
			await _frames(4)
		elif b.call(&"is_busy"):
			b.call(&"cleanup")
		await _physics(10)

	# 3. O cerco de Rocabrava.
	if _want("m9_cerco") or _want("m9_ariete") or _want("m9_escadas") or _want("m9_praca"):
		gs.set(&"minute", 10.0 * 60.0)
		gs.set(&"rank", 4)
		gs.set(&"merit", 99)
		(gs.get(&"war") as Dictionary)["siege_at"] = campaign.call(&"now_abs") - 60.0
		_look(origin + Vector3(0, 30, 90), origin)
		var err2: String = main.call(&"start_battle", "cerco_rocabrava", true)
		if not err2.is_empty():
			printerr("Cerco não começou: ", err2)
			_failed = true
		await _physics(30)
		_look(origin + Vector3(24, 15, 44), origin + Vector3(0, 4, 4))
		await _frames(6)
		if _want("m9_cerco"):
			_save("m9_cerco.png")
		b.call(&"select_squad", 5)
		b.call(&"give_order", 1)
		# Adianta o aríete para perto do portão (com a equipe junto).
		b.set(&"ram_z", 14.0)
		var ram: Squad = (b.get(&"mine") as Array)[2]
		var ci: int = 0
		for m: BattleSoldier in ram.alive():
			m.global_position = b.call(&"_ram_slot", ci)
			m.set(&"_pos_valid", false)
			ci += 1
		await _physics(600)
		_look(origin + Vector3(-14, 9, 26), origin + Vector3(0, 3, 6))
		await _frames(6)
		if _want("m9_ariete"):
			_save("m9_ariete.png")
		var lx: float = -16.0
		for k: int in 40:
			if (b.get(&"ladder_up") as Array)[0] and _climbing(b) > 0:
				break
			await _physics(30)
		print("escadas: ", b.get(&"ladder_up"), " ", b.get(&"ladder_set"))
		_look(origin + Vector3(lx + 7, 6.5, 17), origin + Vector3(lx, 4.0, 2.0))
		await _frames(6)
		if _want("m9_escadas"):
			_save("m9_escadas.png")
		if _want("m9_praca"):
			b.set(&"gate_hp", 1.0)
			await _physics(int((b.get(&"CUT_TIME") as float) * 60.0) + 260)
			var plaza: Vector3 = origin + Vector3(0, 0, -26)
			_look(plaza + Vector3(17, 12, -13), plaza + Vector3(0, 1, 10))
			await _frames(6)
			_save("m9_praca.png")
		if b.call(&"is_busy"):
			b.call(&"cleanup")

	# 4. A cavalo (Cabo de Lança escolhe ir montado).
	if _want("m9_cavalo"):
		gs.set(&"rank", 3)
		campaign.call(&"set_ride", true)
		(gs.get(&"war") as Dictionary)["invasion_at"] = campaign.call(&"now_abs") - 60.0
		var err3: String = main.call(&"start_battle", "campo_sorvale", true)
		if not err3.is_empty():
			printerr("Batalha a cavalo não começou: ", err3)
			_failed = true
		await _physics(40)
		var at: Vector3 = player.global_position + Vector3(0, 1.6, 0)
		_look(at + Vector3(-3.6, 0.6, -4.6), at + Vector3(0, -0.3, 0))
		await _frames(8)
		_save("m9_cavalo.png")
		b.call(&"cleanup")
	quit(1 if _failed else 0)


func _side_center(b: Node, side: int) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for u: BattleSoldier in b.get(&"soldiers"):
		if u.side == side and u.is_fighting():
			sum += u.global_position
			n += 1
	return sum / maxi(n, 1)


func _climbing(b: Node) -> int:
	var n: int = 0
	for u: BattleSoldier in b.get(&"soldiers"):
		if u.is_fighting() and u.climb >= 0.0:
			n += 1
	return n


func _engaged(b: Node) -> int:
	var n: int = 0
	for u: BattleSoldier in b.get(&"soldiers"):
		if u.is_fighting() and u.opponent != null:
			n += 1
	return n


func _fight_center(b: Node) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for u: BattleSoldier in b.get(&"soldiers"):
		if u.is_fighting() and u.opponent != null:
			sum += u.global_position
			n += 1
	if n == 0:
		return (b.get(&"ORIGIN") as Vector3)
	return sum / n


func _look(from: Vector3, at: Vector3) -> void:
	_cam.look_at_from_position(from, at)
	_cam.make_current()


func _want(n: String) -> bool:
	return _only.is_empty() or _only.has(n)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


## Simula sem desenhar o 3D (o print só precisa do último quadro).
func _physics(n: int) -> void:
	var vp: Viewport = root.get_viewport()
	vp.disable_3d = n > 20
	for i: int in n:
		await physics_frame
	vp.disable_3d = false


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
