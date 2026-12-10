class_name ShopScreen
extends PanelContainer
## Banca de um vendedor (M6): o que ele vende (preço e quanto tem) e o que você
## pode vender a ele (quanto ele paga). Preço muda com estoque, estação,
## reputação e Comércio (Market). Vendedor sem dinheiro não compra.
## Abre com o jogo pausado, depois da conversa.

signal close_requested

var merchant: StringName = &""
var player: Player

var _title: Label
var _note: Label
var _goods: VBoxContainer
var _bag: VBoxContainer
var _coins: Label
var _status: Label


func _ready() -> void:
	name = "ShopScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -600
	offset_right = 600
	offset_top = -340
	offset_bottom = 340
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	add_child(v)
	_title = UiTheme.title_label("", 30)
	v.add_child(_title)
	_note = UiTheme.small_label("", 16)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(1150, 0)
	v.add_child(_note)
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 24)
	v.add_child(cols)
	_goods = _column(cols, "Ela vende")
	_bag = _column(cols, "Você vende")
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 16)
	v.add_child(bottom)
	_coins = UiTheme.small_label("", 18, UiTheme.INK)
	_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_coins)
	_status = UiTheme.small_label("", 17, UiTheme.DANGER)
	bottom.add_child(_status)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_requested.emit)
	bottom.add_child(close)


func _column(parent: Control, caption: String) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(560, 0)
	parent.add_child(col)
	col.add_child(UiTheme.title_label(caption, 22))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 4)
	scroll.add_child(box)
	return box


func open(merchant_id: StringName, p: Player) -> void:
	merchant = merchant_id
	player = p
	_status.text = ""
	visible = true
	refresh()


func refresh() -> void:
	if not visible or merchant == &"":
		return
	var spec: Dictionary = Market.merchant(merchant)
	var who: String = String(spec.get("name", merchant))
	_title.text = "Banca da %s" % who
	_note.text = price_note(spec)
	var focus: Array = _focus_spot()
	_clear(_goods)
	var goods: Dictionary = spec.get("goods", {})
	for item_id: Variant in goods:
		var id: StringName = StringName(item_id)
		var item: ItemData = ItemCatalog.get_item(id)
		var n: int = Market.stock(merchant, id)
		var price: int = Market.buy_price(merchant, id)
		var row: HBoxContainer = _row(_goods)
		var l: Label = UiTheme.small_label("%s  (%s)" % [item.display_name, "acabou" if n <= 0 else "tem %d" % n], 17, UiTheme.INK)
		l.tooltip_text = item.description
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_price_label(price))
		var b: Button = _button(row, "Comprar", func() -> void: _done(Market.buy(merchant, id, player.inventory)))
		b.disabled = n <= 0 or GameState.coins < price
	_clear(_bag)
	var any: bool = false
	for e: Dictionary in player.inventory.entries:
		var uid: int = int(e["uid"])
		if player.inventory.is_equipped(uid):
			continue
		var price: int = Market.sell_price(merchant, e)
		if price <= 0:
			continue
		any = true
		var row: HBoxContainer = _row(_bag)
		var label: String = Inventory.entry_name(e)
		if int(e["n"]) > 1:
			label += " ×%d" % int(e["n"])
		label += InventoryScreen._cond_text(e)
		var l: Label = UiTheme.small_label(label, 17, UiTheme.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_price_label(price))
		var b: Button = _button(row, "Vender", func() -> void: _done(Market.sell(merchant, uid, player.inventory)))
		b.disabled = Market.cash(merchant) < price
	if not any:
		_bag.add_child(UiTheme.small_label("Nada que ela queira comprar (o que está vestido não entra).", 16))
	_coins.text = "Sua bolsa: %s   ·   Bolsa da %s: %s" % [CharacterOptions.money_text(GameState.coins), who,
		CharacterOptions.money_text(Market.cash(merchant))]
	if not focus.is_empty():
		_restore_focus(focus)


## Onde estava o foco (lista, linha), se era um botão de uma das listas.
func _focus_spot() -> Array:
	var owner_c: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if not owner_c is Button:
		return []
	var row: Node = owner_c.get_parent()
	for box: Control in [_goods, _bag]:
		if row != null and row.get_parent() == box:
			return [box, row.get_index()]
	return []


## Foco no botão ativo da mesma linha (ou de uma acima); sem nenhum, no Fechar.
func _restore_focus(spot: Array) -> void:
	var box: Control = spot[0]
	var rows: Array[Node] = box.get_children()
	var i: int = mini(int(spot[1]), rows.size() - 1)
	while i >= 0:
		for c: Node in rows[i].get_children():
			if c is Button and not (c as Button).disabled:
				(c as Button).grab_focus()
				return
		i -= 1
	var close: Button = find_child("Close", true, false) as Button
	if close != null:
		close.grab_focus()


## O que está mexendo nos preços hoje, em palavras.
static func price_note(spec: Dictionary) -> String:
	var parts: PackedStringArray = []
	match Calendar.season(GameState.day):
		&"inverno": parts.append("Inverno: comida cara.")
		&"primavera": parts.append("Primavera: o celeiro está no fim, comida mais cara.")
		&"outono": parts.append("Outono: colheita, comida barata.")
	var faction: StringName = spec.get("faction", &"povo")
	var t: int = Factions.tier(Factions.get_rep(faction))
	if t < 0:
		parts.append("%s %s: ela cobra mais de você." % [Factions.name_of(faction), Factions.opinion(faction)])
	elif t > 0:
		parts.append("%s %s: preço de amigo." % [Factions.name_of(faction), Factions.opinion(faction)])
	parts.append("Ferro custa mais por causa da guerra. O que está acabando encarece; o que sobra barateia.")
	return " ".join(parts)


func _done(err: String) -> void:
	_status.text = err
	refresh()


func _price_label(copper: int) -> Label:
	var l: Label = UiTheme.small_label(CharacterOptions.money_text(copper), 17, UiTheme.ACCENT)
	l.custom_minimum_size = Vector2(150, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _clear(box: Control) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
