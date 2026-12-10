class_name TravelMapScreen
extends PanelContainer
## Mapa de viagem (M, M8): pergaminho desenhado por código com Valdória à
## esquerda, a estrada romana para o leste, os rios, a Serra de Ferro e
## Graumark do outro lado. Mostra onde você está, os lugares, as estradas com
## a distância, os exércitos marchando e, ao escolher um destino, o caminho,
## o tempo a pé e a cavalo e o perigo da estrada (em palavras).
## Abre com o jogo pausado.

signal close_requested
signal travel_requested(dest: StringName)

const MAP_SIZE: Vector2 = Vector2(1000, 600)
const INK: Color = Color("#4A3426")
const INK_LIGHT: Color = Color("#8A6A4E")
const SEA: Color = Color("#9DB8C4")
const RIVER: Color = Color("#5E8FB0")
const ROAD: Color = Color("#7A4E2E")
const GRAUMARK_TINT: Color = Color(0.42, 0.26, 0.24, 0.18)

var journey: Journey
var selected: StringName = &""

var _canvas: Control
var _title: Label
var _sub: Label
var _desc: Label
var _route: Label
var _times: Label
var _risk: Label
var _orders: Label
var _go: Button
var _status: Label
var _places: VBoxContainer


func _ready() -> void:
	name = "TravelMapScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -780
	offset_right = 780
	offset_top = -380
	offset_bottom = 380
	visible = false
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 20)
	add_child(h)
	var left: VBoxContainer = VBoxContainer.new()
	h.add_child(left)
	left.add_child(UiTheme.title_label("Valdória · a estrada do leste", 28))
	_canvas = Control.new()
	_canvas.name = "Map"
	_canvas.custom_minimum_size = MAP_SIZE
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_map_input)
	left.add_child(_canvas)
	left.add_child(UiTheme.small_label("Clique num lugar para ver o caminho. Bandeiras pretas e amarelas: Graumark. Azuis: Valdória.", 15))
	var right: VBoxContainer = VBoxContainer.new()
	right.custom_minimum_size = Vector2(480, 0)
	right.add_theme_constant_override(&"separation", 6)
	h.add_child(right)
	_title = UiTheme.title_label("", 26)
	right.add_child(_title)
	_sub = UiTheme.small_label("", 16, UiTheme.ACCENT)
	right.add_child(_sub)
	_desc = _wrap(right, 16, UiTheme.INK_SOFT)
	right.add_child(HSeparator.new())
	_route = _wrap(right, 17, UiTheme.INK)
	_times = _wrap(right, 17, UiTheme.INK)
	_risk = _wrap(right, 17, UiTheme.INK)
	_orders = _wrap(right, 16, UiTheme.ACCENT)
	_go = Button.new()
	_go.name = "Go"
	_go.text = "Partir"
	_go.pressed.connect(func() -> void:
		if selected != &"":
			travel_requested.emit(selected))
	right.add_child(_go)
	_status = _wrap(right, 16, UiTheme.DANGER)
	right.add_child(HSeparator.new())
	right.add_child(UiTheme.title_label("Lugares", 20))
	_places = VBoxContainer.new()
	_places.add_theme_constant_override(&"separation", 4)
	right.add_child(_places)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Fechar (M)"
	close.pressed.connect(close_requested.emit)
	right.add_child(close)


func _wrap(parent: Control, size: int, color: Color) -> Label:
	var l: Label = UiTheme.small_label("", size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	parent.add_child(l)
	return l


func open(j: Journey) -> void:
	journey = j
	_status.text = ""
	if selected == &"" or selected == GameState.region:
		selected = _default_target()
	refresh()


## Primeiro destino sugerido: onde há ordem para entregar, senão o próximo lugar.
func _default_target() -> StringName:
	for o: Dictionary in Orders.active():
		var to: StringName = StringName(String(o["to"]))
		if to != GameState.region:
			return to
	if not GameState.road.is_empty():
		return GameState.road["dest"]
	for id: StringName in WorldMap.neighbors(GameState.region):
		return id
	return WorldMap.START


func select(id: StringName) -> void:
	selected = id
	_status.text = ""
	refresh()


func refresh() -> void:
	for c: Node in _places.get_children():
		_places.remove_child(c)
		c.queue_free()
	for id: StringName in WorldMap.visible_places():
		var b: Button = Button.new()
		var here: String = "  (você está aqui)" if id == GameState.region else ""
		b.text = "%s%s" % [WorldMap.place_name(id), here]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(select.bind(id))
		_places.add_child(b)
	var p: Dictionary = WorldMap.place(selected)
	_title.text = WorldMap.place_name(selected)
	_sub.text = String(p.get("sub", ""))
	_desc.text = String(p.get("desc", ""))
	_route.text = ""
	_times.text = ""
	_risk.text = ""
	_orders.text = _orders_text(selected)
	var why: String = journey.travel_block(selected) if journey != null else "Sem viagem aqui."
	if journey != null and selected != GameState.region and WorldMap.can_enter(selected):
		var legs: Array[Dictionary] = journey.trip(selected)
		if not legs.is_empty():
			var names: PackedStringArray = []
			names.append(WorldMap.place_name(GameState.region) if GameState.region != WorldMap.ROAD else "onde você está")
			var worst: float = 0.0
			var night: bool = Calendar.daylight(GameState.minute, GameState.day) < 0.3
			for leg: Dictionary in legs:
				names.append(WorldMap.place_name(leg["b"]))
				worst = maxf(worst, WorldMap.leg_danger(leg["a"], leg["b"], WorldMap.now_days(), night))
			var t: Dictionary = journey.trip_hours(selected)
			_route.text = "Caminho: %s (%d km)" % [" → ".join(names), roundi(float(t["km"]))]
			if t["mounted"]:
				_times.text = "No lombo do %s: %s (a pé seriam %s)" % [journey.horse.horse_name,
					WorldMap.hours_text(t["horse"]), WorldMap.hours_text(t["foot"])]
			else:
				_times.text = "A pé: %s · a cavalo seria %s (o Yesun vende)" % [WorldMap.hours_text(t["foot"]),
					WorldMap.hours_text(WorldMap.hours(float(t["km"]), true))]
			_risk.text = "Estrada %s%s." % [WorldMap.danger_word(worst), " (e é noite)" if night else ""]
	_go.disabled = not why.is_empty()
	_go.text = "Partir para %s" % WorldMap.place_name(selected) if why.is_empty() else "Partir"
	if not why.is_empty() and selected != GameState.region:
		_status.text = why
	_canvas.queue_redraw()


static func _orders_text(id: StringName) -> String:
	var lines: PackedStringArray = []
	for o: Dictionary in Orders.active():
		if StringName(String(o["to"])) == id:
			lines.append("Ordem: %s (até o dia %d)" % [o["title"], o["deadline"]])
		elif o["kind"] == "caca" and o.get("stage") != "vencido" and (StringName(String(o["a"])) == id or StringName(String(o["b"])) == id):
			lines.append("Caça: %s" % o["title"])
	return "\n".join(lines)


func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best: StringName = &""
		var best_d: float = 40.0
		for id: StringName in WorldMap.visible_places():
			var d: float = (event.position as Vector2).distance_to(WorldMap.place(id)["pos"])
			if d < best_d:
				best_d = d
				best = id
		if best != &"":
			select(best)


# ---------------------------------------------------------------- desenho

func _draw_map() -> void:
	var c: Control = _canvas
	var r: Rect2 = Rect2(Vector2.ZERO, MAP_SIZE)
	c.draw_rect(r, Color("#EFDDB5"))
	# Manchas do papel e borda queimada.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1187
	for i: int in 40:
		c.draw_circle(Vector2(rng.randf() * MAP_SIZE.x, rng.randf() * MAP_SIZE.y), rng.randf_range(20, 70),
			Color(0.6, 0.45, 0.25, 0.035))
	for k: int in 10:
		var m: float = k * 2.0
		c.draw_rect(Rect2(Vector2(m, m), MAP_SIZE - Vector2(m, m) * 2.0), Color(0.45, 0.3, 0.15, 0.05), false, 2.0)
	# Graumark: tudo depois do rio Eisen, com hachura.
	var eisen: PackedVector2Array = PackedVector2Array([Vector2(810, 0), Vector2(790, 120), Vector2(815, 230),
		Vector2(800, 330), Vector2(830, 450), Vector2(815, 600)])
	var gm: PackedVector2Array = eisen.duplicate()
	gm.append(Vector2(1000, 600))
	gm.append(Vector2(1000, 0))
	c.draw_colored_polygon(gm, GRAUMARK_TINT)
	for y: int in range(0, 600, 16):
		c.draw_line(Vector2(840, y), Vector2(1000, y + 50), Color(0.42, 0.26, 0.24, 0.12), 1.0)
	# Mar Estreito no sul.
	var sea: PackedVector2Array = PackedVector2Array([Vector2(0, 520), Vector2(180, 540), Vector2(380, 560),
		Vector2(520, 600), Vector2(0, 600)])
	c.draw_colored_polygon(sea, SEA)
	_label("Mar Estreito", Vector2(150, 578), 15, INK_LIGHT)
	# Rios: Eisen (fronteira), Vau Cinzento (norte–sul pelo vau) e Alder.
	c.draw_polyline(eisen, RIVER, 4.0, true)
	c.draw_polyline(PackedVector2Array([Vector2(300, 0), Vector2(320, 140), Vector2(332, 290), Vector2(350, 420),
		Vector2(380, 560)]), RIVER, 3.0, true)
	c.draw_polyline(PackedVector2Array([Vector2(40, 200), Vector2(100, 300), Vector2(118, 340), Vector2(150, 450),
		Vector2(180, 540)]), RIVER, 3.0, true)
	_label("rio Alder", Vector2(30, 260), 13, RIVER.darkened(0.2))
	_label("rio Vau Cinzento", Vector2(338, 160), 13, RIVER.darkened(0.2))
	_label("rio Eisen", Vector2(745, 560), 13, RIVER.darkened(0.2))
	# Serra de Ferro.
	for i: int in 9:
		var base: Vector2 = Vector2(860 + (i % 3) * 40, 70 + i * 55)
		c.draw_colored_polygon(PackedVector2Array([base + Vector2(-22, 18), base + Vector2(0, -22), base + Vector2(22, 18)]),
			Color("#9C8A78"))
		c.draw_polyline(PackedVector2Array([base + Vector2(-22, 18), base + Vector2(0, -22), base + Vector2(22, 18)]), INK, 1.5)
	_label("SERRA DE FERRO", Vector2(850, 40), 14, INK)
	_label("GRAUMARK", Vector2(880, 590), 20, Color("#6E2A26"))
	# Matas: Varn no norte, a mata do Marco Velho.
	for i: int in 26:
		var fp: Vector2 = Vector2(rng.randf_range(160, 640), rng.randf_range(30, 150))
		_tree_icon(fp)
	_label("Floresta de Varn", Vector2(330, 105), 15, INK_LIGHT)
	for i: int in 16:
		var fp2: Vector2 = Vector2(rng.randf_range(450, 640), rng.randf_range(300, 420))
		if fp2.distance_to(WorldMap.place(&"marco_velho")["pos"]) > 28.0:
			_tree_icon(fp2)
	# Trigais em volta de Aldermarch.
	for i: int in 12:
		var wp: Vector2 = Vector2(rng.randf_range(60, 260), rng.randf_range(360, 480))
		c.draw_line(wp, wp + Vector2(14, 0), Color("#C9A24A"), 2.0)
		c.draw_line(wp + Vector2(2, 4), wp + Vector2(16, 4), Color("#C9A24A"), 2.0)
	_label("VALDÓRIA", Vector2(40, 40), 22, Color("#2F4E86"))
	_label("Marca do Leste", Vector2(640, 220), 15, INK_LIGHT)
	# Estradas.
	for road: Dictionary in WorldMap.ROADS:
		var a: Vector2 = WorldMap.place(road["a"])["pos"]
		var b: Vector2 = WorldMap.place(road["b"])["pos"]
		var closed: bool = road.get("closed", false)
		_dashed(a, b, Color("#9E3A32") if closed else ROAD, 3.0 if not closed else 2.0, 10.0 if not closed else 5.0)
		var mid: Vector2 = (a + b) * 0.5 + Vector2(0, -12)
		if not closed:
			_label("%d km" % int(road["km"]), mid - Vector2(18, 0), 13, INK_LIGHT)
	# Caminho escolhido.
	if journey != null and selected != GameState.region and WorldMap.can_enter(selected):
		var pts: PackedVector2Array = PackedVector2Array([_you_pos()])
		for leg: Dictionary in journey.trip(selected):
			pts.append(WorldMap.place(leg["b"])["pos"])
		if pts.size() > 1:
			c.draw_polyline(pts, Color("#C9A24A"), 6.0, true)
	# Lugares.
	for id: StringName in WorldMap.visible_places():
		_place_icon(id)
	# Exércitos.
	var t: float = WorldMap.now_days()
	for army: Dictionary in WorldMap.ARMIES:
		var p: Vector2 = WorldMap.army_pos(army, t)
		_army_icon(p, army["faction"] == &"graumark", String(army["name"]))
	# Você.
	var you: Vector2 = _you_pos()
	c.draw_circle(you + Vector2(0, 2), 10.0, Color(0, 0, 0, 0.25))
	c.draw_circle(you, 9.0, Color("#B8452E"))
	c.draw_circle(you, 4.0, Color("#F4E7C9"))
	_label("você", you + Vector2(12, -10), 14, Color("#B8452E"))
	# Rosa dos ventos.
	var rose: Vector2 = Vector2(940, 520)
	c.draw_circle(rose, 26.0, Color(0.45, 0.3, 0.15, 0.12))
	c.draw_colored_polygon(PackedVector2Array([rose + Vector2(0, -26), rose + Vector2(6, 0), rose + Vector2(-6, 0)]), INK)
	c.draw_colored_polygon(PackedVector2Array([rose + Vector2(0, 26), rose + Vector2(6, 0), rose + Vector2(-6, 0)]), INK_LIGHT)
	_label("N", rose + Vector2(-5, -32), 14, INK)


func _you_pos() -> Vector2:
	if GameState.region == WorldMap.ROAD and not GameState.road.is_empty():
		var a: Vector2 = WorldMap.place(GameState.road["a"])["pos"]
		var b: Vector2 = WorldMap.place(GameState.road["b"])["pos"]
		return a.lerp(b, float(GameState.road["f"]))
	return WorldMap.place(GameState.region).get("pos", Vector2.ZERO)


func _place_icon(id: StringName) -> void:
	var c: Control = _canvas
	var p: Dictionary = WorldMap.place(id)
	var pos: Vector2 = p["pos"]
	var enter: bool = p.get("enter", false)
	if id == selected:
		c.draw_arc(pos, 20.0, 0.0, TAU, 32, Color("#C9A24A"), 3.0, true)
	match id:
		&"aldermarch":
			c.draw_rect(Rect2(pos - Vector2(14, 10), Vector2(28, 20)), Color("#E9E4DA"))
			c.draw_rect(Rect2(pos - Vector2(14, 10), Vector2(28, 20)), INK, false, 2.0)
			c.draw_rect(Rect2(pos + Vector2(-4, -24), Vector2(8, 14)), Color("#FFFFFF"))
			c.draw_rect(Rect2(pos + Vector2(-4, -24), Vector2(8, 14)), INK, false, 1.5)
			c.draw_colored_polygon(PackedVector2Array([pos + Vector2(-6, -24), pos + Vector2(0, -32), pos + Vector2(6, -24)]), Palette.VALDORIA_BLUE)
		&"tornemor", &"rocabrava":
			var col: Color = Color("#8A817A")
			c.draw_rect(Rect2(pos - Vector2(12, 8), Vector2(24, 16)), col)
			c.draw_rect(Rect2(pos - Vector2(12, 8), Vector2(24, 16)), INK, false, 2.0)
			for x: float in [-12.0, 6.0]:
				c.draw_rect(Rect2(pos + Vector2(x, -16), Vector2(6, 8)), col)
			if id == &"tornemor":
				for k: int in 3:
					c.draw_circle(pos + Vector2(-6 + k * 6, -24 - k * 6), 5.0 + k * 1.5, Color(0.3, 0.3, 0.32, 0.35))
			_flag(pos + Vector2(14, -8), id == &"rocabrava")
		&"acampamento":
			for k: int in 3:
				var tp: Vector2 = pos + Vector2(-14 + k * 14, 4)
				c.draw_colored_polygon(PackedVector2Array([tp + Vector2(-7, 6), tp + Vector2(0, -8), tp + Vector2(7, 6)]), Color("#E6DCC4"))
				c.draw_polyline(PackedVector2Array([tp + Vector2(-7, 6), tp + Vector2(0, -8), tp + Vector2(7, 6)]), INK, 1.5)
			_flag(pos + Vector2(0, -12), false)
		_:
			for k: int in 2:
				var hp: Vector2 = pos + Vector2(-8 + k * 14, 0)
				c.draw_rect(Rect2(hp - Vector2(6, 4), Vector2(12, 10)), Color("#E9E4DA"))
				c.draw_colored_polygon(PackedVector2Array([hp + Vector2(-8, -4), hp + Vector2(0, -12), hp + Vector2(8, -4)]), Color("#A8412E"))
	var name: String = WorldMap.place_name(id)
	_label_c(name, pos.x, pos.y + 34, 17, INK if enter else Color("#7A2E2E"))


func _flag(at: Vector2, graumark: bool) -> void:
	var c: Control = _canvas
	c.draw_line(at, at + Vector2(0, -18), INK, 2.0)
	var col: Color = Color("#2E2A2C") if graumark else Palette.VALDORIA_BLUE
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -18), at + Vector2(14, -14), at + Vector2(0, -10)]), col)
	if graumark:
		c.draw_circle(at + Vector2(5, -14), 2.2, Color("#C9A227"))


func _army_icon(p: Vector2, graumark: bool, label: String) -> void:
	var c: Control = _canvas
	c.draw_circle(p + Vector2(0, 2), 9.0, Color(0, 0, 0, 0.2))
	c.draw_circle(p, 8.0, Color("#2E2A2C") if graumark else Palette.VALDORIA_BLUE)
	c.draw_circle(p, 3.5, Color("#C9A227") if graumark else Palette.VALDORIA_SILVER)
	_flag(p + Vector2(6, -4), graumark)
	_label_c(label, p.x, p.y - 26, 12, Color("#6E2A26") if graumark else Color("#2F4E86"))


func _tree_icon(p: Vector2) -> void:
	_canvas.draw_line(p, p + Vector2(0, 8), INK_LIGHT, 1.5)
	_canvas.draw_circle(p, 6.0, Color("#7E9A5A"))
	_canvas.draw_arc(p, 6.0, 0.0, TAU, 12, Color("#5A6E40"), 1.0)


func _dashed(a: Vector2, b: Vector2, color: Color, width: float, dash: float) -> void:
	var len: float = a.distance_to(b)
	var dir: Vector2 = (b - a) / maxf(len, 0.001)
	var d: float = 0.0
	while d < len:
		_canvas.draw_line(a + dir * d, a + dir * minf(d + dash, len), color, width, true)
		d += dash * 1.8


func _label(text: String, at: Vector2, size: int, color: Color, outline: bool = true) -> void:
	var font: Font = ThemeDB.fallback_font
	if outline:
		_canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.96, 0.91, 0.79, 0.9))
	_canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Texto centrado em x.
func _label_c(text: String, center_x: float, y: float, size: int, color: Color) -> void:
	var w: float = ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_label(text, Vector2(center_x - w * 0.5, y), size, color)
