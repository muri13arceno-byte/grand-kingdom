class_name EncounterBox
extends PanelContainer
## Encontro na estrada (M8): quem apareceu e o que fazer (teclas 1 a 4).
## Depois de uma escolha que não vira luta, mostra o que aconteceu e o botão
## de seguir viagem. Abre com o jogo pausado.

signal chosen(choice: String)
signal continue_requested

var _title: Label
var _text: Label
var _choices: VBoxContainer
var _ids: Array[String] = []
var _showing_result: bool = false


func _ready() -> void:
	name = "EncounterBox"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -460
	offset_right = 460
	offset_top = -260
	offset_bottom = 260
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 12)
	add_child(v)
	_title = UiTheme.title_label("", 30)
	v.add_child(_title)
	_text = UiTheme.small_label("", 19, UiTheme.INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(880, 0)
	v.add_child(_text)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override(&"separation", 6)
	v.add_child(_choices)


## Mostra o encontro e as escolhas.
func open(enc: Dictionary, mounted: bool) -> void:
	_showing_result = false
	_title.text = Encounters.title(enc)
	var where: String = "Entre %s e %s." % [WorldMap.place_name(enc["a"]), WorldMap.place_name(enc["b"])]
	_text.text = "%s\n\n%s" % [where, Encounters.text(enc)]
	_clear()
	_ids.clear()
	var i: int = 0
	for c: Dictionary in Encounters.choices(enc, mounted):
		i += 1
		var b: Button = Button.new()
		b.text = "%d. %s" % [i, c["text"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not c.get("ok", true)
		if b.disabled:
			b.text += "  (%s)" % c.get("why", "")
		var id: String = c["id"]
		b.pressed.connect(func() -> void: chosen.emit(id))
		_choices.add_child(b)
		_ids.append(id)
	visible = true
	UiTheme.focus_later(_choices.get_child(0) as Control)


## Resultado sem luta: o texto e o botão de seguir.
func show_result(text: String) -> void:
	_showing_result = true
	_text.text = text
	_clear()
	var b: Button = Button.new()
	b.name = "Continue"
	b.text = "1. Seguir viagem"
	b.pressed.connect(continue_requested.emit)
	_choices.add_child(b)
	UiTheme.focus_later(b)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for k: int in 4:
		if event.is_action_pressed(StringName("dialogue_%d" % (k + 1))):
			get_viewport().set_input_as_handled()
			if _showing_result:
				if k == 0:
					continue_requested.emit()
				return
			if k < _choices.get_child_count():
				var b: Button = _choices.get_child(k) as Button
				if b != null and not b.disabled:
					chosen.emit(_ids[k])
			return


func _clear() -> void:
	for c: Node in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
