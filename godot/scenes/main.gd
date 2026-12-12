extends Node3D
## Cena do jogo: cenário da vila + jogador com o corpo da ficha.
## Esc abre o menu de pausa (continuar, salvar em um espaço, voltar ao título).
## Sem jogo começado (abriu a cena direto), começa com o Murilo.

const TITLE_SCENE: String = "res://scenes/menu/title_screen.tscn"
const AUTOSAVE_SECONDS: float = 300.0

@onready var _player: Player = $Player
@onready var _mode_label: Label = $UI/Help/Mode
@onready var _yard: TrainingYard = $TrainingYard

var _hud: CombatHud
var _inventory: InventoryScreen
var _camp: LevasCamp
var _dialogue: DialogueBox
var _journal: JournalScreen
var _icons_toggle: CheckButton
## M6: relógio, céu e clima; banca, guarda e fogueira; loja e esperar.
var _day_night: DayNight
var _life: CampLife
var _shop: ShopScreen
var _wait: WaitScreen
## M7: estrebaria, o Castanho e o campo da liça.
var _tilt: TiltYard
## M8: viagem e regiões, curral do Yesun e as telas do mapa, das ordens,
## dos encontros e da compra de cavalo.
var _journey: Journey
var _corral: HorseCorral
var _map: TravelMapScreen
var _encounter: EncounterBox
var _orders: OrdersScreen
var _fair: HorseFairScreen
## M9: a batalha, a tela dela e a mesa de guerra do Marechal.
var _battle: Battle
var _battle_hud: BattleHud
var _war: WarCouncilScreen
## M10: a página do destino, a ajuda (H), as opções e as legendas de som.
var _destiny: DestinyScreen
var _help: HelpScreen
var _options: OptionsScreen
var _captions: SoundCaptions
var _help_hint: Button
## Rocabrava caiu nesta batalha: depois do relatório vem o fim da guerra.
var _war_end_pending: bool = false
## Segundos até acordar depois de desmaiar fora de uma luta do pátio.
const FAINT_TIME: float = 3.5

var _pause: PanelContainer
var _pause_status: Label
var _slot_buttons: Dictionary[String, Button] = {}
var _confirm_slot: String = ""
var _notice: Label
var _notice_timer: Timer


func _ready() -> void:
	# O menu de pausa precisa ouvir o Esc com o jogo pausado; o mundo e o jogador param.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camp = LevasCamp.new()
	_camp.name = "LevasCamp"
	add_child(_camp)
	_life = CampLife.new()
	_life.name = "CampLife"
	add_child(_life)
	_day_night = DayNight.new()
	_day_night.name = "DayNight"
	add_child(_day_night)
	_tilt = TiltYard.new()
	_tilt.name = "TiltYard"
	add_child(_tilt)
	_corral = HorseCorral.new()
	add_child(_corral)
	_journey = Journey.new()
	add_child(_journey)
	for child: Node in [_player, $VillageStage, _yard, _camp, _life, _day_night, _tilt, _corral, _journey]:
		child.process_mode = Node.PROCESS_MODE_PAUSABLE
	if GameState.sheet == null:
		GameState.start_new_game(CharacterOptions.murilo())
	if GameState.player_position is Vector3:
		_player.global_position = GameState.player_position
	var rig: CameraRig = _player.get_camera_rig()
	rig.mode_changed.connect(_on_camera_mode_changed)
	_on_camera_mode_changed(rig.mode)
	_build_combat()
	_build_world()
	_build_travel()
	_build_war()
	_build_destiny()
	_build_pause_menu()
	_notice = UiTheme.small_label("", 18, UiTheme.DANGER)
	_notice.name = "Notice"
	_notice.visible = false
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.offset_top = 16
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	$UI.add_child(_notice)
	_notice_timer = Timer.new()
	_notice_timer.one_shot = true
	_notice_timer.wait_time = 8.0
	_notice_timer.timeout.connect(func() -> void: _notice.visible = false)
	add_child(_notice_timer)
	var timer: Timer = Timer.new()
	timer.name = "AutosaveTimer"
	timer.wait_time = AUTOSAVE_SECONDS
	timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	timer.timeout.connect(autosave)
	add_child(timer)
	timer.start()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EventBus.game_started.emit()


## O inventário abre e fecha aqui, antes da navegação da interface: com ele
## aberto, o Tab mudaria o foco entre os botões em vez de fechar.
func _input(event: InputEvent) -> void:
	if _destiny.visible or _options.visible:
		return
	if event.is_action_pressed(&"help") and not _pause.visible:
		set_help_open(not _help.visible)
		get_viewport().set_input_as_handled()
		return
	if _help.visible:
		return
	if _pause.visible or _dialogue.visible or _shop.visible or _encounter.visible or _orders.visible or _fair.visible \
			or _war.visible or _battle_hud.is_report_open():
		return
	if _battle.is_busy() and _battle_orders(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"travel_map") and not _inventory.visible and not _journal.visible and not _wait.visible:
		set_map_open(not _map.visible)
		get_viewport().set_input_as_handled()
		return
	if _map.visible:
		return
	if event.is_action_pressed(&"wait_time") and not _inventory.visible and not _journal.visible:
		set_wait_open(not _wait.visible)
		get_viewport().set_input_as_handled()
		return
	if _wait.visible:
		return
	if event.is_action_pressed(&"inventory") and not _journal.visible:
		set_inventory_open(not _inventory.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"journal") and not _inventory.visible:
		set_journal_open(not _journal.visible)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _dialogue.visible:
		# A conversa só fecha por uma das 4 falas (uma delas é sempre ir embora).
		return
	if _encounter.visible or _battle_hud.is_report_open() or _destiny.visible:
		return  # o relatório e a página do destino só fecham pelos botões
	if event.is_action_pressed(&"pause") and _options.visible:
		set_options_open(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause") and _help.visible:
		set_help_open(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause") and _map.visible:
		set_map_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _orders.visible:
		set_orders_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _fair.visible:
		set_fair_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _war.visible:
		set_war_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _shop.visible:
		set_shop_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _wait.visible:
		set_wait_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _inventory.visible:
		set_inventory_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") and _journal.visible:
		set_journal_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause"):
		set_menu_open(not _pause.visible)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _pause.visible and not _shop.visible \
			and not _wait.visible and not _inventory.visible and not _journal.visible and not _any_m8_screen() \
			and not _help.visible and not _options.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func set_menu_open(open: bool) -> void:
	_pause.visible = open
	GameState.set_paused(open)
	_pause_status.text = ""
	# A confirmação de substituir só vale enquanto o aviso está na tela.
	_confirm_slot = ""
	if open:
		autosave()
		_refresh_slots()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		(_pause.find_child("Continue", true, false) as Button).grab_focus()
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Tela de inventário e do corpo (I/Tab). Pausa o jogo enquanto está aberta.
func set_inventory_open(open: bool) -> void:
	_inventory.visible = open
	GameState.set_paused(open)
	if open:
		_inventory.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		(_inventory.find_child("Close", true, false) as Button).grab_focus()
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Diário (J): missões, patente e quem lembra de você. Pausa o jogo.
func set_journal_open(open: bool) -> void:
	_journal.visible = open
	$UI/Help.visible = not open
	GameState.set_paused(open)
	if open:
		_journal.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		(_journal.find_child("Close", true, false) as Button).grab_focus()
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Conversa com alguém do acampamento (E perto). O mundo para enquanto ela
## está aberta (escolha 2A). false = a pessoa não tem nada a dizer.
func open_dialogue(id: String) -> bool:
	if _dialogue.visible or _pause.visible or _inventory.visible or _journal.visible or _shop.visible \
			or _wait.visible or _yard.is_dueling() or _any_m8_screen() or _journey.is_busy():
		return false
	var data: DialogueData = DialogueLibrary.get_dialogue(id)
	if data == null:
		return false
	_camp.face_player(id)
	if not _dialogue.open(data):
		return false
	_hud.set_prompt("")
	$UI/Help.visible = false
	GameState.set_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


func _on_dialogue_finished(speaker: String, reply: String, notices: PackedStringArray, fight: String) -> void:
	$UI/Help.visible = true
	_camp.invalidate_prompt()
	GameState.set_paused(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not reply.is_empty():
		_hud.show_line(speaker, reply, clampf(reply.length() * 0.06, 3.0, 7.0))
	if not notices.is_empty():
		_hud.show_flash(" · ".join(notices), Color("#F6D04D"))
	QuestBook.update_lessons()
	if not fight.is_empty():
		_camp.start_fight(fight)
	var action: String = _dialogue.runner.action
	if action.begins_with("loja:"):
		open_shop(StringName(action.trim_prefix("loja:")))
	elif action == "cavalos":
		set_fair_open(true)


## Caiu fora de uma luta do pátio (sangrou até desmaiar): acorda ferido,
## enfaixado por alguém, e sem a bolsa (GDD, decisão 16).
func _on_player_downed() -> void:
	if _yard.is_dueling() or _camp.is_busy() or _journey.is_busy() or _battle.is_busy():
		return
	_hud.show_line("", "Tudo escurece.", FAINT_TIME)
	get_tree().create_timer(FAINT_TIME, false).timeout.connect(wake_up)


func wake_up() -> void:
	if not _player.fighter.is_down():
		return
	var wounds: Wounds = _player.fighter.wounds
	while wounds.bandage():
		pass
	_player.recover()
	_player.fighter.health = minf(_player.fighter.health, _player.fighter.max_health * 0.25)
	var lost: int = GameState.coins
	GameState.add_coins(-lost)
	var text: String = "Você acorda no chão, enfaixado com trapos."
	if lost > 0:
		text += " Sua bolsa sumiu (%s)." % CharacterOptions.money_text(lost)
	_hud.show_line("", text, 5.0)


# ---------------------------------------------------------------- M6: tempo, loja e descanso

func _build_world() -> void:
	_day_night.setup($VillageStage)
	_life.setup(_player, _camp)
	_tilt.setup(_player, _camp)
	_tilt.line.connect(_hud.show_line)
	_tilt.horse.notice.connect(func(t: String) -> void: _hud.show_line("", t, 3.0))
	_life.sleep_requested.connect(sleep)
	_life.theft_done.connect(func(caught: bool, text: String) -> void:
		_hud.show_line("Guarda Orrin" if caught else "", text, 6.0 if caught else 3.5))
	_shop = ShopScreen.new()
	$UI.add_child(_shop)
	_shop.close_requested.connect(set_shop_open.bind(false))
	_wait = WaitScreen.new()
	$UI.add_child(_wait)
	_wait.close_requested.connect(set_wait_open.bind(false))
	_wait.wait_chosen.connect(func(minutes: float) -> void:
		set_wait_open(false)
		var err: String = pass_time(minutes)
		if not err.is_empty():
			_hud.show_line("", err, 3.0))
	EventBus.world_notice.connect(func(text: String) -> void: _hud.show_line("", text, 4.5))
	EventBus.season_changed.connect(func(season: StringName) -> void:
		_hud.show_flash("Começou o %s" % Calendar.SEASON_LABELS[season], Color("#F6D04D")))


## Abre a banca de um vendedor (depois da conversa). Pausa o jogo.
func open_shop(merchant: StringName) -> bool:
	if Market.merchant(merchant).is_empty():
		return false
	_shop.open(merchant, _player)
	set_shop_open(true)
	return true


func set_shop_open(open: bool) -> void:
	_shop.visible = open
	$UI/Help.visible = not open
	GameState.set_paused(open)
	if open:
		_shop.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		(_shop.find_child("Close", true, false) as Button).grab_focus()
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Esperar (T). Fecha sozinho se não der para descansar agora.
func set_wait_open(open: bool) -> void:
	if open:
		var why: String = rest_block_reason()
		if not why.is_empty():
			_hud.show_line("", why, 3.0)
			return
	_wait.visible = open
	GameState.set_paused(open)
	if open:
		_wait.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Por que não dá para esperar ou dormir agora ("" = dá).
func rest_block_reason() -> String:
	if _yard.is_dueling() or _camp.is_busy() or _journey.is_busy() or _battle.is_busy():
		return "Não dá para descansar no meio de uma luta."
	if _player.fighter.is_down():
		return "Você está no chão."
	if _player.fighter.wounds.bleed_rate() > 0.0:
		return "Você está sangrando. Enfaixe antes (B)."
	if _player.is_mounted():
		return "Desça do cavalo antes (E, parado)."
	return ""


## Faz o tempo passar de uma vez (esperar e dormir): feridas e fôlego andam
## junto, como se o tempo tivesse corrido. Retorna "" ou o motivo de não dar.
func pass_time(minutes: float) -> String:
	var why: String = rest_block_reason()
	if not why.is_empty():
		return why
	var real: float = minutes / Calendar.TIME_SCALE
	var f: Fighter = _player.fighter
	var t: float = 0.0
	while t < real and not f.is_down():
		var step: float = minf(5.0, real - t)
		f.tick(step)
		t += step
	GameState.advance_minutes(minutes)
	_day_night.snap()
	return ""


## Dormir até de manhã: na fogueira ("relento") ou no barracão. Ao relento, no
## frio ou na chuva, sem capa de lã, acorda tremendo e com menos vida.
func sleep(where: String) -> String:
	var sun: Vector2 = Calendar.SUN_TIMES[GameState.season()]
	var late: bool = GameState.minute >= 17.0 * 60.0 or GameState.minute < sun.x
	if not late:
		_hud.show_line("", "Ainda é dia. Para passar o tempo, sente e espere (T).", 3.5)
		return "cedo"
	var weather: StringName = GameState.weather()
	var cold: bool = Weather.is_cold(weather, GameState.season())
	var wet: bool = Weather.is_wet(weather)
	var err: String = pass_time(Calendar.minutes_until_sunrise(GameState.minute, GameState.day))
	if not err.is_empty():
		_hud.show_line("", err, 3.0)
		return err
	var f: Fighter = _player.fighter
	var inteiro: String = "inteira" if GameState.sheet.is_female() else "inteiro"
	var text: String = "Você dorme no barracão, entre roncos e pulgas. Acorda %s." % inteiro
	if where == "estalagem":
		text = "Você dorme numa cama de palha da estalagem, com três desconhecidos roncando. Acorda %s." % inteiro
	elif where == "palheiro":
		text = "Você dorme no feno do palheiro. Cheira a peixe, mas é quente. Acorda %s." % inteiro
	if where == "relento":
		text = "Você dorme na lama, perto do fogo."
		if (cold or wet) and _player.inventory.count(&"capa_la") <= 0:
			f.health = minf(f.health, f.max_health * 0.7)
			f.stamina = minf(f.stamina, f.max_stamina * 0.5)
			f.health_changed.emit(f.health, f.max_health)
			text = "A noite foi %s. Você acorda tremendo, com o corpo moído." % ("gelada" if cold else "de chuva")
		elif cold or wet:
			text += " A capa de lã segurou o frio."
	_hud.show_line("", text, 5.0)
	autosave()
	return where


## Salva no espaço com a posição atual do jogador.
## Espaço com save de versão mais nova pede um segundo clique para substituir.
func save_to(slot: String) -> Error:
	if _battle.is_busy():
		_pause_status.text = "Não dá para salvar no meio da batalha."
		return ERR_BUSY
	GameState.player_position = _player.global_position
	var err: Error = SaveSystem.save_slot(slot, _confirm_slot == slot)
	_confirm_slot = ""
	if err == ERR_ALREADY_EXISTS:
		_confirm_slot = slot
		_pause_status.text = "O espaço %s tem um save de uma versão mais nova do jogo. Clique de novo para substituir." % slot
		return err
	_pause_status.text = "Salvo no espaço %s." % slot if err == OK else "Não deu para salvar (erro %d)." % err
	_refresh_slots()
	return err


## Ponto de autosave: abrir o menu, voltar ao título e a cada 5 minutos de jogo.
## Se o automático for de uma versão mais nova do jogo, ele não é substituído:
## o menu avisa para salvar num espaço.
func autosave() -> Error:
	if _battle != null and _battle.is_busy():
		return ERR_BUSY
	GameState.player_position = _player.global_position
	var err: Error = SaveSystem.autosave()
	var msg: String = ""
	if err == ERR_ALREADY_EXISTS:
		msg = "O save automático é de uma versão mais nova do jogo e não foi substituído. Salve num espaço."
	elif err != OK:
		msg = "O save automático falhou (erro %d). Salve num espaço." % err
	if not msg.is_empty():
		_pause_status.text = msg
		# Fora do menu (autosave de 5 em 5 minutos) o aviso aparece na tela por um tempo.
		_notice.text = msg
		_notice.visible = true
		_notice_timer.start()
	return err


# ---------------------------------------------------------------- M8: viagem

func _build_travel() -> void:
	_corral.setup(_camp)
	var hide: Array[Node3D] = [_yard, _camp, _life, _tilt, _corral]
	for c: Node in $VillageStage.get_children():
		if c is Node3D and not c is Light3D and not c is WorldEnvironment:
			hide.append(c as Node3D)
	_journey.setup(_player, _camp, _day_night, hide)
	_journey.line.connect(_hud.show_line)
	_journey.fight.fight_started.connect(func(title: String, foes: Array[Fighter]) -> void: _hud.set_brawl(foes, title))
	_journey.fight.fight_count.connect(_hud.set_foes_standing)
	_journey.orders_requested.connect(set_orders_open.bind(true))
	_journey.sleep_requested.connect(_sleep_paid)
	_journey.arrived.connect(func(_place: StringName) -> void: _camp.invalidate_prompt())
	_map = TravelMapScreen.new()
	$UI.add_child(_map)
	_map.close_requested.connect(set_map_open.bind(false))
	_map.travel_requested.connect(travel)
	_encounter = EncounterBox.new()
	$UI.add_child(_encounter)
	_encounter.chosen.connect(_on_encounter_choice)
	_encounter.continue_requested.connect(_on_encounter_continue)
	_journey.encounter_opened.connect(_on_encounter)
	_orders = OrdersScreen.new()
	$UI.add_child(_orders)
	_orders.close_requested.connect(set_orders_open.bind(false))
	_fair = HorseFairScreen.new()
	$UI.add_child(_fair)
	_fair.close_requested.connect(set_fair_open.bind(false))
	_fair.bought.connect(func() -> void:
		_journey.place_horse()
		_corral.refresh())
	# Save feito longe de Aldermarch: monta o lugar e mantém a posição salva.
	var saved_pos: bool = GameState.player_position is Vector3
	_journey.enter_region(GameState.region, not saved_pos and GameState.region != WorldMap.START)
	if saved_pos:
		_player.global_position = GameState.player_position
	if GameState.region == WorldMap.ROAD and GameState.road.has("enc"):
		_journey.resume_encounter.call_deferred()
	elif GameState.region == WorldMap.ROAD:
		_hud.show_line("", "Você está no meio da estrada. Abra o mapa (M) para seguir viagem.", 5.0)


## Duelo, briga ou luta do acampamento em andamento (não dá para viajar).
func _combat_busy() -> bool:
	return _yard.is_dueling() or _camp.is_busy() or (_battle != null and _battle.is_busy())


func _any_m8_screen() -> bool:
	return _map.visible or _encounter.visible or _orders.visible or _fair.visible


## Parte para um lugar do mapa. "" = partiu; senão o motivo (fica no mapa).
func travel(dest: StringName) -> String:
	var why: String = _journey.travel_block(dest)
	if why.is_empty() and _combat_busy():
		why = "Agora não: termine o que está fazendo no pátio."
	if not why.is_empty():
		_map.refresh()
		return why
	set_map_open(false)
	var err: String = _journey.travel(dest)
	if err.is_empty() and not _journey.choosing:
		autosave()
	return err


func set_map_open(open: bool) -> void:
	if open and (_journey.is_busy() or _combat_busy() or _player.fighter.is_down()):
		_hud.show_line("", "Agora não dá para olhar o mapa.", 2.0)
		return
	_map.visible = open
	$UI/Help.visible = not open
	GameState.set_paused(open)
	if open:
		_map.open(_journey)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		(_map.find_child("Close", true, false) as Button).grab_focus()
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_orders_open(open: bool) -> void:
	_orders.visible = open
	$UI/Help.visible = not open
	GameState.set_paused(open)
	if open:
		_orders.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_fair_open(open: bool) -> void:
	_fair.visible = open
	$UI/Help.visible = not open
	GameState.set_paused(open)
	if open:
		_fair.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_encounter(enc: Dictionary) -> void:
	_encounter.open(enc, _journey.horse != null)
	$UI/Help.visible = false
	_hud.set_prompt("")
	GameState.set_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_encounter_choice(choice: String) -> void:
	var res: Dictionary = _journey.choose(choice)
	if res.is_empty():
		return
	if res.get("fight", false):
		_close_encounter()
	elif res.get("done", false):
		_encounter.show_result(String(res["text"]))
	else:
		_hud.show_flash(String(res["text"]), UiTheme.DANGER)


func _on_encounter_continue() -> void:
	_close_encounter()
	var err: String = _journey.continue_trip()
	if not err.is_empty():
		_hud.show_line("", err, 3.0)
	elif not _journey.choosing:
		autosave()


func _close_encounter() -> void:
	_encounter.visible = false
	$UI/Help.visible = true
	GameState.set_paused(false)
	_camp.invalidate_prompt()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Cama paga (estalagem, palheiro): só cobra se dormiu.
func _sleep_paid(where: String, price: int) -> void:
	# Paga antes (a taxa da noite não come o dinheiro da cama); devolve se não dormiu.
	if not GameState.add_coins(-price):
		_hud.show_line("", "Falta dinheiro: são %s." % CharacterOptions.money_text(price), 3.0)
		return
	if sleep(where) != where:
		GameState.add_coins(price)


func _back_to_title(save: bool = true) -> void:
	if save:
		autosave()
	GameState.set_paused(false)
	Campaign.active = ""  # sair no meio da batalha não deixa a neblina dela para trás
	get_tree().change_scene_to_file(TITLE_SCENE)


func _on_camera_mode_changed(mode: CameraRig.Mode) -> void:
	_mode_label.text = "Câmera: %s" % ("ombro" if mode == CameraRig.Mode.SHOULDER else "distante")


## HUD de combate e o duelo de treino do pátio.
func _build_combat() -> void:
	_hud = CombatHud.new()
	_hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	$UI.add_child(_hud)
	_hud.setup(_player)
	_yard.setup(_player)
	_yard.line.connect(_hud.show_line)
	_yard.prompt_changed.connect(_hud.set_source_prompt.bind(&"patio"))
	_yard.score_changed.connect(_hud.set_score)
	_yard.duel_started.connect(func() -> void: _hud.set_enemy(_yard.dagan.fighter))
	_yard.duel_finished.connect(func(_r: String) -> void: _hud.set_enemy(null))
	_yard.brawl_started.connect(_hud.set_brawl)
	_yard.brawl_count.connect(_hud.set_brawl_count)
	_yard.brawl_finished.connect(func(_r: String) -> void: _hud.set_brawl([] as Array[Fighter]))
	_player.notice.connect(func(t: String) -> void: _hud.show_line("", t, 3.0))
	_player.fighter.downed.connect(_on_player_downed)
	_inventory = InventoryScreen.new()
	$UI.add_child(_inventory)
	_inventory.setup(_player)
	_inventory.close_requested.connect(set_inventory_open.bind(false))
	# M5: acampamento, conversas, diário e as regras das primeiras lições.
	_camp.setup(_player)
	_camp.line.connect(_hud.show_line)
	_camp.prompt_changed.connect(_hud.set_source_prompt.bind(&"acampamento"))
	_camp.talk_requested.connect(func(id: String) -> void: open_dialogue(id))
	_camp.fight_started.connect(func(title: String, foes: Array[Fighter]) -> void:
		_hud.set_brawl(foes, title)
		# Briga no acampamento: o pátio não aceita duelo até ela acabar.
		_yard.blocked = not foes.is_empty())
	_camp.fight_count.connect(_hud.set_foes_standing)
	_yard.duel_finished.connect(QuestBook.on_duel)
	_yard.brawl_finished.connect(QuestBook.on_brawl)
	EventBus.flag_changed.connect(func(flag: StringName, _v: Variant) -> void:
		if flag == &"kit_levas":
			QuestBook.update_lessons())
	_dialogue = DialogueBox.new()
	$UI.add_child(_dialogue)
	_dialogue.finished.connect(_on_dialogue_finished)
	_journal = JournalScreen.new()
	$UI.add_child(_journal)
	_journal.close_requested.connect(set_journal_open.bind(false))
	EventBus.skill_raised.connect(func(skill: StringName, level: int) -> void:
		_hud.show_line("", "%s subiu para %d." % [String(skill).capitalize(), level], 2.5))


func _build_pause_menu() -> void:
	_pause = PanelContainer.new()
	_pause.name = "PauseMenu"
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause.theme = UiTheme.get_theme()
	_pause.set_anchors_preset(Control.PRESET_CENTER)
	_pause.offset_left = -280
	_pause.offset_right = 280
	_pause.offset_top = -350
	_pause.offset_bottom = 350
	_pause.visible = false
	$UI.add_child(_pause)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 12)
	_pause.add_child(v)
	var title: Label = UiTheme.title_label("Pausa", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var who: Label = UiTheme.small_label(GameState.sheet.full_name(), 18)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(who)
	var cont: Button = Button.new()
	cont.name = "Continue"
	cont.text = "Continuar"
	cont.pressed.connect(set_menu_open.bind(false))
	v.add_child(cont)
	var opts: Button = Button.new()
	opts.name = "Options"
	opts.text = "Opções e acessibilidade"
	opts.pressed.connect(set_options_open.bind(true))
	v.add_child(opts)
	var help_btn: Button = Button.new()
	help_btn.name = "HelpButton"
	help_btn.text = "Comandos (H)"
	help_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		set_help_open(true))
	v.add_child(help_btn)
	_icons_toggle = CheckButton.new()
	_icons_toggle.text = "Ícones de impacto nas falas"
	_icons_toggle.button_pressed = GameSettings.dialogue_icons()
	_icons_toggle.toggled.connect(GameSettings.set_dialogue_icons)
	v.add_child(_icons_toggle)
	v.add_child(UiTheme.title_label("Salvar", 20))
	for slot: String in SaveSystem.SLOTS:
		var b: Button = Button.new()
		b.pressed.connect(save_to.bind(slot))
		v.add_child(b)
		_slot_buttons[slot] = b
	var title_btn: Button = Button.new()
	title_btn.text = "Voltar ao título"
	title_btn.pressed.connect(_back_to_title)
	v.add_child(title_btn)
	_pause_status = UiTheme.small_label("", 16)
	v.add_child(_pause_status)


func _refresh_slots() -> void:
	for slot: String in _slot_buttons:
		var slot_info: Dictionary = SaveSystem.slot_info(slot)
		var mark: String = " (atual)" if SaveSystem.current_slot == slot else ""
		_slot_buttons[slot].text = "Espaço %s: %s%s" % [slot, SaveSystem.slot_label(slot_info), mark]


# ---------------------------------------------------------------- M9: guerra

func _build_war() -> void:
	_battle = Battle.new()
	add_child(_battle)
	_battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_battle.setup(_player)
	_battle.line.connect(_hud.show_line)
	_battle.finished.connect(_on_battle_finished)
	_battle_hud = BattleHud.new()
	$UI.add_child(_battle_hud)
	_battle_hud.setup(_battle)
	_battle_hud.report_closed.connect(func() -> void:
		$UI/Help.visible = true
		GameState.set_paused(false)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		autosave()
		if _war_end_pending:
			_war_end_pending = false
			GameState.set_flag(&"fim_guerra_visto", true)
			open_destiny(&"fim_guerra"))
	_war = WarCouncilScreen.new()
	$UI.add_child(_war)
	_war.close_requested.connect(set_war_open.bind(false))
	_war.battle_chosen.connect(start_battle)
	_war.retire_requested.connect(func() -> void:
		set_war_open(false)
		open_destiny(&"aposentar"))
	_journey.war_requested.connect(set_war_open.bind(true))


func set_war_open(open: bool) -> void:
	_war.visible = open
	$UI/Help.visible = not open
	GameState.set_paused(open)
	if open:
		_war.refresh()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Vai para a batalha. "" = começou; senão o motivo.
func start_battle(id: String, instant: bool = false) -> String:
	var why: String = Battle.start_block(id)
	if why.is_empty() and (_combat_busy() or _journey.is_busy()):
		why = "Agora não."
	if not why.is_empty():
		_hud.show_line("", why, 3.5)
		return why
	set_war_open(false)
	autosave()
	_battle.start(id, instant)
	return ""


## Teclas de ordem na batalha. true = era uma ordem.
func _battle_orders(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return false
	for i: int in 5:
		if event.is_action_pressed(StringName("squad_%d" % (i + 1))):
			_hud.show_line("", _battle.select_squad(i if i < 4 else -1), 2.0)
			_battle_hud.refresh()
			return true
	var keys: Array[StringName] = [&"dialogue_1", &"dialogue_2", &"dialogue_3", &"dialogue_4", &"order_5", &"order_6", &"order_7"]
	for k: int in keys.size():
		if event.is_action_pressed(keys[k]):
			var t: String = _battle.give_order(k + 1)
			if not t.is_empty():
				_hud.show_line("Você", t, 2.0)
			return true
	return false


func _on_battle_finished(rep: Dictionary) -> void:
	var war_was_on: bool = not bool(GameState.war.get("rocabrava", false))
	var notes: PackedStringArray = Battle.apply_report(rep)
	if bool(rep.get("player_died", false)):
		# M10: a história acaba aqui. Sem autosave: o save de antes da batalha fica.
		open_destiny(&"morte")
		return
	_war_end_pending = war_was_on and bool(GameState.war.get("rocabrava", false)) \
			and not GameState.has_flag(&"fim_guerra_visto")
	var back: Variant = rep.get("return")
	_player.global_position = back if back is Vector3 else _journey.spawn_point()
	_player.velocity = Vector3.ZERO
	if _player.fighter.is_down() or bool(rep.get("player_fell", false)):
		# Na guerra quem cai é recolhido pelos seus: acorda costurado, com a bolsa.
		var wounds: Wounds = _player.fighter.wounds
		while wounds.bandage():
			pass
		_player.recover()
		_player.fighter.health = minf(_player.fighter.health, _player.fighter.max_health * 0.25)
	_day_night.snap()
	$UI/Help.visible = false
	GameState.set_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_battle_hud.show_report(rep, notes)


# ---------------------------------------------------------------- M10: destinos, ajuda e opções

## A guerra também pode acabar sem você (o cerco vence enquanto você viaja ou
## espera). Quando nada estiver aberto, a página do fim da guerra aparece uma vez.
func _process(_delta: float) -> void:
	if _destiny == null or not bool(GameState.war.get("rocabrava", false)) \
			or GameState.has_flag(&"fim_guerra_visto") or _war_end_pending:
		return
	if GameState.paused or _destiny.visible or _help.visible or _options.visible or _pause.visible \
			or _dialogue.visible or _inventory.visible or _journal.visible or _shop.visible or _wait.visible \
			or _war.visible or _any_m8_screen() or _battle_hud.is_report_open() or _combat_busy() \
			or _journey.is_busy():
		return
	GameState.set_flag(&"fim_guerra_visto", true)
	open_destiny(&"fim_guerra")


func _build_destiny() -> void:
	_destiny = DestinyScreen.new()
	$UI.add_child(_destiny)
	_destiny.continue_requested.connect(func() -> void:
		_destiny.close()
		$UI/Help.visible = true
		GameState.set_paused(false)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	# Morte e espada pendurada: sem autosave (o último save continua lá).
	_destiny.title_requested.connect(func() -> void:
		_destiny.close()
		_back_to_title(_destiny.mode == &"fim_guerra"))
	_help = HelpScreen.new()
	$UI.add_child(_help)
	_help.close_requested.connect(set_help_open.bind(false))
	_options = OptionsScreen.new()
	$UI.add_child(_options)
	_options.close_requested.connect(set_options_open.bind(false))
	_captions = SoundCaptions.new()
	$UI.add_child(_captions)
	# A lista fixa de comandos saiu da tela: fica só a câmera e o botão de ajuda.
	($UI/Help/Keys as Control).visible = false
	_help_hint = Button.new()
	_help_hint.name = "HelpHint"
	_help_hint.text = "Ajuda (H)"
	_help_hint.focus_mode = Control.FOCUS_NONE
	_help_hint.theme = UiTheme.get_theme()
	_help_hint.pressed.connect(set_help_open.bind(true))
	$UI/Help.add_child(_help_hint)
	_help_hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	GameSettings.apply_text_scale(get_tree())


## A página do destino (morte, fim da guerra ou espada pendurada).
func open_destiny(mode: StringName, id: StringName = &"") -> void:
	if _war.visible:
		set_war_open(false)
	_help.visible = false
	$UI/Help.visible = false
	_hud.set_prompt("")
	GameState.set_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_destiny.open(mode, id)


## Ajuda (H): todos os comandos, por assunto. Pausa o jogo.
func set_help_open(open: bool) -> void:
	if open and (_destiny.visible or _dialogue.visible or _inventory.visible or _journal.visible
			or _shop.visible or _wait.visible or _war.visible or _battle_hud.is_report_open() or _any_m8_screen()):
		return
	_help.visible = open
	if open:
		_help.refresh(_battle.is_busy(), _player.is_mounted())
		GameState.set_paused(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		(_help.find_child("Close", true, false) as Button).grab_focus()
	elif not _pause.visible:
		GameState.set_paused(false)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Opções (acessibilidade), abertas do menu de pausa.
func set_options_open(open: bool) -> void:
	_options.visible = open
	_pause.visible = not open
	if open:
		_options.refresh()
		(_options.find_child("Close", true, false) as Button).grab_focus()
	else:
		_icons_toggle.set_pressed_no_signal(GameSettings.dialogue_icons())
		(_pause.find_child("Continue", true, false) as Button).grab_focus()
