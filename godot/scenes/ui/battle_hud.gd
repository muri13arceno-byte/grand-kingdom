class_name BattleHud
extends Control
## Tela da batalha (M9): seus esquadrões (tecla, quantos de pé, formação,
## ordem e moral), os do inimigo, a fase do cerco (portão e praça), a linha das
## ordens e o relatório do fim.

signal report_closed

const COL_MINE: Color = Color("#2C4E8A")
const COL_THEIRS: Color = Color("#5A3A30")
const COL_OTHER: Color = Color("#3E4A5C")

var battle: Battle
var _mine: VBoxContainer
var _theirs: VBoxContainer
var _phase: Label
var _goal: Label
var _bar: ProgressBar
var _bar_label: Label
var _orders: Label
var _fade: ColorRect
var _report: PanelContainer
var _report_text: Label
var _refresh_acc: float = 0.0


func _ready() -> void:
	name = "BattleHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	visible = false
	_mine = _column(Control.PRESET_TOP_LEFT, 16, 120)
	_theirs = _column(Control.PRESET_TOP_RIGHT, -16, 120)
	var top: VBoxContainer = VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_top = 52
	top.offset_left = -300
	top.offset_right = 300
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_phase = _shadow_label(24, Color("#F6D04D"))
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_phase)
	_goal = _shadow_label(16, Color.WHITE)
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_goal)
	_bar_label = _shadow_label(15, Color.WHITE)
	_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_bar_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(360, 14)
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.add_child(_bar)
	_orders = _shadow_label(16, Color.WHITE)
	_orders.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_orders.offset_top = -64
	_orders.offset_bottom = -40
	_orders.offset_left = -640
	_orders.offset_right = 640
	_orders.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_orders)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_build_report()


func setup(b: Battle) -> void:
	battle = b
	b.started.connect(func(_t: String) -> void:
		visible = true
		if b.state == Battle.State.DEPLOY:
			_phase.text = b.title
			_goal.text = "Os esquadrões estão tomando posição..."
		refresh())
	b.changed.connect(refresh)
	b.phase_changed.connect(func(_i: int, t: String, g: String) -> void:
		_phase.text = t
		_goal.text = g
		refresh())


func _process(delta: float) -> void:
	if battle == null or not visible:
		return
	# Ordens que o inimigo muda sozinho não avisam: refaz o painel de vez em quando.
	_refresh_acc += delta
	if _refresh_acc >= 0.5 and battle.is_busy():
		_refresh_acc = 0.0
		refresh()
	var cut: bool = battle.state == Battle.State.CUT
	_fade.color.a = move_toward(_fade.color.a, 1.0 if cut else 0.0, delta * 1.6)


func refresh() -> void:
	if battle == null:
		return
	_clear(_mine)
	_clear(_theirs)
	_mine.add_child(_shadow_label(17, Color("#BFD3F2"), "Valdória"))
	for i: int in battle.mine.size():
		var s: Squad = battle.mine[i]
		var chosen: bool = battle.selected.has(s) or battle.selected.is_empty()
		var yours: bool = battle.player_commands(s)
		_mine.add_child(_squad_row("F%d" % (i + 1), s, chosen and yours, COL_MINE if yours else COL_OTHER))
	_mine.add_child(_shadow_label(14, Color("#DDE6F2"), "F5 · todos os seus"))
	_theirs.add_child(_shadow_label(17, Color("#F2C9BF"), "Graumark"))
	for s: Squad in battle.squads:
		if s.side == 1 and s.size_at_start > 0:
			_theirs.add_child(_squad_row("", s, false, COL_THEIRS))
	var gate: bool = battle.mode == &"cerco" and battle.siege_phase <= WarRules.SiegePhase.PORTAO
	if gate:
		_bar_label.text = "Portão: %d%%" % int(round(battle.gate_hp))
		_bar.value = battle.gate_hp
		_bar.max_value = WarRules.GATE_HP
	elif battle.mode == &"cerco":
		_bar_label.text = "Praça tomada: %d%%" % int(round(battle.capture * 100.0))
		_bar.value = battle.capture * 100.0
		_bar.max_value = 100.0
	_bar.visible = battle.mode == &"cerco"
	_bar_label.visible = _bar.visible
	_orders.text = "1 Carregar · 2 Segurar aqui · 3 Seguir você · 4 Recuar · 5 Avançar · 6 Formação · 7 Arqueiros atiram/seguram"


func _squad_row(key: String, s: Squad, chosen: bool, col: Color) -> Control:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: Color = col if chosen else col.darkened(0.5)
	bg.a = 0.82
	p.add_theme_stylebox_override(&"panel", UiTheme.box(bg, Color(1, 1, 1, 0.6) if chosen else Color(0, 0, 0, 0.3), 2, 6, 6))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	p.add_child(v)
	var head: String = ("%s  " % key if not key.is_empty() else "") + s.label
	var state: String = "fugiu" if s.is_routed else ("firme" if s.morale >= 60.0 else "abalado")
	if s.alive_count() == 0:
		state = "recuaram para a torre" if s.on_wall and battle.siege_phase >= WarRules.SiegePhase.PRACA \
			else "caíram todos"
	var l: Label = _shadow_label(15, Color.WHITE, "%s · %d/%d" % [head, s.alive_count(), s.size_at_start])
	v.add_child(l)
	var info: String = "%s · %s · %s" % [WarRules.FORMATION_LABELS.get(s.formation, ""), WarRules.ORDER_LABELS.get(s.order, ""), state]
	if s.side == 0 and not battle.player_commands(s):
		info += " · manda: %s" % s.officer
	if s.kind == WarRules.Kind.ARQUEIROS:
		info += " · " + ("atirando" if s.fire_at_will else "fogo seguro")
	v.add_child(_shadow_label(13, Color(1, 1, 1, 0.85), info))
	var m: ProgressBar = ProgressBar.new()
	m.custom_minimum_size = Vector2(260, 6)
	m.show_percentage = false
	m.max_value = 100.0
	m.value = s.morale
	v.add_child(m)
	return p


func _column(preset: int, x: float, y: float) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_preset(preset)
	v.offset_top = y
	if x >= 0.0:
		v.offset_left = x
		v.offset_right = x + 300
	else:
		v.offset_left = x - 300
		v.offset_right = x
		v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.add_theme_constant_override(&"separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	return v


func _shadow_label(size: int, color: Color, text: String = "") -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0.12, 0.08, 0.07))
	l.add_theme_constant_override(&"outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_report() -> void:
	_report = PanelContainer.new()
	_report.name = "Report"
	_report.set_anchors_preset(Control.PRESET_CENTER)
	_report.offset_left = -420
	_report.offset_right = 420
	_report.offset_top = -110
	_report.offset_bottom = 110
	_report.grow_vertical = Control.GROW_DIRECTION_BOTH
	_report.visible = false
	add_child(_report)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	_report.add_child(v)
	v.add_child(UiTheme.title_label("Depois da batalha", 30))
	_report_text = UiTheme.small_label("", 18, UiTheme.INK)
	_report_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_text.custom_minimum_size = Vector2(800, 0)
	v.add_child(_report_text)
	var ok: Button = Button.new()
	ok.name = "Continue"
	ok.text = "Voltar ao acampamento"
	ok.pressed.connect(func() -> void:
		_report.visible = false
		visible = false
		report_closed.emit())
	v.add_child(ok)


func is_report_open() -> bool:
	return _report != null and _report.visible


func show_report(rep: Dictionary, notes: PackedStringArray) -> void:
	visible = true
	_clear(_mine)
	_clear(_theirs)
	_phase.text = ""
	_goal.text = ""
	_bar.visible = false
	_bar_label.visible = false
	_orders.text = ""
	_fade.color.a = 0.0
	var won: bool = rep.get("result", "") == "venceu"
	var lines: PackedStringArray = []
	lines.append("%s: %s." % [rep.get("title", "Batalha"), "vitória" if won else "derrota"])
	var lost: Array = rep.get("lost", [0, 0])
	lines.append("Caíram %d dos nossos e %d de Graumark. Você derrubou %d." % [int(lost[0]), int(lost[1]), int(rep.get("kills", 0))])
	if bool(rep.get("player_fell", false)):
		lines.append("Você caiu no meio da luta e acordou na tenda do cirurgião, costurado.")
	lines.append_array(notes)
	_report_text.text = "\n".join(lines)
	_report.visible = true
	UiTheme.focus_later(_report.find_child("Continue", true, false) as Button)


func _clear(box: Control) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
