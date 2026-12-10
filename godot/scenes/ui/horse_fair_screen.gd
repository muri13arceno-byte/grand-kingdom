class_name HorseFairScreen
extends PanelContainer
## Curral do Mestre Yesun (M8): os quatro cavalos da semana, com raça, pelagem,
## velocidade e fôlego em palavras e o preço. Quem já tem cavalo dá o seu na
## troca (o valor aparece). Também dá para vender o seu sem levar outro.
## Abre com o jogo pausado, depois da conversa.

signal close_requested
signal bought

var _list: VBoxContainer
var _status: Label
var _coins: Label
var _mine: Label
var _sell: Button


func _ready() -> void:
	name = "HorseFairScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -560
	offset_right = 560
	offset_top = -330
	offset_bottom = 330
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	add_child(v)
	v.add_child(UiTheme.title_label("Curral do Mestre Yesun", 30))
	var note: Label = UiTheme.small_label("Cavalo próprio vai com você nas viagens: estrada mais curta, fuga mais fácil e luta montada. Cada semana o Yesun traz outros.", 16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(1080, 0)
	v.add_child(note)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 8)
	v.add_child(_list)
	v.add_child(HSeparator.new())
	var mine_row: HBoxContainer = HBoxContainer.new()
	v.add_child(mine_row)
	_mine = UiTheme.small_label("", 17, UiTheme.INK)
	_mine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mine_row.add_child(_mine)
	_sell = Button.new()
	_sell.text = "Vender o seu"
	_sell.pressed.connect(func() -> void:
		var v2: int = HorseMarket.sell()
		_status.text = "Vendido por %s." % CharacterOptions.money_text(v2)
		bought.emit()
		refresh())
	mine_row.add_child(_sell)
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
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var trade: int = HorseMarket.trade_in_value()
	for o: Dictionary in HorseMarket.offers():
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		_list.add_child(row)
		var swatch: ColorRect = ColorRect.new()
		swatch.custom_minimum_size = Vector2(36, 36)
		swatch.color = HorseMarket.coat_of(o)["coat"]
		row.add_child(swatch)
		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UiTheme.small_label("%s · %s, %s" % [HorseMarket.describe(o),
			HorseMarket.speed_word(float(o["speed"])), HorseMarket.stamina_word(float(o["stamina"]))], 19, UiTheme.INK))
		info.add_child(UiTheme.small_label(String(HorseMarket.BREEDS[StringName(String(o["breed"]))]["desc"]), 15))
		var price: int = HorseMarket.price(o)
		var p: Label = UiTheme.small_label(CharacterOptions.money_text(price), 18, UiTheme.ACCENT)
		p.custom_minimum_size = Vector2(230, 0)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(p)
		var b: Button = Button.new()
		var why: String = HorseMarket.buy_block(o)
		b.text = "Vendido" if HorseMarket.is_sold(o) else ("Trocar" if trade > 0 else "Comprar")
		b.disabled = not why.is_empty()
		b.tooltip_text = why
		b.custom_minimum_size = Vector2(130, 0)
		b.pressed.connect(func() -> void:
			var err: String = HorseMarket.buy(o)
			_status.text = err if not err.is_empty() else "%s é seu. Está amarrado na entrada do acampamento." % o["name"]
			if err.is_empty():
				bought.emit()
			refresh())
		row.add_child(b)
	if GameState.own_horse.is_empty():
		_mine.text = "Você não tem cavalo."
	else:
		_mine.text = "O seu: %s. Na troca ele vale %s." % [HorseMarket.describe(GameState.own_horse), CharacterOptions.money_text(trade)]
	_sell.disabled = GameState.own_horse.is_empty()
	_coins.text = "Bolsa: %s" % CharacterOptions.money_text(GameState.coins)
	UiTheme.focus_later(find_child("Close", true, false) as Control)
