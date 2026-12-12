class_name WarCouncilScreen
extends PanelContainer
## Mesa de guerra do Marechal Strand (M9), no Acampamento de Sorvale: escolher
## a batalha (campo ou cerco) e cuidar da sua lança (recrutar, dispensar, ver
## quem é veterano e quanto custa por dia). Abre com o jogo pausado.

signal close_requested
signal battle_chosen(id: String)
## M10: encerrar a história aqui (o destino sai do que você fez até agora).
signal retire_requested

var _battles: VBoxContainer
var _band: VBoxContainer
var _status: Label
var _coins: Label
var _ride: Button
var _retire: Button
var _retire_armed: bool = false


func _ready() -> void:
	name = "WarCouncilScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -580
	offset_right = 580
	offset_top = -380
	offset_bottom = 380
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	add_child(v)
	v.add_child(UiTheme.title_label("Mesa de guerra do Marechal Strand", 30))
	var note: Label = UiTheme.small_label("\"Quando Graumark vem, a gente vai. Não antes.\" Na batalha manda quem tem a patente mais alta e mais mérito: você comanda a sua lança e os esquadrões cujo oficial você supera; o resto segue o Marechal. F1 a F4 escolhem um, F5 todos os seus; 1 Carregar · 2 Segurar aqui · 3 Seguir você · 4 Recuar · 5 Avançar · 6 Formação · 7 Arqueiros atiram ou seguram.", 16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(1120, 0)
	v.add_child(note)
	v.add_child(UiTheme.title_label("Batalhas", 22))
	_battles = VBoxContainer.new()
	_battles.add_theme_constant_override(&"separation", 8)
	v.add_child(_battles)
	_ride = Button.new()
	_ride.name = "Cavalo"
	_ride.pressed.connect(func() -> void:
		Campaign.set_ride(not Campaign.rides())
		refresh())
	v.add_child(_ride)
	v.add_child(HSeparator.new())
	v.add_child(UiTheme.title_label("Sua lança", 22))
	# A lista da lança rola: com 16 recrutas os botões e o Fechar seguem na tela.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "BandScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_band = VBoxContainer.new()
	_band.add_theme_constant_override(&"separation", 4)
	_band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_band)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 16)
	v.add_child(bottom)
	_coins = UiTheme.small_label("", 18, UiTheme.INK)
	_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_coins)
	_status = UiTheme.small_label("", 17, UiTheme.DANGER)
	bottom.add_child(_status)
	_retire = Button.new()
	_retire.name = "Retire"
	_retire.tooltip_text = "Encerra a história e mostra o seu destino. O último save automático continua lá."
	_retire.pressed.connect(_on_retire)
	bottom.add_child(_retire)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_requested.emit)
	bottom.add_child(close)


## Pede confirmação: o primeiro clique só avisa.
func _on_retire() -> void:
	if not _retire_armed:
		_retire_armed = true
		_retire.text = "Tem certeza? Clique de novo"
		_status.text = "Pendurar a espada encerra a história."
		return
	_retire_armed = false
	retire_requested.emit()


func refresh() -> void:
	_retire_armed = false
	_retire.text = "Pendurar a espada"
	_clear(_battles)
	_clear(_band)
	for id: String in Battle.BATTLES:
		var info: Dictionary = Battle.BATTLES[id]
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		_battles.add_child(row)
		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var done: String = String(GameState.battles.get(id, ""))
		var tag: String = " · vencida" if done == "venceu" else (" · perdida" if done == "perdeu" else "")
		col.add_child(UiTheme.small_label(String(info["title"]) + tag, 19, UiTheme.INK))
		var d: Label = UiTheme.small_label(String(info["desc"]), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(900, 0)
		col.add_child(d)
		var b: Button = Button.new()
		b.name = "Lutar_%s" % id
		b.text = "Lutar"
		var why: String = Battle.start_block(id)
		b.disabled = not why.is_empty()
		b.tooltip_text = why
		b.custom_minimum_size = Vector2(150, 0)
		b.pressed.connect(func() -> void: battle_chosen.emit(id))
		row.add_child(b)
		# O que se sabe da guerra (aberta, quando vem, ou por que ainda não).
		var open: bool = why.is_empty()
		col.add_child(UiTheme.small_label(Campaign.status(id) if open else why, 14,
			UiTheme.INK if open else UiTheme.DANGER))
	var cap: int = Troops.max_for(GameState.rank)
	_band.add_child(UiTheme.small_label("%d de %d homens (%s). Soldo da lança: %s por dia, pago de manhã. Com menos de %d, a Companhia empresta gente até completar." % [
		Troops.count(), cap, Ranks.label(GameState.rank), CharacterOptions.money_text(Troops.daily_wage()), Troops.LOAN_UP_TO], 16))
	for i: int in GameState.troops.size():
		var t: Dictionary = GameState.troops[i]
		var row2: HBoxContainer = HBoxContainer.new()
		_band.add_child(row2)
		var vet: String = " · veterano" if Troops.is_veteran(t) else ""
		var l: Label = UiTheme.small_label("%s · %s%s · %d batalhas e abates" % [t["name"], Troops.KIND_LABELS[String(t["kind"])], vet, int(t.get("xp", 0))], 17, UiTheme.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(l)
		var dis: Button = Button.new()
		dis.text = "Dispensar"
		dis.pressed.connect(func() -> void:
			_status.text = Troops.dismiss(i)
			refresh())
		row2.add_child(dis)
	var hire: HBoxContainer = HBoxContainer.new()
	hire.add_theme_constant_override(&"separation", 10)
	_band.add_child(hire)
	for kind: String in Troops.RECRUIT_COST:
		var r: Button = Button.new()
		r.name = "Recrutar_%s" % kind
		r.text = "Recrutar %s (%s)" % [Troops.KIND_LABELS[kind].to_lower(), CharacterOptions.money_text(Troops.RECRUIT_COST[kind])]
		var why2: String = Troops.recruit_block(kind)
		r.disabled = not why2.is_empty()
		r.tooltip_text = why2
		r.pressed.connect(func() -> void:
			_status.text = Troops.recruit(kind)
			refresh())
		hire.add_child(r)
	if Campaign.can_ride():
		_ride.disabled = false
		var how: String = "do seu cavalo" if not GameState.own_horse.is_empty() else "de um cavalo emprestado da Companhia"
		_ride.text = ("Vou a cavalo (%s). Trocar para a pé" % how) if Campaign.rides() else "Vou a pé. Trocar para a cavalo"
	else:
		_ride.disabled = true
		_ride.text = "A pé (a cavalo só a partir de Cabo de Lança, ou Veterano com muito mérito)"
	_coins.text = "Bolsa: %s · %s" % [CharacterOptions.money_text(GameState.coins), CombatHud.clock_text()]
	var first: Button = find_child("Lutar_campo_sorvale", true, false) as Button
	UiTheme.focus_later(first if first != null and not first.disabled else find_child("Close", true, false) as Button)


func _clear(box: Control) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
