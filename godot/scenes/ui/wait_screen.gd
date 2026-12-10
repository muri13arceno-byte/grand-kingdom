class_name WaitScreen
extends PanelContainer
## Esperar (T): sentar e deixar o tempo passar (1 hora, 4 horas, até a noite
## ou até de manhã). Não dá em luta nem sangrando. A cena principal faz o
## tempo passar e as feridas andarem junto.

## Minutos de jogo escolhidos.
signal wait_chosen(minutes: float)
signal close_requested

var _info: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	name = "WaitScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -260
	offset_right = 260
	offset_top = -210
	offset_bottom = 210
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	add_child(v)
	v.add_child(UiTheme.title_label("Esperar", 30))
	_info = UiTheme.small_label("", 17, UiTheme.INK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(480, 0)
	v.add_child(_info)
	for i: int in 4:
		var b: Button = Button.new()
		b.name = "Wait%d" % (i + 1)
		v.add_child(b)
		_buttons.append(b)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Cancelar (T)"
	close.pressed.connect(close_requested.emit)
	v.add_child(close)


func refresh() -> void:
	_info.text = "%s · %s · %s" % [Calendar.date_text(GameState.day, GameState.year),
		Calendar.clock_text(GameState.minute), Weather.label(GameState.weather())]
	var night: bool = Calendar.is_night(GameState.minute, GameState.day)
	var sun: Vector2 = Calendar.SUN_TIMES[GameState.season()]
	var options: Array[Array] = [
		["Esperar 1 hora", 60.0],
		["Esperar 4 horas", 240.0],
		["Até o anoitecer", Calendar.minutes_until(GameState.minute, sun.y + 30.0)],
		["Até de manhã", Calendar.minutes_until_sunrise(GameState.minute, GameState.day)],
	]
	if night:
		options[2] = ["Até a meia-noite", Calendar.minutes_until(GameState.minute, 0.0)]
	for i: int in 4:
		var b: Button = _buttons[i]
		for c: Dictionary in b.pressed.get_connections():
			b.pressed.disconnect(c["callable"])
		b.text = "%s  (%s)" % [options[i][0], hours_text(float(options[i][1]))]
		b.pressed.connect(wait_chosen.emit.bind(float(options[i][1])))
	_buttons[0].grab_focus()


static func hours_text(minutes: float) -> String:
	var h: int = int(round(minutes / 60.0))
	if h < 1:
		return "%d min" % int(minutes)
	return "%d hora%s" % [h, "" if h == 1 else "s"]
