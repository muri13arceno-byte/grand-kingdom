extends SceneTree
## Prints do M10 (Destinos): as páginas do destino em gravura, a tela limpa com
## o botão de ajuda, a ajuda, as opções, as legendas de som e a luz/neblina de
## cada região.
## Uso:
##   Godot.exe --path godot -s res://tools/m10_shot.gd -- <pasta_saida> [nomes...]

var _failed: bool = false
var _out: String = "user://"
var _only: PackedStringArray = []
var _cam: Camera3D

## Medidas que dão cada fim (fama, honra, riqueza em cobres, patente, vivo, guerra vencida, povo).
const SETUPS: Dictionary = {
	"lorde": [80, 45, 120, 4, true, true, 10],
	"cavaleiro": [45, 20, 60, 3, true, false, 0],
	"mercenario": [60, 0, 420, 2, true, false, 0],
	"mercador": [10, 5, 520, 1, true, false, 0],
	"heroi_povo": [20, 30, 40, 1, true, false, 40],
	"veterano": [10, 5, 20, 1, true, false, 0],
	"martir": [40, 20, 30, 2, false, false, 0],
	"vala": [5, -10, 5, 0, false, false, 0],
	"fora_da_lei": [20, -60, 80, 0, true, false, -30],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://"
	_only = args.slice(1)
	GameSettings.use_path("user://settings_prints.cfg")
	# Saves dos prints numa pasta à parte (o autosave não pisa no save de verdade).
	root.get_node(^"SaveSystem").set(&"base_dir", "user://saves_print")
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"start_new_game", CharacterOptions.murilo())
	gs.set(&"world_seed", 1187)
	gs.call(&"set_flag", &"alistado", true)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dn: Node = main.get_node("DayNight")
	dn.set(&"advance_time", false)
	gs.set(&"minute", 10.0 * 60.0)
	dn.call(&"snap")
	await _physics(10)

	# 1. Tela limpa: só a câmera e o botão de ajuda.
	if _want("m10_tela"):
		await _frames(6)
		_save("m10_tela.png")
	if _want("m10_ajuda"):
		main.call(&"set_help_open", true)
		await _frames(4)
		_save("m10_ajuda.png")
		main.call(&"set_help_open", false)
	if _want("m10_opcoes"):
		main.call(&"set_menu_open", true)
		main.call(&"set_options_open", true)
		await _frames(4)
		_save("m10_opcoes.png")
		main.call(&"set_options_open", false)
		main.call(&"set_menu_open", false)

	# 2. Luz e neblina de cada região (mesma câmera dos prints do M8, para comparar).
	var j: Node = main.get_node("Journey")
	_cam = Camera3D.new()
	_cam.fov = 45.0
	main.add_child(_cam)
	_cam.add_child(ScreenOutline.new())
	for spec: Array in [[&"vau_cinzento", "m10_vau", Vector3(-26, 13.0, 30), Vector3(0, 0.0, -4)],
			[&"marco_velho", "m10_marco", Vector3(14, 6.5, 30), Vector3(-2, 1.0, 4)],
			[&"acampamento", "m10_acampamento", Vector3(12, 8.0, 34), Vector3(0, 1.0, 0)]]:
		if not _want(spec[1]):
			continue
		gs.set(&"road", {})
		j.call(&"enter_region", spec[0])
		gs.set(&"minute", 10.5 * 60.0)
		dn.call(&"snap")
		await _physics(20)
		var o: Vector3 = load("res://scripts/travel/world_map.gd").call(&"origin", spec[0])
		_cam.look_at_from_position(o + spec[2], o + spec[3])
		_cam.make_current()
		await _frames(8)
		_save(spec[1] + ".png")

	# 3. Batalha com legendas de som ligadas.
	if _want("m10_batalha"):
		GameSettings.set_sound_captions(true)
		gs.set(&"rank", 1)
		var campaign: Script = load("res://scripts/war/campaign.gd")
		campaign.call(&"ensure")
		(gs.get(&"war") as Dictionary)["invasion_at"] = (campaign.call(&"now_abs") as float) - 60.0
		j.call(&"enter_region", &"acampamento")
		await _physics(5)
		var player: Node3D = main.get_node("Player")
		var err: String = main.call(&"start_battle", "campo_sorvale", true)
		if not err.is_empty():
			printerr("Batalha não começou: ", err)
		var b: Node = main.get_node(^"Battle")
		b.set(&"allow_death", false)
		await _physics(20)
		var cam_rig: Node = player.call(&"get_camera_rig")
		(cam_rig.call(&"get_camera") as Camera3D).make_current()
		b.call(&"select_squad", 4)
		b.call(&"give_order", 1)
		await _physics(40)
		await _frames(6)
		_save("m10_batalha.png")
		b.call(&"cleanup")
		GameSettings.set_sound_captions(false)
		await _physics(5)

	# 4. Os destinos.
	for id: String in SETUPS:
		var shot: String = "m10_destino_%s" % id
		if not _want(shot):
			continue
		var s: Array = SETUPS[id]
		gs.set(&"fame", s[0])
		gs.set(&"honor", s[1])
		gs.set(&"coins", s[2])
		gs.set(&"rank", s[3])
		gs.call(&"set_flag", &"morreu", not s[4])
		if s[4]:
			(gs.get(&"_flags") as Dictionary).erase(&"morreu")
		(gs.get(&"war") as Dictionary)["rocabrava"] = s[5]
		(gs.get(&"reputation") as Dictionary)[&"povo"] = s[6]
		gs.set(&"battles", {"campo_sorvale": "venceu"} if s[5] else {})
		var picked: StringName = (load("res://scripts/destiny/destiny.gd") as Script).call(&"current")
		if String(picked) != id:
			printerr("Destino errado para %s: %s" % [id, picked])
		var mode: StringName = &"morte" if not s[4] else (&"fim_guerra" if s[5] else &"aposentar")
		main.call(&"open_destiny", mode)
		var page: CanvasItem = main.get(&"_destiny")
		var waited: int = 0
		while page.modulate.a < 0.999 and waited < 600:  # espera o fade da página
			await process_frame
			waited += 1
		await _frames(4)
		_save(shot + ".png")
		(main.get(&"_destiny") as Node).call(&"close")
		await _frames(2)
	print("Fim.")
	quit(1 if _failed else 0)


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
