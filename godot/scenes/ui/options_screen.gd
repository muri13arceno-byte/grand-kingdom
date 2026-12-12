class_name OptionsScreen
extends PanelContainer
## Opções e acessibilidade (M10): tamanho do texto, volumes, legendas de som,
## sensibilidade da câmera, eixo vertical invertido e os ícones das falas.
## Tudo vale na hora e fica salvo (GameSettings, fora do save do jogo).

signal close_requested

var _text_size: OptionButton
var _vol_all: HSlider
var _vol_fx: HSlider
var _captions: CheckButton
var _sens: HSlider
var _invert: CheckButton
var _icons: CheckButton
var _sens_label: Label


func _ready() -> void:
	name = "OptionsScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -440
	offset_right = 440
	offset_top = -300
	offset_bottom = 300
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 12)
	add_child(v)
	v.add_child(UiTheme.title_label("Opções e acessibilidade", 30))
	_text_size = OptionButton.new()
	_text_size.name = "TextSize"
	for n: String in GameSettings.TEXT_SCALE_NAMES:
		_text_size.add_item(n)
	_text_size.item_selected.connect(func(i: int) -> void:
		GameSettings.set_text_size(i)
		GameSettings.apply_text_scale(get_tree()))
	_row(v, "Tamanho do texto", _text_size)
	_vol_all = _slider("VolumeAll", 0.0, 100.0, func(x: float) -> void:
		GameSettings.set_volume(&"geral", x / 100.0)
		Sfx.apply_volumes())
	_row(v, "Volume geral", _vol_all)
	_vol_fx = _slider("VolumeFx", 0.0, 100.0, func(x: float) -> void:
		GameSettings.set_volume(&"efeitos", x / 100.0)
		Sfx.apply_volumes()
		Sfx.play("espada_choque", -6.0))
	_row(v, "Volume dos efeitos", _vol_fx)
	_captions = CheckButton.new()
	_captions.name = "Captions"
	_captions.text = "Legendas de sons (gritos, trompa, cascos, espadas)"
	_captions.toggled.connect(GameSettings.set_sound_captions)
	v.add_child(_captions)
	_sens_label = UiTheme.small_label("", 18, UiTheme.INK)
	_sens = _slider("Sensitivity", GameSettings.SENS_MIN * 100.0, GameSettings.SENS_MAX * 100.0, func(x: float) -> void:
		GameSettings.set_look_sensitivity(x / 100.0)
		_sens_label.text = "Sensibilidade da câmera: %d%%" % roundi(x))
	v.add_child(_sens_label)
	v.add_child(_sens)
	_invert = CheckButton.new()
	_invert.name = "InvertY"
	_invert.text = "Inverter o eixo vertical da câmera"
	_invert.toggled.connect(GameSettings.set_invert_y)
	v.add_child(_invert)
	_icons = CheckButton.new()
	_icons.name = "Icons"
	_icons.text = "Ícones de impacto nas falas"
	_icons.toggled.connect(GameSettings.set_dialogue_icons)
	v.add_child(_icons)
	var note: Label = UiTheme.small_label("Toda fala e todo aviso do jogo também aparecem escritos na tela. A lista de comandos fica na Ajuda (H).", 16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(820, 0)
	v.add_child(note)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Voltar (Esc)"
	close.pressed.connect(close_requested.emit)
	v.add_child(close)
	refresh()


func _row(parent: VBoxContainer, label: String, control: Control) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 16)
	parent.add_child(h)
	var l: Label = UiTheme.small_label(label, 18, UiTheme.INK)
	l.custom_minimum_size = Vector2(260, 0)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)


func _slider(n: String, lo: float, hi: float, on_change: Callable) -> HSlider:
	var s: HSlider = HSlider.new()
	s.name = n
	s.min_value = lo
	s.max_value = hi
	s.step = 5.0
	s.custom_minimum_size = Vector2(480, 32)
	s.value_changed.connect(on_change)
	return s


## Mostra os valores salvos (sem disparar os sinais).
func refresh() -> void:
	_text_size.select(GameSettings.text_size())
	_vol_all.set_value_no_signal(GameSettings.volume(&"geral") * 100.0)
	_vol_fx.set_value_no_signal(GameSettings.volume(&"efeitos") * 100.0)
	_captions.set_pressed_no_signal(GameSettings.sound_captions())
	_sens.set_value_no_signal(GameSettings.look_sensitivity() * 100.0)
	_sens_label.text = "Sensibilidade da câmera: %d%%" % roundi(GameSettings.look_sensitivity() * 100.0)
	_invert.set_pressed_no_signal(GameSettings.invert_y())
	_icons.set_pressed_no_signal(GameSettings.dialogue_icons())
