class_name DestinyScreen
extends Control
## Tela do destino (M10): a história de quem jogou contada como uma página de
## crônica, com a gravura do fim (cena 3D desenhada pelo shader de gravura),
## o texto do destino e o "livro" com fama, honra, riqueza, patente e vida.
## Modos: "morte" (caiu na batalha), "fim_guerra" (Rocabrava retomada: dá para
## seguir jogando) e "aposentar" (pendurou a espada).

signal continue_requested
signal title_requested

const ENGRAVING: Shader = preload("res://shaders/engraving.gdshader")
const VIEW_SIZE: Vector2i = Vector2i(1200, 760)

var ending: StringName = &"veterano"
var mode: StringName = &"aposentar"
var diorama: DestinyDiorama
var viewport: SubViewport

var _picture: TextureRect
var _kicker: Label
var _title: Label
var _tag: Label
var _text: Label
var _ledger: GridContainer
var _continue: Button
var _to_title: Button


func _ready() -> void:
	name = "DestinyScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("#1A120D")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var page: PanelContainer = PanelContainer.new()
	page.name = "Page"
	page.add_theme_stylebox_override(&"panel", _page_style())
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.offset_left = -900
	page.offset_right = 900
	page.offset_top = -500
	page.offset_bottom = 500
	page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	page.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(page)
	# Com texto grande a página encolhe para os botões não saírem da tela.
	UiTheme.keep_in_view(page)
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 34)
	page.add_child(cols)
	# Esquerda: a gravura numa moldura de tinta.
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", UiTheme.box(Color("#2A1D15"), Color("#2A1D15"), 0, 4, 6))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cols.add_child(frame)
	_picture = TextureRect.new()
	_picture.name = "Engraving"
	_picture.custom_minimum_size = Vector2(1000, 633)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = ENGRAVING
	_picture.material = mat
	frame.add_child(_picture)
	viewport = SubViewport.new()
	viewport.name = "DestinyView"
	viewport.size = VIEW_SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	diorama = DestinyDiorama.new()
	diorama.name = "Diorama"
	viewport.add_child(diorama)
	_picture.texture = viewport.get_texture()
	# Direita: a crônica.
	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override(&"separation", 10)
	right.custom_minimum_size = Vector2(680, 0)
	cols.add_child(right)
	_kicker = UiTheme.small_label("", 17, UiTheme.INK_SOFT)
	right.add_child(_kicker)
	_title = UiTheme.title_label("", 44)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(680, 0)
	right.add_child(_title)
	_tag = UiTheme.small_label("", 21, UiTheme.ACCENT)
	right.add_child(_tag)
	right.add_child(HSeparator.new())
	_text = UiTheme.small_label("", 19, UiTheme.INK)
	_text.name = "Chronicle"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(680, 0)
	right.add_child(_text)
	right.add_child(HSeparator.new())
	_ledger = GridContainer.new()
	_ledger.name = "Ledger"
	_ledger.columns = 2
	_ledger.add_theme_constant_override(&"h_separation", 16)
	_ledger.add_theme_constant_override(&"v_separation", 6)
	right.add_child(_ledger)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 14)
	right.add_child(buttons)
	_continue = Button.new()
	_continue.name = "Continue"
	_continue.text = "Continuar jogando"
	_continue.pressed.connect(continue_requested.emit)
	buttons.add_child(_continue)
	_to_title = Button.new()
	_to_title.name = "ToTitle"
	_to_title.text = "Voltar ao título"
	_to_title.pressed.connect(title_requested.emit)
	buttons.add_child(_to_title)


static func _page_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = UiTheme.box(UiTheme.PARCHMENT, Color("#5A4030"), 6, 6, 34)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 24
	return sb


## Abre a página do destino `id` (vazio = o destino de agora).
func open(new_mode: StringName, id: StringName = &"") -> void:
	mode = new_mode
	ending = id if id != &"" else Destiny.current()
	var sheet: CharacterSheet = GameState.sheet if GameState.sheet != null else CharacterOptions.murilo()
	diorama.build(Destiny.scene_of(ending), sheet)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var why: String = {&"morte": "A última página", &"fim_guerra": "A guerra acabou",
		&"aposentar": "A espada pendurada"}.get(mode, "Se a história acabasse hoje")
	_kicker.text = "Crônicas de Aço · Ano %d da Chama · %s" % [GameState.year, why]
	_title.text = Destiny.title(ending)
	_tag.text = Destiny.tagline(ending)
	_text.text = Destiny.chronicle(ending)
	for c: Node in _ledger.get_children():
		_ledger.remove_child(c)
		c.queue_free()
	for row: Array in Destiny.ledger():
		_ledger.add_child(UiTheme.title_label(String(row[0]), 19))
		var l: Label = UiTheme.small_label(String(row[1]), 18, UiTheme.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		_ledger.add_child(l)
	# Só o fim da guerra deixa seguir jogando (a morte e a espada pendurada encerram).
	_continue.visible = mode == &"fim_guerra" or mode == &"previa"
	_continue.text = "Continuar jogando" if mode == &"fim_guerra" else "Voltar"
	visible = true
	# A página cobre a tela toda: o mundo atrás não precisa ser desenhado.
	get_viewport().disable_3d = true
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, ^"modulate:a", 1.0, 1.2)
	if mode == &"morte":
		Sfx.play("trompa", -6.0)
	else:
		Sfx.play("vitoria", -8.0)
	UiTheme.focus_later(_continue if _continue.visible else _to_title)


func close() -> void:
	visible = false
	get_viewport().disable_3d = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
