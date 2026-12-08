class_name CharacterCreation
extends Node3D
## Tela de criação de personagem (M2): 11 etapas, prévia 3D girando no meio
## da vila, botão "Aleatório" em cada etapa e a ficha em pergaminho no fim.
## Tudo da tela é montado por código; as regras ficam em CharacterOptions.

signal finished(slot: String)

const STAGE: PackedScene = preload("res://scenes/world/village_stage.tscn")
const GAME_SCENE: String = "res://scenes/main.tscn"
const TITLE_SCENE: String = "res://scenes/menu/title_screen.tscn"
## Onde o personagem fica na vila (estrada, com o castelo atrás).
const PREVIEW_POS: Vector3 = Vector3(3.5, 0.1, 15.0)
## Campos que mudam o corpo na prévia (os outros só mudam a ficha).
const APPEARANCE_FIELDS: Array[StringName] = [&"sex", &"height", &"build", &"age", &"face_shape",
		&"nose_width", &"nose_length", &"mouth_width", &"brows", &"eye_shape", &"eye_color", &"ear_size",
		&"skin", &"marks", &"hair_style", &"hair_color", &"beard", &"social_class"]
## Etapas em que a câmera chega perto do rosto (Rosto, Cabelo e barba).
const FACE_STEPS: Array[int] = [1, 2]
const LAST_STEP: int = 10

## A ficha sendo montada. Começa como o Murilo (exemplo pronto).
var sheet: CharacterSheet
var step: int = 0
## false nos testes: terminar não troca de cena.
var auto_start: bool = true
var chosen_slot: String = ""
## Espaço que já avisou ter save de versão mais nova (o próximo clique substitui).
var _confirm_slot: String = ""

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _model: PlayerModel
var _cam: Camera3D
var _yaw: float = 0.0
var _face_zoom: float = 0.0
var _face_target: float = 0.0
var _dragging: bool = false
var _rebuild_timer: Timer

var _step_buttons: Array[Button] = []
var _step_label: Label
var _title: Label
var _subtitle: Label
var _fields: VBoxContainer
var _scroll: ScrollContainer
var _info: RichTextLabel
var _info_box: PanelContainer
var _errors: Label
var _back: Button
var _next: Button
var _random: Button


func _ready() -> void:
	if sheet == null:
		sheet = CharacterOptions.murilo()
	_rng.randomize()
	add_child(STAGE.instantiate())
	_model = PlayerModel.new()
	_model.name = "Preview"
	_model.sheet = sheet.copy()
	_model.position = PREVIEW_POS
	add_child(_model)
	_cam = Camera3D.new()
	_cam.name = "Camera"
	_cam.fov = 30.0
	add_child(_cam)
	_cam.add_child(ScreenOutline.new())
	_cam.make_current()
	_rebuild_timer = Timer.new()
	_rebuild_timer.one_shot = true
	_rebuild_timer.wait_time = 0.15
	_rebuild_timer.timeout.connect(_rebuild_preview)
	add_child(_rebuild_timer)
	_build_ui()
	if chosen_slot.is_empty():
		chosen_slot = _first_free_slot()
	go_to_step(0)
	_update_camera(1.0)
	# Foco inicial para jogar com controle (o botão do título sumiu com a cena).
	_focus_field(0)


func _process(delta: float) -> void:
	_model.animate(delta, 0.0, true)
	_update_camera(delta)


# ---------------------------------------------------------------- câmera e prévia

func _update_camera(delta: float) -> void:
	_face_zoom = move_toward(_face_zoom, _face_target, delta * 2.5)
	var t: float = smoothstep(0.0, 1.0, _face_zoom)
	_model.rotation.y = _yaw
	var height: float = CharacterOptions.height_m(sheet)
	var target: Vector3 = PREVIEW_POS + Vector3(0, lerpf(0.95, height - 0.2, t), 0)
	var dist: float = lerpf(4.6, 1.7, t)
	_cam.look_at_from_position(target + Vector3(0, lerpf(0.25, 0.03, t), dist), target)
	# Desloca a câmera para o personagem ficar no espaço livre entre os painéis.
	_cam.h_offset = dist * 0.085


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_face_target = 1.0
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_face_target = 0.0
	elif event is InputEventMouseMotion and _dragging:
		_yaw += (event as InputEventMouseMotion).relative.x * 0.01
	elif event.is_action_pressed(&"look_left"):
		_yaw -= 0.3
	elif event.is_action_pressed(&"look_right"):
		_yaw += 0.3


func _rebuild_preview() -> void:
	_model.apply_sheet(sheet)


# ---------------------------------------------------------------- navegação

func go_to_step(index: int) -> void:
	step = clampi(index, 0, LAST_STEP)
	_face_target = 1.0 if step in FACE_STEPS else 0.0
	for i: int in _step_buttons.size():
		_step_buttons[i].set_pressed_no_signal(i == step)
	_refresh_step()


func next_step() -> void:
	if step < LAST_STEP:
		go_to_step(step + 1)
	else:
		finish(chosen_slot)


func previous_step() -> void:
	go_to_step(step - 1)


## Sorteia só a etapa atual (na última, sorteia tudo).
func randomize_current() -> void:
	if step == LAST_STEP:
		CharacterOptions.randomize_all(sheet, _rng)
	else:
		CharacterOptions.randomize_step(sheet, step, _rng)
	_rebuild_timer.start()
	_refresh_step()


func randomize_everything() -> void:
	CharacterOptions.randomize_all(sheet, _rng)
	_rebuild_timer.start()
	_refresh_step()


## Salva a ficha no slot e começa o jogo. Retorna o erro (OK = deu certo).
func finish(slot: String) -> Error:
	var problems: PackedStringArray = CharacterOptions.validate(sheet)
	if not problems.is_empty():
		go_to_step(LAST_STEP)
		_errors.text = "\n".join(problems)
		return ERR_INVALID_DATA
	GameState.start_new_game(sheet.copy())
	var err: Error = SaveSystem.save_slot(slot, _confirm_slot == slot)
	_confirm_slot = ""
	if err == ERR_ALREADY_EXISTS:
		_confirm_slot = slot
		_errors.text = "O espaço %s tem um save de uma versão mais nova do jogo. Clique de novo para substituir." % slot
		return err
	if err != OK:
		_errors.text = "Não deu para salvar (erro %d)." % err
		return err
	finished.emit(slot)
	if auto_start:
		get_tree().change_scene_to_file(GAME_SCENE)
	return OK


func set_field(field: StringName, value: Variant, refresh: bool = true) -> void:
	sheet.set(field, value)
	var fixed: Array[StringName] = CharacterOptions.fix(sheet)
	if field in APPEARANCE_FIELDS or fixed.has(&"beard"):
		_rebuild_timer.start()
	if refresh:
		_refresh_step()
	else:
		_refresh_info()


func _first_free_slot() -> String:
	for slot: String in SaveSystem.SLOTS:
		if not SaveSystem.has_save(slot):
			return slot
	return SaveSystem.SLOTS[0]


# ---------------------------------------------------------------- interface

func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	var root: Control = Control.new()
	root.name = "Root"
	root.theme = UiTheme.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Coluna das etapas (esquerda).
	var left: PanelContainer = PanelContainer.new()
	left.name = "Steps"
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 24
	left.offset_top = 24
	left.offset_bottom = -24
	left.offset_right = 24 + 290
	root.add_child(left)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override(&"separation", 8)
	left.add_child(lv)
	lv.add_child(UiTheme.title_label("Novo personagem", 26))
	lv.add_child(UiTheme.small_label("Ano 1187 da Chama. A fila do Pátio das Levas não espera.", 15))
	var group: ButtonGroup = ButtonGroup.new()
	group.allow_unpress = false
	for i: int in CharacterOptions.STEPS.size():
		var b: Button = Button.new()
		b.text = "%d. %s" % [i + 1, CharacterOptions.STEPS[i]["title"]]
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(go_to_step.bind(i))
		lv.add_child(b)
		_step_buttons.append(b)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(spacer)
	var all_random: Button = Button.new()
	all_random.text = "Tudo aleatório"
	all_random.pressed.connect(randomize_everything)
	lv.add_child(all_random)
	var quit: Button = Button.new()
	quit.text = "Voltar ao título"
	quit.pressed.connect(_back_to_title)
	lv.add_child(quit)

	# Painel da etapa (direita).
	var right: PanelContainer = PanelContainer.new()
	right.name = "StepPanel"
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_right = -24
	right.offset_left = -24 - 620
	right.offset_top = 24
	right.offset_bottom = -24
	root.add_child(right)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override(&"separation", 10)
	right.add_child(rv)
	_step_label = UiTheme.small_label("", 16)
	rv.add_child(_step_label)
	_title = UiTheme.title_label("", 34)
	rv.add_child(_title)
	_subtitle = UiTheme.small_label("", 18)
	rv.add_child(_subtitle)
	rv.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(_scroll)
	_fields = VBoxContainer.new()
	_fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields.add_theme_constant_override(&"separation", 14)
	_scroll.add_child(_fields)
	_info_box = PanelContainer.new()
	_info_box.add_theme_stylebox_override(&"panel", UiTheme.box(UiTheme.PARCHMENT_DARK, UiTheme.LEATHER, 1, 10, 12))
	rv.add_child(_info_box)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.add_theme_font_size_override(&"normal_font_size", 16)
	_info.add_theme_font_size_override(&"bold_font_size", 16)
	_info_box.add_child(_info)
	_errors = UiTheme.small_label("", 16, UiTheme.DANGER)
	rv.add_child(_errors)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	rv.add_child(buttons)
	_random = Button.new()
	_random.text = "Aleatório"
	_random.tooltip_text = "Sorteia as escolhas desta etapa"
	_random.pressed.connect(randomize_current)
	buttons.add_child(_random)
	var gap: Control = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	_back = Button.new()
	_back.text = "Voltar"
	_back.pressed.connect(previous_step)
	buttons.add_child(_back)
	_next = Button.new()
	_next.text = "Próximo"
	_next.custom_minimum_size = Vector2(150, 0)
	_next.pressed.connect(next_step)
	buttons.add_child(_next)

	var hint: Label = UiTheme.small_label("Arraste para girar · Roda do mouse: rosto ou corpo", 16, Color("#FFF8E8"))
	hint.add_theme_color_override(&"font_outline_color", Color("#2A1C17"))
	hint.add_theme_constant_override(&"outline_size", 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -48
	hint.offset_bottom = -20
	hint.offset_left = -500
	hint.offset_right = 140
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)


func _back_to_title() -> void:
	if auto_start:
		get_tree().change_scene_to_file(TITLE_SCENE)


func _refresh_step() -> void:
	var info: Dictionary = CharacterOptions.STEPS[step]
	_step_label.text = "Etapa %d de %d" % [step + 1, CharacterOptions.STEPS.size()]
	_title.text = info["title"]
	_subtitle.text = info["subtitle"]
	_errors.text = ""
	_confirm_slot = ""
	_back.disabled = step == 0
	_next.text = "Começar a jornada" if step == LAST_STEP else "Próximo"
	_random.text = "Tudo aleatório" if step == LAST_STEP else "Aleatório"
	# Se o foco estava num campo, volta para o mesmo lugar depois de remontar.
	var focus_index: int = _focusables().find(get_viewport().gui_get_focus_owner())
	for child: Node in _fields.get_children():
		_fields.remove_child(child)
		child.queue_free()
	if step == LAST_STEP:
		_build_summary()
	else:
		for field: StringName in info["fields"]:
			_fields.add_child(_field_row(field))
	_refresh_info()
	if focus_index >= 0:
		_focus_field(focus_index)


## Controles dos campos da etapa que podem receber foco, na ordem da tela.
func _focusables() -> Array[Control]:
	var out: Array[Control] = []
	for node: Node in _fields.find_children("*", "Control", true, false):
		var c: Control = node as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			if c is BaseButton and (c as BaseButton).disabled:
				continue
			out.append(c)
	return out


func _focus_field(index: int) -> void:
	var list: Array[Control] = _focusables()
	var target: Control = _next if list.is_empty() else list[clampi(index, 0, list.size() - 1)]
	UiTheme.focus_later(target)


func _refresh_info() -> void:
	# Etapas de corpo/rosto/cabelo/nome não mostram o resumo da origem.
	_info_box.visible = step >= 3 and step <= 8
	if not _info_box.visible:
		return
	var d: Dictionary = CharacterOptions.derive(sheet)
	var lines: PackedStringArray = []
	lines.append("[b]Começa com:[/b] %s" % CharacterOptions.money_text(d["coins"]))
	var skills: PackedStringArray = []
	for s: StringName in CharacterOptions.SKILLS:
		if d["skills"][s] > 0:
			skills.append("%s %d" % [CharacterOptions.SKILL_LABELS[s], d["skills"][s]])
	lines.append("[b]Habilidades:[/b] %s" % (", ".join(skills) if not skills.is_empty() else "nenhuma ainda"))
	var attrs: PackedStringArray = []
	for a: StringName in CharacterOptions.ATTRIBUTES:
		attrs.append("%s %d" % [CharacterOptions.ATTRIBUTE_LABELS[a], d["attributes"][a]])
	lines.append("[b]Atributos:[/b] %s" % ", ".join(attrs))
	var rep: int = d["reputation"][&"valdoria"]
	var mood: String = "neutros" if rep >= 0 else ("desconfiados" if rep > -20 else "hostis")
	lines.append("[b]Em Valdória:[/b] %s (%+d)" % [mood, rep])
	if step == 7:
		lines.append("[b]Missão pessoal:[/b] %s" % d["quest"]["title"])
	if step == 8:
		lines.append("[b]Pertences:[/b] %s" % ", ".join(d["items"]))
	_info.text = "\n".join(lines)


# ---------------------------------------------------------------- campos

func _field_row(field: StringName) -> Control:
	var ui: Dictionary = CharacterOptions.FIELDS_UI[field]
	var box: VBoxContainer = VBoxContainer.new()
	box.name = String(field)
	box.add_theme_constant_override(&"separation", 6)
	var head: Label = UiTheme.title_label(ui["label"], 20)
	box.add_child(head)
	match String(ui["kind"]):
		"choice":
			_choice_row(box, field)
		"color":
			_color_row(box, field)
		"multi":
			_multi_row(box, field)
		"slider":
			_slider_row(box, field, ui)
		"int":
			_int_row(box, field, ui, head)
		"text":
			_text_row(box, field, ui)
	return box


func _choice_row(box: VBoxContainer, field: StringName) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	flow.add_theme_constant_override(&"v_separation", 8)
	box.add_child(flow)
	var current: StringName = sheet.get(field)
	for opt: Dictionary in CharacterOptions.options(field):
		var b: Button = Button.new()
		b.text = CharacterOptions.label(opt, sheet)
		b.toggle_mode = true
		b.button_pressed = opt["id"] == current
		var lock: String = CharacterOptions.lock_reason(sheet, field, opt["id"])
		b.disabled = not lock.is_empty()
		b.tooltip_text = ("Bloqueado: %s" % lock) if not lock.is_empty() else String(opt.get("desc", ""))
		b.pressed.connect(set_field.bind(field, opt["id"]))
		flow.add_child(b)
	var desc: String = String(CharacterOptions.find(field, current).get("desc", ""))
	if not desc.is_empty():
		box.add_child(UiTheme.small_label(desc, 16))


func _color_row(box: VBoxContainer, field: StringName) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	flow.add_theme_constant_override(&"v_separation", 8)
	box.add_child(flow)
	var current: StringName = sheet.get(field)
	for opt: Dictionary in CharacterOptions.options(field):
		var b: Button = Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = opt["label"]
		b.button_pressed = opt["id"] == current
		var color: Color = opt["color"]
		b.add_theme_stylebox_override(&"normal", UiTheme.box(color, UiTheme.LEATHER, 2, 23, 0))
		b.add_theme_stylebox_override(&"hover", UiTheme.box(color.lightened(0.08), UiTheme.LEATHER, 3, 23, 0))
		b.add_theme_stylebox_override(&"pressed", UiTheme.box(color, Color("#C9A24A"), 5, 23, 0))
		b.add_theme_stylebox_override(&"hover_pressed", UiTheme.box(color, Color("#C9A24A"), 5, 23, 0))
		b.pressed.connect(set_field.bind(field, opt["id"]))
		flow.add_child(b)
	box.add_child(UiTheme.small_label(String(CharacterOptions.find(field, current).get("label", "")), 16))


func _multi_row(box: VBoxContainer, field: StringName) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	box.add_child(flow)
	var current: Array[StringName] = sheet.get(field)
	for opt: Dictionary in CharacterOptions.options(field):
		var c: CheckBox = CheckBox.new()
		c.text = opt["label"]
		c.button_pressed = current.has(opt["id"])
		c.tooltip_text = opt.get("desc", "")
		c.toggled.connect(_toggle_mark.bind(field, opt["id"]))
		flow.add_child(c)


func _toggle_mark(on: bool, field: StringName, id: StringName) -> void:
	var list: Array[StringName] = []
	list.assign(sheet.get(field))
	if on and not list.has(id):
		list.append(id)
	elif not on:
		list.erase(id)
	set_field(field, list, false)


func _slider_row(box: VBoxContainer, field: StringName, ui: Dictionary) -> void:
	var s: HSlider = HSlider.new()
	s.min_value = ui["min"]
	s.max_value = ui["max"]
	s.step = 0.05
	s.value = sheet.get(field)
	s.custom_minimum_size = Vector2(0, 28)
	s.value_changed.connect(func(v: float) -> void: set_field(field, v, false))
	box.add_child(s)
	if field == &"height":
		var meters: Label = UiTheme.small_label("", 16)
		box.add_child(meters)
		var show: Callable = func(_v: float) -> void:
			meters.text = "%.2f m" % CharacterOptions.height_m(sheet)
		s.value_changed.connect(show)
		show.call(0.0)


func _int_row(box: VBoxContainer, field: StringName, ui: Dictionary, head: Label) -> void:
	var s: HSlider = HSlider.new()
	s.min_value = ui["min"]
	s.max_value = ui["max"]
	s.step = 1
	s.value = sheet.get(field)
	s.custom_minimum_size = Vector2(0, 28)
	var base: String = ui["label"]
	head.text = "%s: %d" % [base, int(s.value)]
	s.value_changed.connect(func(v: float) -> void:
		head.text = "%s: %d" % [base, int(v)]
		set_field(field, int(v), false))
	# Ao soltar a barra, atualiza as opções que dependem do número (idade, irmãos).
	s.drag_ended.connect(func(_changed: bool) -> void: _refresh_step())
	box.add_child(s)


func _text_row(box: VBoxContainer, field: StringName, ui: Dictionary) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var e: LineEdit = LineEdit.new()
	e.text = sheet.get(field)
	e.max_length = ui["max"]
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.placeholder_text = "Escreva aqui"
	e.text_changed.connect(func(t: String) -> void: set_field(field, t, false))
	row.add_child(e)
	if field != &"family_origin":
		var dice: Button = Button.new()
		dice.text = "Sortear"
		dice.pressed.connect(func() -> void:
			CharacterOptions.randomize_field(sheet, field, _rng)
			e.text = sheet.get(field))
		row.add_child(dice)


# ---------------------------------------------------------------- ficha final

func _build_summary() -> void:
	var paper: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = UiTheme.box(Color("#FBF3DD"), Color("#B89A72"), 2, 6, 18)
	sb.shadow_color = Color(0.2, 0.12, 0.05, 0.25)
	sb.shadow_size = 6
	paper.add_theme_stylebox_override(&"panel", sb)
	_fields.add_child(paper)
	var text: RichTextLabel = RichTextLabel.new()
	text.name = "Sheet"
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.add_theme_font_size_override(&"normal_font_size", 17)
	text.add_theme_font_size_override(&"bold_font_size", 18)
	text.add_theme_font_size_override(&"italics_font_size", 18)
	text.text = sheet_bbcode(sheet)
	paper.add_child(text)

	_fields.add_child(UiTheme.title_label("Salvar em", 20))
	var slots: HBoxContainer = HBoxContainer.new()
	slots.add_theme_constant_override(&"separation", 8)
	_fields.add_child(slots)
	var group: ButtonGroup = ButtonGroup.new()
	for slot: String in SaveSystem.SLOTS:
		var b: Button = Button.new()
		b.toggle_mode = true
		b.button_group = group
		var slot_info: Dictionary = SaveSystem.slot_info(slot)
		b.text = "Espaço %s\n%s" % [slot, SaveSystem.slot_label(slot_info)]
		b.tooltip_text = "Vai substituir o save deste espaço" if slot_info["exists"] else ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = slot == chosen_slot
		b.pressed.connect(func() -> void:
			chosen_slot = slot
			_confirm_slot = ""
			_errors.text = "")
		slots.add_child(b)


## Ficha em texto (BBCode) no estilo da ficha do Murilo.
static func sheet_bbcode(s: CharacterSheet) -> String:
	var d: Dictionary = CharacterOptions.derive(s)
	var o: Callable = func(field: StringName) -> String:
		return CharacterOptions.label(CharacterOptions.find(field, s.get(field)), s)
	var lines: PackedStringArray = []
	var who: String = s.full_name() if not s.full_name().is_empty() else "(sem nome)"
	lines.append("[font_size=28][b]%s[/b][/font_size]" % who)
	lines.append("[i]%s[/i]" % CharacterOptions.story(s))
	if not s.family_origin.strip_edges().is_empty():
		lines.append("[b]Apelido:[/b] %s" % s.family_origin.strip_edges())
	lines.append("")
	var marks: PackedStringArray = []
	for m: StringName in s.marks:
		marks.append(String(CharacterOptions.find(&"marks", m).get("label", "")).to_lower())
	lines.append("[b]Aparência:[/b] %s, %d anos, %.2f m, porte %s. Pele %s, olhos %s %s, cabelo %s %s%s%s." % [
		o.call(&"sex"), s.age, CharacterOptions.height_m(s), o.call(&"build").to_lower(), o.call(&"skin").to_lower(),
		o.call(&"eye_shape").to_lower(), o.call(&"eye_color").to_lower(), o.call(&"hair_style").to_lower(),
		o.call(&"hair_color").to_lower(),
		"" if s.beard == &"nenhuma" else ", barba %s" % o.call(&"beard").to_lower(),
		"" if marks.is_empty() else ". Marcas: %s" % ", ".join(marks)])
	lines.append("[b]Origem:[/b] %s, %s. Pais: %s. Irmãos: %d. Partiu por: %s." % [
		o.call(&"kingdom"), o.call(&"social_class").to_lower(), o.call(&"parents").to_lower(), s.siblings,
		o.call(&"reason").to_lower()])
	lines.append("[b]Sabe fazer:[/b] %s. Luta: %s. Cavalos: %s." % [o.call(&"craft"), o.call(&"fight_exp").to_lower(),
		o.call(&"horse_exp").to_lower()])
	lines.append("[b]Fé:[/b] %s. [b]Jeito:[/b] %s." % [o.call(&"faith"), o.call(&"temperament")])
	lines.append("[b]Segredo:[/b] %s" % CharacterOptions.find(&"secret", s.secret).get("desc", ""))
	lines.append("[b]Missão pessoal:[/b] %s" % d["quest"]["title"])
	lines.append("[b]Pertences:[/b] %s; %s." % [", ".join(d["items"]), CharacterOptions.money_text(d["coins"])])
	var skills: PackedStringArray = []
	for sk: StringName in CharacterOptions.SKILLS:
		skills.append("%s %d" % [CharacterOptions.SKILL_LABELS[sk], d["skills"][sk]])
	lines.append("[b]Habilidades:[/b] %s" % ", ".join(skills))
	var attrs: PackedStringArray = []
	for a: StringName in CharacterOptions.ATTRIBUTES:
		attrs.append("%s %d" % [CharacterOptions.ATTRIBUTE_LABELS[a], d["attributes"][a]])
	lines.append("[b]Atributos:[/b] %s" % ", ".join(attrs))
	return "\n".join(lines)
