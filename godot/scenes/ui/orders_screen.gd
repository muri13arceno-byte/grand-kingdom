class_name OrdersScreen
extends PanelContainer
## Quadro de ordens da Companhia (M8), no Pátio, ao lado do Sargento Gamell:
## as três ordens do momento (mudam a cada dois dias) e as que você aceitou,
## com prazo. A caça cumprida se relata aqui. Abre com o jogo pausado.

signal close_requested

var _offers: VBoxContainer
var _mine: VBoxContainer
var _status: Label
var _coins: Label


func _ready() -> void:
	name = "OrdersScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -560
	offset_right = 560
	offset_top = -360
	offset_bottom = 360
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	add_child(v)
	v.add_child(UiTheme.title_label("Quadro de ordens da Companhia", 30))
	var note: Label = UiTheme.small_label("Ordem cumprida no prazo paga em cobre e o sargento anota o seu nome. Perder o prazo também fica anotado. No máximo %d ordens por vez; o quadro muda a cada %d dias." % [Orders.MAX_ACTIVE, Orders.PERIOD_DAYS], 16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(1080, 0)
	v.add_child(note)
	v.add_child(UiTheme.title_label("Pregadas no quadro", 22))
	_offers = VBoxContainer.new()
	_offers.add_theme_constant_override(&"separation", 8)
	v.add_child(_offers)
	v.add_child(HSeparator.new())
	v.add_child(UiTheme.title_label("Suas ordens", 22))
	_mine = VBoxContainer.new()
	_mine.add_theme_constant_override(&"separation", 6)
	v.add_child(_mine)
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


func refresh() -> void:
	_clear(_offers)
	_clear(_mine)
	for offer: Dictionary in Orders.offers():
		# Aceita: mostra os termos guardados (o que vale é o que foi aceito).
		var o: Dictionary = offer if Orders.find(String(offer["id"])).is_empty() else Orders.find(String(offer["id"]))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		_offers.add_child(row)
		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UiTheme.small_label("%s · %s · prazo: dia %d" % [o["title"],
			CharacterOptions.money_text(int(o["reward"])), o["deadline"]], 19, UiTheme.INK))
		var d: Label = UiTheme.small_label(String(o["desc"]), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(880, 0)
		info.add_child(d)
		var b: Button = Button.new()
		var why: String = Orders.accept_block(o)
		b.text = "Aceitar" if why.is_empty() else ("Aceita" if why == "Já aceita." else "Aceitar")
		b.disabled = not why.is_empty()
		b.tooltip_text = why
		b.custom_minimum_size = Vector2(150, 0)
		b.pressed.connect(func() -> void:
			_status.text = Orders.accept(o)
			refresh())
		row.add_child(b)
	var mine: Array[Dictionary] = Orders.active()
	if mine.is_empty():
		_mine.add_child(UiTheme.small_label("Nenhuma. O sargento gosta de quem pega ordem.", 16))
	for o: Dictionary in mine:
		var row2: HBoxContainer = HBoxContainer.new()
		row2.add_theme_constant_override(&"separation", 10)
		_mine.add_child(row2)
		var state: String = "bandidos vencidos: relate" if o.get("stage") == "vencido" else "em andamento"
		var l: Label = UiTheme.small_label("%s · até o dia %d · %s" % [o["title"], o["deadline"], state], 17, UiTheme.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(l)
		if o["kind"] == "caca":
			var r: Button = Button.new()
			r.text = "Relatar ao sargento"
			r.disabled = o.get("stage") != "vencido"
			r.pressed.connect(func() -> void:
				var t: String = Orders.deliver(String(o["id"]))
				_status.text = t
				refresh())
			row2.add_child(r)
	_coins.text = "Bolsa: %s · dia %d" % [CharacterOptions.money_text(GameState.coins), GameState.day]
	if _offers.get_child_count() > 0:
		var first: Button = _first_button(_offers)
		if first != null:
			UiTheme.focus_later(first)


func _first_button(box: Node) -> Button:
	for c: Node in box.get_children():
		for b: Node in c.get_children():
			if b is Button and not (b as Button).disabled:
				return b
	return find_child("Close", true, false) as Button


func _clear(box: Control) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
