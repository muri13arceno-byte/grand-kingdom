class_name ImpactIcon
extends Control
## Ícone de impacto de uma fala (GDD, "Diálogo"), desenhado por código: o
## símbolo e, ao lado, 1 a 3 setas para cima (verde) ou para baixo (vermelho).
## Passar o mouse mostra o texto (tooltip).

const INK: Color = Color("#3A2A20")
const UP: Color = Color("#3E7A3A")
const DOWN: Color = Color("#A63A30")
const GOLD: Color = Color("#C9A24A")
const ICON: float = 30.0

var kind: String = ""
var dir: int = 0
var amount: int = 0
var tint: Color = INK
## Texto pequeno ao lado (nome da habilidade no livro).
var label: String = ""


static func make(info: Dictionary) -> ImpactIcon:
	var i: ImpactIcon = ImpactIcon.new()
	i.kind = String(info.get("kind", ""))
	i.dir = int(info.get("dir", 0))
	i.amount = int(info.get("size", 0))
	i.tint = info.get("color", INK)
	i.label = String(info.get("label", ""))
	i.tooltip_text = String(info.get("tip", ""))
	return i


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var w: float = ICON + (amount * 8.0 + 3.0 if dir != 0 else 0.0)
	if not label.is_empty():
		w += get_theme_default_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 4.0
	custom_minimum_size = Vector2(w, ICON)


func _draw() -> void:
	# Os desenhos são feitos para 26 px; escala para o tamanho do ícone.
	var k: float = ICON / 26.0
	draw_set_transform(Vector2((ICON - 26.0 * k) * 0.5, (ICON - 26.0 * k) * 0.5), 0.0, Vector2(k, k))
	var c: Vector2 = Vector2(13.0, 13.0)
	match kind:
		"brasao": _crest(c)
		"olho": _eye(c)
		"rosto": _face(c)
		"espadas": _swords(c)
		"moeda": _coin(c)
		"pergaminho": _scroll(c)
		"chama": _flame(c)
		"testemunha": _witness(c)
		"livro": _book(c)
		"ampulheta": _hourglass(c)
		"coroa": _crown(c)
		"divisa": _chevron(c)
		"cadeado": _lock(c)
	draw_set_transform(Vector2.ZERO)
	var mid: float = ICON * 0.5
	var x: float = ICON + 1.0
	if dir != 0:
		for i: int in amount:
			_arrow(Vector2(x + 4.0 + i * 8.0, mid), dir)
		x += amount * 8.0 + 3.0
	if not label.is_empty():
		draw_string(get_theme_default_font(), Vector2(x + 2.0, mid + 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)


func _arrow(at: Vector2, d: int) -> void:
	var s: float = 4.2
	var col: Color = UP if d > 0 else DOWN
	var pts: PackedVector2Array
	if d > 0:
		pts = [at + Vector2(0, -s * 1.6), at + Vector2(s, -s * 0.2), at + Vector2(-s, -s * 0.2)]
		draw_rect(Rect2(at + Vector2(-1.2, -s * 0.3), Vector2(2.4, s * 1.8)), col)
	else:
		pts = [at + Vector2(0, s * 1.6), at + Vector2(s, s * 0.2), at + Vector2(-s, s * 0.2)]
		draw_rect(Rect2(at + Vector2(-1.2, -s * 1.5), Vector2(2.4, s * 1.8)), col)
	draw_colored_polygon(pts, col)


func _crest(c: Vector2) -> void:
	var pts: PackedVector2Array = [c + Vector2(-9, -10), c + Vector2(9, -10), c + Vector2(9, 1),
		c + Vector2(0, 11), c + Vector2(-9, 1)]
	draw_colored_polygon(pts, tint)
	pts.append(pts[0])
	draw_polyline(pts, INK, 1.6, true)
	# Torre de Valdória em prata.
	draw_rect(Rect2(c + Vector2(-2.5, -5), Vector2(5, 9)), Color("#E8ECF2"))
	draw_rect(Rect2(c + Vector2(-4, -7), Vector2(8, 2.5)), Color("#E8ECF2"))


func _eye(c: Vector2) -> void:
	var top: PackedVector2Array = []
	var bottom: PackedVector2Array = []
	for i: int in 13:
		var t: float = float(i) / 12.0
		var x: float = lerpf(-11.0, 11.0, t)
		var h: float = sin(t * PI) * 7.0
		top.append(c + Vector2(x, -h))
		bottom.append(c + Vector2(x, h))
	var shape: PackedVector2Array = top.duplicate()
	for i: int in range(bottom.size() - 2, 0, -1):
		shape.append(bottom[i])
	draw_colored_polygon(shape, Color("#FBF4E2"))
	draw_polyline(top, INK, 1.8, true)
	draw_polyline(bottom, INK, 1.8, true)
	draw_circle(c, 4.2, Color("#4A6E9E"))
	draw_circle(c, 2.0, INK)


func _face(c: Vector2) -> void:
	draw_circle(c, 10.0, Color("#E7B98C"))
	draw_arc(c, 10.0, 0, TAU, 28, INK, 1.6, true)
	draw_circle(c + Vector2(-3.5, -2.5), 1.4, INK)
	draw_circle(c + Vector2(3.5, -2.5), 1.4, INK)
	if dir >= 0:
		draw_arc(c + Vector2(0, 1), 5.0, 0.3, PI - 0.3, 10, INK, 1.6, true)
	else:
		draw_arc(c + Vector2(0, 8), 5.0, PI + 0.4, TAU - 0.4, 10, INK, 1.6, true)


func _swords(c: Vector2) -> void:
	for s: float in [-1.0, 1.0]:
		var a: Vector2 = c + Vector2(-9.0 * s, 9.0)
		var b: Vector2 = c + Vector2(9.0 * s, -9.0)
		draw_line(a, b, Color("#B8C0CA"), 3.2, true)
		draw_line(a, b, INK, 1.0, true)
		var guard: Vector2 = a.lerp(b, 0.25)
		var perp: Vector2 = (b - a).normalized().orthogonal() * 4.0
		draw_line(guard - perp, guard + perp, Color("#8B5A33"), 2.6, true)


func _coin(c: Vector2) -> void:
	draw_circle(c, 10.0, Color("#C98A3A"))
	draw_circle(c, 7.0, Color("#E0A458"))
	draw_arc(c, 10.0, 0, TAU, 28, INK, 1.4, true)
	draw_rect(Rect2(c + Vector2(-1.2, -4), Vector2(2.4, 8)), Color("#8A5A22"))


func _scroll(c: Vector2) -> void:
	draw_rect(Rect2(c + Vector2(-8, -8), Vector2(16, 16)), Color("#F4E7C9"))
	draw_rect(Rect2(c + Vector2(-8, -8), Vector2(16, 16)), INK, false, 1.4)
	draw_rect(Rect2(c + Vector2(-10, -11), Vector2(20, 4)), Color("#C9A86E"))
	draw_rect(Rect2(c + Vector2(-10, 7), Vector2(20, 4)), Color("#C9A86E"))
	for y: float in [-3.5, 0.0, 3.5]:
		draw_line(c + Vector2(-5, y), c + Vector2(5, y), Color("#6E5846"), 1.2)


func _flame(c: Vector2) -> void:
	var outer: PackedVector2Array = [c + Vector2(0, -12), c + Vector2(6, -3), c + Vector2(8, 4), c + Vector2(4, 10),
		c + Vector2(-4, 10), c + Vector2(-8, 4), c + Vector2(-5, -2), c + Vector2(-2, 1)]
	draw_colored_polygon(outer, Color("#E2702E"))
	var inner: PackedVector2Array = [c + Vector2(0, -3), c + Vector2(4, 4), c + Vector2(2, 9), c + Vector2(-2, 9), c + Vector2(-4, 4)]
	draw_colored_polygon(inner, Color("#F6D04D"))


func _witness(c: Vector2) -> void:
	draw_circle(c + Vector2(0, -5), 4.5, INK)
	draw_colored_polygon([c + Vector2(-8, 11), c + Vector2(8, 11), c + Vector2(5, 1), c + Vector2(-5, 1)], INK)
	draw_circle(c + Vector2(6, -8), 4.0, Color("#FBF4E2"))
	draw_arc(c + Vector2(6, -8), 4.0, 0, TAU, 16, DOWN, 1.4, true)
	draw_circle(c + Vector2(6, -8), 1.6, DOWN)


func _book(c: Vector2) -> void:
	draw_colored_polygon([c + Vector2(0, -6), c + Vector2(-11, -9), c + Vector2(-11, 8), c + Vector2(0, 10)], Color("#F4E7C9"))
	draw_colored_polygon([c + Vector2(0, -6), c + Vector2(11, -9), c + Vector2(11, 8), c + Vector2(0, 10)], Color("#EADBB8"))
	draw_polyline([c + Vector2(0, 10), c + Vector2(-11, 8), c + Vector2(-11, -9), c + Vector2(0, -6),
		c + Vector2(11, -9), c + Vector2(11, 8), c + Vector2(0, 10), c + Vector2(0, -6)], INK, 1.4, true)


func _hourglass(c: Vector2) -> void:
	draw_rect(Rect2(c + Vector2(-8, -11), Vector2(16, 2.5)), Color("#8B5A33"))
	draw_rect(Rect2(c + Vector2(-8, 8.5), Vector2(16, 2.5)), Color("#8B5A33"))
	var glass: PackedVector2Array = [c + Vector2(-6, -8.5), c + Vector2(6, -8.5), c + Vector2(1, 0),
		c + Vector2(6, 8.5), c + Vector2(-6, 8.5), c + Vector2(-1, 0)]
	draw_colored_polygon(glass, Color("#DDEBF2"))
	draw_colored_polygon([c + Vector2(-4, 8.5), c + Vector2(4, 8.5), c + Vector2(0, 3)], Color("#D9A13B"))
	glass.append(glass[0])
	draw_polyline(glass, INK, 1.3, true)


func _crown(c: Vector2) -> void:
	var left: PackedVector2Array = [c + Vector2(-10, 7), c + Vector2(-10, -5), c + Vector2(-6, 0), c + Vector2(-3, -8),
		c + Vector2(-1, -2), c + Vector2(-2, 7)]
	var right: PackedVector2Array = [c + Vector2(1, 8), c + Vector2(2, 0), c + Vector2(4, -6), c + Vector2(6, 1),
		c + Vector2(10, -4), c + Vector2(10, 8)]
	draw_colored_polygon(left, GOLD)
	draw_colored_polygon(right, GOLD.darkened(0.1))
	left.append(left[0])
	right.append(right[0])
	draw_polyline(left, INK, 1.3, true)
	draw_polyline(right, INK, 1.3, true)
	draw_line(c + Vector2(-1, -9), c + Vector2(1, 10), DOWN, 1.6, true)


func _chevron(c: Vector2) -> void:
	var col: Color = Color("#2F5A9E")
	for k: int in 2:
		var y: float = -4.0 + k * 7.0
		var pts: PackedVector2Array = [c + Vector2(-10, y + 4), c + Vector2(0, y - 4), c + Vector2(10, y + 4),
			c + Vector2(10, y + 8), c + Vector2(0, y), c + Vector2(-10, y + 8)]
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, INK, 1.1, true)


func _lock(c: Vector2) -> void:
	draw_arc(c + Vector2(0, -3), 5.5, PI, TAU, 14, INK, 2.4, true)
	draw_line(c + Vector2(-5.5, -3), c + Vector2(-5.5, 1), INK, 2.4)
	draw_line(c + Vector2(5.5, -3), c + Vector2(5.5, 1), INK, 2.4)
	draw_rect(Rect2(c + Vector2(-8, 0), Vector2(16, 11)), Color("#8B6A3A"))
	draw_rect(Rect2(c + Vector2(-8, 0), Vector2(16, 11)), INK, false, 1.3)
	draw_circle(c + Vector2(0, 4.5), 1.8, INK)
