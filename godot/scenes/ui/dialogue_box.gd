class_name DialogueBox
extends PanelContainer
## Caixa de conversa (M5): quem fala, o que diz e as 4 falas do jogador, cada
## uma com número, texto e ícones de impacto. Fala trancada aparece apagada,
## com cadeado e o motivo. Teclas 1 a 4 (controle: A, B, X, Y) ou clique.
## O jogo fica parado enquanto ela está aberta (escolha 2A).

## A conversa acabou: resposta final do NPC, avisos e briga pedida ("" = nenhuma).
signal finished(speaker: String, reply: String, notices: PackedStringArray, fight: String)

const KEYS: Array[StringName] = [&"dialogue_1", &"dialogue_2", &"dialogue_3", &"dialogue_4"]
const PAD_LABELS: Array[String] = ["A", "B", "X", "Y"]

var runner: DialogueRunner = DialogueRunner.new()
var show_icons: bool = true

var _speaker: Label
var _text: Label
var _check: Label
var _rows: VBoxContainer
var _buttons: Array[Button] = []
var _speaker_name: String = ""


func _ready() -> void:
	name = "DialogueBox"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -700
	offset_right = 700
	# Cresce para cima só o que o texto pede.
	offset_top = -36
	offset_bottom = -36
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	add_child(v)
	_speaker = UiTheme.title_label("", 26)
	_speaker.add_theme_color_override(&"font_color", UiTheme.ACCENT)
	v.add_child(_speaker)
	_text = UiTheme.small_label("", 22, UiTheme.INK)
	_text.custom_minimum_size = Vector2(1300, 0)
	v.add_child(_text)
	_check = UiTheme.small_label("", 17, UiTheme.DANGER)
	_check.visible = false
	v.add_child(_check)
	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 6)
	v.add_child(_rows)
	for i: int in 4:
		var b: Button = Button.new()
		b.name = "Fala%d" % (i + 1)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(1300, 50)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(pick.bind(i))
		# Espaço à direita para os ícones.
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			var sb: StyleBox = theme.get_stylebox(state, &"Button").duplicate()
			sb.content_margin_right = 330
			sb.content_margin_left = 16
			b.add_theme_stylebox_override(state, sb)
		_rows.add_child(b)
		_buttons.append(b)


## Abre a conversa. false = o NPC não tem nada a dizer agora.
func open(data: DialogueData) -> bool:
	show_icons = GameSettings.dialogue_icons()
	if not runner.start(data):
		return false
	visible = true
	_check.visible = false
	_refresh()
	return true


func _refresh() -> void:
	_speaker_name = runner.speaker()
	_speaker.text = _speaker_name
	_text.text = runner.text()
	var opts: Array[Dictionary] = runner.options()
	var first: Button = null
	for i: int in 4:
		var b: Button = _buttons[i]
		for child: Node in b.get_children():
			child.queue_free()
		var o: Dictionary = opts[i] if i < opts.size() else {"text": "", "locked": true, "why": "", "icons": []}
		var locked: bool = o["locked"]
		b.disabled = locked
		b.tooltip_text = String(o["why"]) if locked else ""
		b.text = "%d.  %s" % [i + 1, o["text"]]
		var icons: Array = (o["icons"] as Array).duplicate() if show_icons else []
		if locked:
			# O cadeado e o motivo aparecem mesmo no modo imersivo.
			icons.push_front({"kind": "cadeado", "label": o["why"], "tip": o["why"]})
		_add_icons(b, icons, locked)
		if not locked and first == null:
			first = b
	if first != null:
		UiTheme.focus_later(first)


## Ícones à direita do botão (sem tirar o clique do botão).
func _add_icons(b: Button, icons: Array, locked: bool) -> void:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	box.offset_right = -12
	box.offset_left = -12
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.offset_top = -13
	box.offset_bottom = 13
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	for info: Variant in icons:
		var icon: ImpactIcon = ImpactIcon.make(info as Dictionary)
		if locked and icon.kind != "cadeado":
			icon.modulate = Color(1, 1, 1, 0.4)
		box.add_child(icon)
	b.add_child(box)


func pick(i: int) -> void:
	if not visible or not runner.choose(i):
		return
	if runner.last_check != null:
		_check.text = "Teste de habilidade: %s" % ("passou" if runner.last_check else "falhou")
		_check.add_theme_color_override(&"font_color", Color("#3E7A3A") if runner.last_check else UiTheme.DANGER)
		_check.visible = true
	else:
		_check.visible = false
	if runner.is_open():
		_refresh()
		return
	visible = false
	finished.emit(_speaker_name, runner.reply, runner.notices, runner.fight)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for i: int in 4:
		if event.is_action_pressed(KEYS[i]):
			pick(i)
			get_viewport().set_input_as_handled()
			return
