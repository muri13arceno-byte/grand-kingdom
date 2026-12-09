class_name InventoryScreen
extends PanelContainer
## Tela de inventário e do corpo (I ou Tab): equipamento, mochila com peso e
## desgaste, ferimentos, cicatrizes e moedas. Abre com o jogo pausado.
## Botões: equipar/tirar, usar atadura, largar objeto.

signal close_requested

var player: Player

var _equip_box: VBoxContainer
var _bag_box: VBoxContainer
var _body_box: VBoxContainer
var _weight: Label
var _coins: Label


func _ready() -> void:
	name = "InventoryScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -560
	offset_right = 560
	offset_top = -330
	offset_bottom = 330
	visible = false
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 24)
	add_child(cols)
	var left: VBoxContainer = _column(cols, 640)
	left.add_child(UiTheme.title_label("Equipamento", 26))
	_equip_box = VBoxContainer.new()
	left.add_child(_equip_box)
	left.add_child(UiTheme.title_label("Mochila", 26))
	_weight = UiTheme.small_label("", 16)
	left.add_child(_weight)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_bag_box = VBoxContainer.new()
	_bag_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_bag_box)
	var right: VBoxContainer = _column(cols, 400)
	right.add_child(UiTheme.title_label("Corpo", 26))
	_body_box = VBoxContainer.new()
	right.add_child(_body_box)
	_coins = UiTheme.small_label("", 18, UiTheme.INK)
	right.add_child(_coins)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Fechar (I)"
	close.pressed.connect(close_requested.emit)
	right.add_child(close)


func _column(parent: Control, width: float) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size = Vector2(width, 0)
	v.add_theme_constant_override(&"separation", 8)
	parent.add_child(v)
	return v


func setup(p: Player) -> void:
	player = p
	p.inventory.changed.connect(refresh)
	p.fighter.wounds.changed.connect(refresh)


func refresh() -> void:
	if player == null or not visible:
		return
	var inv: Inventory = player.inventory
	var focus: Array = _focus_spot()
	_clear(_equip_box)
	for s: StringName in Inventory.SLOTS:
		var e: Dictionary = inv.equipped_entry(s)
		var row: HBoxContainer = _row(_equip_box)
		var l: Label = UiTheme.small_label("%s:" % Inventory.SLOT_NAMES[s], 18, UiTheme.INK)
		l.custom_minimum_size = Vector2(90, 0)
		row.add_child(l)
		var text: String = "—" if e.is_empty() else "%s%s" % [Inventory.entry_name(e), _cond_text(e)]
		if s == &"arma" and e.is_empty():
			text = "Punhos"
		row.add_child(_grow(UiTheme.small_label(text, 18, UiTheme.INK)))
		if not e.is_empty():
			_button(row, "Tirar", inv.unequip.bind(s))
	_clear(_bag_box)
	for e: Dictionary in inv.entries:
		var item: ItemData = Inventory.item_of(e)
		var row: HBoxContainer = _row(_bag_box)
		var uid: int = int(e["uid"])
		var label: String = Inventory.entry_name(e)
		if int(e["n"]) > 1:
			label += " ×%d" % int(e["n"])
		label += _cond_text(e)
		if inv.is_equipped(uid):
			label += " (vestido)"
		var name_l: Label = _grow(UiTheme.small_label(label, 17, UiTheme.INK)) as Label
		name_l.custom_minimum_size = Vector2(260, 0)
		name_l.tooltip_text = item.description
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		var kg: Label = UiTheme.small_label(_kg(item.weight * int(e["n"])), 16)
		kg.autowrap_mode = TextServer.AUTOWRAP_OFF
		kg.custom_minimum_size = Vector2(64, 0)
		kg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(kg)
		if item.slot() != &"" and not inv.is_equipped(uid):
			_button(row, "Equipar", inv.equip.bind(uid))
		if item.kind == ItemData.Kind.BANDAGE:
			_button(row, "Usar", func() -> void: player.use_bandage())
		if item.kind == ItemData.Kind.FOOD:
			_button(row, "Comer" if item.price_category() != &"bebida" else "Beber", player.eat.bind(uid))
		if item.kind == ItemData.Kind.FOOD:
			_button(row, "Largar", inv.remove.bind(uid, int(e["n"])))
		if item.kind == ItemData.Kind.MISC or (item.slot() != &"" and not inv.is_equipped(uid)):
			_button(row, "Largar", inv.remove.bind(uid, int(e["n"])))
	var ratio: float = inv.load_ratio(player.fighter.forca)
	_weight.text = "Peso: %s de %s%s" % [_kg(inv.total_weight()).trim_suffix(" kg"), _kg(Inventory.capacity(player.fighter.forca)),
		"  — cheio: largue algo para pegar mais" if ratio >= 0.97 else ""]
	_weight.add_theme_color_override(&"font_color", UiTheme.DANGER if ratio >= 0.97 else UiTheme.INK_SOFT)
	_clear(_body_box)
	var f: Fighter = player.fighter
	_body_box.add_child(UiTheme.small_label("Vida %d de %d (volta até %d)" % [int(f.health), int(f.max_health),
		int(f.wounds.health_cap(f.max_health))], 17, UiTheme.INK))
	_body_box.add_child(UiTheme.small_label("Fôlego máximo %d" % int(f.max_stamina), 17, UiTheme.INK))
	_body_box.add_child(UiTheme.title_label("Ferimentos", 20))
	if f.wounds.list.is_empty():
		_body_box.add_child(UiTheme.small_label("Nenhum.", 16))
	for w: Dictionary in f.wounds.list:
		var l: Label = UiTheme.small_label("• " + Wounds.describe(w), 16,
				UiTheme.DANGER if w["grave"] or Wounds.is_bleeding(w) else UiTheme.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(390, 0)
		_body_box.add_child(l)
	_body_box.add_child(UiTheme.title_label("Cicatrizes", 20))
	var scars: Array = _scars()
	if scars.is_empty():
		_body_box.add_child(UiTheme.small_label("Nenhuma, ainda.", 16))
	for sc: Variant in scars:
		_body_box.add_child(UiTheme.small_label("• %s %s" % [Wounds.KIND_NAMES.get(StringName(sc["kind"]), "?"),
			Wounds.part_phrase(StringName(sc["part"]))], 16))
	var gs: Node = get_node_or_null(^"/root/GameState")
	_coins.text = "Bolsa: %s" % CharacterOptions.money_text(int(gs.get(&"coins")) if gs != null else 0)
	if not focus.is_empty():
		_restore_focus(focus)


## Onde estava o foco (lista, linha), se era um botão de uma das listas.
## Refazer as linhas apaga o botão focado; sem isto o controle fica sem foco.
func _focus_spot() -> Array:
	var owner_c: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if not owner_c is Button:
		return []
	for box: Control in [_equip_box, _bag_box]:
		var row: Node = owner_c.get_parent()
		if row != null and row.get_parent() == box:
			return [box, row.get_index()]
	return []


## Põe o foco no primeiro botão da mesma linha (ou da última que sobrou);
## se a lista ficou sem botões, no Fechar.
func _restore_focus(spot: Array) -> void:
	var box: Control = spot[0]
	var rows: Array[Node] = []
	for r: Node in box.get_children():
		if not r.is_queued_for_deletion():
			rows.append(r)
	var i: int = mini(int(spot[1]), rows.size() - 1)
	while i >= 0:
		for c: Node in rows[i].get_children():
			if c is Button:
				(c as Button).grab_focus()
				return
		i -= 1
	(find_child("Close", true, false) as Button).grab_focus()


func _scars() -> Array:
	var gs: Node = get_node_or_null(^"/root/GameState")
	return gs.get(&"scars") if gs != null else []


static func _kg(value: float) -> String:
	return ("%.1f kg" % value).replace(".", ",")


static func _cond_text(e: Dictionary) -> String:
	var item: ItemData = Inventory.item_of(e)
	if item == null or not item.has_durability():
		return ""
	var c: float = Inventory.entry_condition(e)
	return "  [quebrado]" if c <= 0.0 else "  [%d%%]" % int(round(c * 100.0))


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	parent.add_child(row)
	return row


func _grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _button(parent: Control, text: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		action.call()
		refresh())
	parent.add_child(b)


func _clear(box: Control) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
