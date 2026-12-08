class_name TitleScreen
extends Node3D
## Tela de título: a vila ao fundo com a câmera passeando devagar, e o menu
## (Novo jogo, Continuar, Carregar, Sair). Carregar mostra os slots.

const STAGE: PackedScene = preload("res://scenes/world/village_stage.tscn")
const CREATION_SCENE: String = "res://scenes/creation/character_creation.tscn"
const GAME_SCENE: String = "res://scenes/main.tscn"

## false nos testes: os botões não trocam de cena.
var auto_start: bool = true

var _cam: Camera3D
var _time: float = 0.0
var _menu: VBoxContainer
var _slots_panel: PanelContainer
var _slots_list: VBoxContainer
var _continue: Button
var _status: Label
var _back_btn: Button


func _ready() -> void:
	add_child(STAGE.instantiate())
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	_cam.add_child(ScreenOutline.new())
	_cam.make_current()
	_build_ui()
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var a: float = _time * 0.04
	var pos: Vector3 = Vector3(6.0 + sin(a) * 6.0, 4.0, 26.0 + cos(a) * 3.0)
	_cam.look_at_from_position(pos, Vector3(0.0, 6.0, -40.0))


## Save mais recente entre todos os slots ("" se não houver).
func latest_slot() -> String:
	var best: String = ""
	var best_time: int = -1
	for slot: String in SaveSystem.all_slots():
		var data: Dictionary = SaveSystem.read_valid(slot)
		if data.is_empty():
			continue
		var when: int = int(data.get("saved_at", 0)) if data.get("saved_at") is float or data.get("saved_at") is int else 0
		if when > best_time:
			best_time = when
			best = slot
	return best


func new_game() -> void:
	if auto_start:
		get_tree().change_scene_to_file(CREATION_SCENE)


func continue_game() -> void:
	load_game(latest_slot())


func load_game(slot: String) -> Error:
	var err: Error = SaveSystem.load_slot(slot)
	if err != OK:
		_status.text = "Não deu para carregar este save (erro %d)." % err
		return err
	if auto_start:
		get_tree().change_scene_to_file(GAME_SCENE)
	return OK


func show_slots(visible_now: bool) -> void:
	_slots_panel.visible = visible_now
	_menu.visible = not visible_now
	if visible_now:
		_fill_slots()
	else:
		_focus_first(_menu)


## Foco no primeiro botão ativo e visível (para jogar com controle).
func _focus_first(parent: Node) -> void:
	for b: Node in parent.find_children("*", "Button", true, false):
		var button: Button = b as Button
		if button.visible and not button.disabled and not button.is_queued_for_deletion():
			UiTheme.focus_later(button)
			return
	if _back_btn != null:
		UiTheme.focus_later(_back_btn)


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	var root: Control = Control.new()
	root.theme = UiTheme.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Menu"
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.offset_left = 80
	panel.offset_right = 80 + 520
	panel.offset_top = -220
	panel.offset_bottom = 220
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 14)
	panel.add_child(v)
	var title: Label = UiTheme.title_label("GRAND KINGDOM", 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub: Label = UiTheme.small_label("Crônicas de Aço · Ano 1187 da Chama", 20)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(HSeparator.new())

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override(&"separation", 12)
	_menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_menu)
	var new_btn: Button = _big_button("Novo jogo", new_game)
	_menu.add_child(new_btn)
	_continue = _big_button("Continuar", continue_game)
	_continue.disabled = latest_slot().is_empty()
	_menu.add_child(_continue)
	var load_btn: Button = _big_button("Carregar", show_slots.bind(true))
	_menu.add_child(load_btn)
	_menu.add_child(_big_button("Sair", func() -> void: get_tree().quit()))

	_slots_panel = PanelContainer.new()
	_slots_panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_slots_panel.visible = false
	_slots_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_slots_panel)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override(&"separation", 10)
	_slots_panel.add_child(sv)
	sv.add_child(UiTheme.title_label("Carregar", 26))
	_slots_list = VBoxContainer.new()
	_slots_list.add_theme_constant_override(&"separation", 8)
	sv.add_child(_slots_list)
	_back_btn = _big_button("Voltar", show_slots.bind(false))
	sv.add_child(_back_btn)

	_status = UiTheme.small_label("", 16, UiTheme.DANGER)
	v.add_child(_status)
	new_btn.grab_focus.call_deferred()


func _fill_slots() -> void:
	for child: Node in _slots_list.get_children():
		_slots_list.remove_child(child)
		child.queue_free()
	for slot: String in SaveSystem.all_slots():
		var slot_info: Dictionary = SaveSystem.slot_info(slot)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		_slots_list.add_child(row)
		var b: Button = Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var label: String = "Automático" if slot == SaveSystem.AUTO else "Espaço %s" % slot
		if slot_info["valid"]:
			b.text = "%s · %s · dia %d\n%s" % [label, slot_info["name"], slot_info["day"], slot_info["saved_at"]]
			b.pressed.connect(load_game.bind(slot))
		elif slot_info["exists"]:
			b.text = "%s · %s" % [label, SaveSystem.slot_label(slot_info)]
			b.disabled = true
		else:
			b.text = "%s · vazio" % label
			b.disabled = true
		row.add_child(b)
		if slot_info["exists"]:
			var del: Button = Button.new()
			del.text = "Apagar"
			del.tooltip_text = "Apaga este save para sempre (pede confirmação)"
			del.pressed.connect(func() -> void:
				if del.text == "Apagar":
					del.text = "Tem certeza?"
					return
				SaveSystem.delete_slot(slot)
				_continue.disabled = latest_slot().is_empty()
				_fill_slots())
			row.add_child(del)
	_focus_first(_slots_list)


func _big_button(text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override(&"font_size", 24)
	b.pressed.connect(action)
	return b
