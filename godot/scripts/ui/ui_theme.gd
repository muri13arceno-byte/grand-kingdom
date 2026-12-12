class_name UiTheme
extends RefCounted
## Tema da interface: pergaminho claro, bordas de couro e destaque azul de
## Valdória (cores em docs/ARTE.md). Feito por código para ficar igual em
## todas as telas (título, criação, pausa).

const PARCHMENT: Color = Color("#F4E7C9")
const PARCHMENT_DARK: Color = Color("#E6D2A8")
const PARCHMENT_HOVER: Color = Color("#F9EFD8")
const LEATHER: Color = Color("#6B4A33")
const INK: Color = Color("#3A2A20")
const INK_SOFT: Color = Color("#6E5846")
const ACCENT: Color = Color("#1F3A6B")  # Valdória azul-escuro
const ACCENT_HOVER: Color = Color("#2C4E8A")
const DISABLED: Color = Color("#D8CBB0")
const DANGER: Color = Color("#9E3A32")

static var _theme: Theme


static func box(bg: Color, border: Color, border_w: int = 2, radius: int = 10, pad: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


## Painel de pergaminho com sombra (para os blocos grandes).
static func parchment_panel() -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(PARCHMENT, LEATHER, 3, 16, 22)
	sb.shadow_color = Color(0.1, 0.06, 0.04, 0.35)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t: Theme = Theme.new()
	t.default_font_size = 20
	# Botões
	t.set_stylebox(&"normal", &"Button", box(PARCHMENT_DARK, LEATHER, 2, 10, 10))
	t.set_stylebox(&"hover", &"Button", box(PARCHMENT_HOVER, LEATHER, 2, 10, 10))
	t.set_stylebox(&"pressed", &"Button", box(ACCENT, ACCENT.darkened(0.3), 2, 10, 10))
	t.set_stylebox(&"hover_pressed", &"Button", box(ACCENT_HOVER, ACCENT.darkened(0.3), 2, 10, 10))
	t.set_stylebox(&"disabled", &"Button", box(DISABLED, Color("#B9A98C"), 2, 10, 10))
	var focus: StyleBoxFlat = box(Color(0, 0, 0, 0), Color("#C9A24A"), 3, 12, 10)
	focus.draw_center = false
	t.set_stylebox(&"focus", &"Button", focus)
	t.set_color(&"font_color", &"Button", INK)
	t.set_color(&"font_hover_color", &"Button", INK)
	t.set_color(&"font_pressed_color", &"Button", Color("#F4EEDD"))
	t.set_color(&"font_hover_pressed_color", &"Button", Color("#FFFFFF"))
	t.set_color(&"font_focus_color", &"Button", INK)
	t.set_color(&"font_disabled_color", &"Button", Color("#9C8E78"))
	# Textos
	t.set_color(&"font_color", &"Label", INK)
	t.set_color(&"default_color", &"RichTextLabel", INK)
	t.set_color(&"font_color", &"CheckBox", INK)
	t.set_color(&"font_hover_color", &"CheckBox", INK)
	t.set_color(&"font_pressed_color", &"CheckBox", INK)
	t.set_color(&"font_hover_pressed_color", &"CheckBox", INK)
	t.set_color(&"font_disabled_color", &"CheckBox", Color("#9C8E78"))
	var flat: StyleBoxFlat = box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 8, 6)
	flat.draw_center = false
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		t.set_stylebox(state, &"CheckBox", flat)
	# Campos de texto
	t.set_stylebox(&"normal", &"LineEdit", box(Color("#FBF4E2"), LEATHER, 2, 8, 10))
	t.set_stylebox(&"focus", &"LineEdit", box(Color("#FFFFFF"), ACCENT, 2, 8, 10))
	t.set_color(&"font_color", &"LineEdit", INK)
	t.set_color(&"font_placeholder_color", &"LineEdit", INK_SOFT)
	t.set_color(&"caret_color", &"LineEdit", INK)
	# Barras
	var track: StyleBoxFlat = box(Color("#D9C49A"), LEATHER, 1, 6, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	t.set_stylebox(&"slider", &"HSlider", track)
	var fill: StyleBoxFlat = box(ACCENT, ACCENT, 0, 6, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox(&"grabber_area", &"HSlider", fill)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	t.set_icon(&"grabber", &"HSlider", _dot(22, ACCENT, Color("#F4EEDD")))
	t.set_icon(&"grabber_highlight", &"HSlider", _dot(24, ACCENT_HOVER, Color("#FFFFFF")))
	# Painéis
	t.set_stylebox(&"panel", &"PanelContainer", parchment_panel())
	t.set_stylebox(&"panel", &"Panel", parchment_panel())
	t.set_stylebox(&"panel", &"TooltipPanel", box(Color("#2A1C17"), Color("#C9A24A"), 1, 6, 8))
	t.set_color(&"font_color", &"TooltipLabel", Color("#F4EEDD"))
	# Rolagem fina
	t.set_stylebox(&"scroll", &"VScrollBar", box(Color(0, 0, 0, 0.06), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox(&"grabber", &"VScrollBar", box(Color("#B89A72"), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox(&"grabber_highlight", &"VScrollBar", box(LEATHER, Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox(&"grabber_pressed", &"VScrollBar", box(LEATHER, Color(0, 0, 0, 0), 0, 4, 2))
	_theme = t
	return t


## Bolinha lisa (pegador da barra), com borda clara.
static func _dot(size: int, fill: Color, rim: Color) -> ImageTexture:
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var c: float = (size - 1) * 0.5
	for y: int in size:
		for x: int in size:
			var d: float = Vector2(x - c, y - c).length()
			var a: float = clampf(c + 0.5 - d, 0.0, 1.0)
			var col: Color = rim if d > c - 3.0 else fill
			col.a = a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func title_label(text: String, size: int = 34) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", INK)
	return l


static func small_label(text: String, size: int = 16, color: Color = INK_SOFT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


## Dá foco no próximo quadro (para jogar com controle), se o controle ainda
## estiver na tela até lá.
static func focus_later(target: Control) -> void:
	_grab.call_deferred(target)


static func _grab(target: Control) -> void:
	if is_instance_valid(target) and target.is_inside_tree() and target.is_visible_in_tree():
		target.grab_focus()


## M10: encolhe `c` (em volta do centro) se ele não couber na tela, por exemplo
## com o texto "Muito grande". Nunca aumenta. Botões continuam clicáveis.
static func fit_to_view(c: Control, margin: float = 20.0) -> void:
	if c == null or not c.is_inside_tree():
		return
	var avail: Vector2 = c.get_viewport_rect().size - Vector2(margin, margin) * 2.0
	var need: Vector2 = c.size.max(c.get_combined_minimum_size())
	if need.x <= 0.0 or need.y <= 0.0:
		return
	var k: float = clampf(minf(avail.x / need.x, avail.y / need.y), 0.3, 1.0)
	c.pivot_offset = need * 0.5
	c.scale = Vector2(k, k)


## Mantém `c` cabendo na tela: ao aparecer e quando a janela muda de tamanho.
static func keep_in_view(c: Control, margin: float = 20.0) -> void:
	var fit: Callable = func() -> void:
		if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
			fit_to_view(c, margin)
	var later: Callable = func() -> void: fit.call_deferred()
	c.visibility_changed.connect(later)
	c.resized.connect(later)
	var vp: Viewport = c.get_viewport()
	vp.size_changed.connect(later)
	c.tree_exiting.connect(func() -> void:
		if is_instance_valid(vp) and vp.size_changed.is_connected(later):
			vp.size_changed.disconnect(later), CONNECT_ONE_SHOT)
