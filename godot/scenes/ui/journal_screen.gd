class_name JournalScreen
extends PanelContainer
## Diário (J): missões (principal, secundárias e a pessoal da ficha) com o que
## já aconteceu, a patente e o soldo, o que o sargento acha de você (sem
## número: escolha 1B) e quem lembra do quê. Abre com o jogo pausado.

signal close_requested

var _quests: VBoxContainer
var _side: VBoxContainer


func _ready() -> void:
	name = "JournalScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -620
	offset_right = 620
	offset_top = -380
	offset_bottom = 380
	visible = false
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 28)
	add_child(cols)
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(700, 0)
	cols.add_child(left)
	left.add_child(UiTheme.title_label("Diário", 30))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(690, 660)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_quests = VBoxContainer.new()
	_quests.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quests.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_quests)
	var right: VBoxContainer = VBoxContainer.new()
	right.custom_minimum_size = Vector2(440, 0)
	right.add_theme_constant_override(&"separation", 6)
	cols.add_child(right)
	var side_scroll: ScrollContainer = ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(440, 640)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(side_scroll)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override(&"separation", 6)
	side_scroll.add_child(_side)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Fechar (J)"
	close.pressed.connect(close_requested.emit)
	right.add_child(close)


func refresh() -> void:
	if not visible:
		return
	_clear(_quests)
	var order: Array[String] = ["principal", "gerada", "secundaria", "pessoal"]
	var active: Array[Dictionary] = []
	var closed: Array[Dictionary] = []
	for kind: String in order:
		for q: Dictionary in GameState.quests:
			if String(q.get("kind", "pessoal")) == kind:
				(active if q.get("state", "ativa") == "ativa" else closed).append(q)
	_quests.add_child(UiTheme.title_label("Missões", 22))
	if active.is_empty():
		_quests.add_child(UiTheme.small_label("Nenhuma missão em aberto.", 17))
	for q: Dictionary in active:
		_quest_block(q)
	if not closed.is_empty():
		_quests.add_child(HSeparator.new())
		_quests.add_child(UiTheme.title_label("Encerradas", 20))
		for q: Dictionary in closed:
			_quest_block(q)
	_clear(_side)
	_side.add_child(UiTheme.small_label("%s · %s · %s" % [Calendar.date_text(GameState.day, GameState.year),
		Calendar.clock_text(GameState.minute), Weather.label(GameState.weather())], 16, UiTheme.ACCENT))
	_side.add_child(UiTheme.title_label("Patente", 22))
	var soldo: int = Ranks.soldo(GameState.rank)
	_side.add_child(UiTheme.small_label("%s · soldo de %s por dia (quando pagam)" % [Ranks.label(GameState.rank),
		CharacterOptions.money_text(soldo)], 18, UiTheme.INK))
	_side.add_child(UiTheme.small_label(Ranks.opinion(GameState.merit, GameState.rank), 17))
	if GameState.soldo_owed > 0:
		_side.add_child(UiTheme.small_label("A Coroa te deve %s de soldo atrasado." % CharacterOptions.money_text(GameState.soldo_owed), 16, UiTheme.DANGER))
	_side.add_child(UiTheme.small_label("Onde: %s" % WorldMap.place_name(GameState.region), 16, UiTheme.INK))
	_side.add_child(UiTheme.small_label(HorseMarket.journal_line(), 16, UiTheme.INK))
	# M10: as medidas do destino, em palavras (sem número).
	_side.add_child(HSeparator.new())
	_side.add_child(UiTheme.title_label("O que dizem de você", 22))
	for row: Array in Destiny.ledger():
		if row[0] == "Patente":
			continue
		var dl: Label = UiTheme.small_label("%s — %s" % [row[0], row[1]], 16, UiTheme.INK)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(420, 0)
		_side.add_child(dl)
	_side.add_child(HSeparator.new())
	_side.add_child(UiTheme.title_label("Facções", 22))
	for f: StringName in Factions.LIST:
		var l: Label = UiTheme.small_label("%s — %s" % [Factions.name_of(f), Factions.opinion(f)], 18, UiTheme.INK)
		l.tooltip_text = String(Factions.INFO[f]["desc"])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		_side.add_child(l)
	_side.add_child(HSeparator.new())
	_side.add_child(UiTheme.title_label("Quem lembra de você", 22))
	var any: bool = false
	var npcs: Array = GameState.npc_memory.keys()
	for npc: Variant in GameState.relations.keys():
		if not npcs.has(npc):
			npcs.append(npc)
	for npc: Variant in npcs:
		any = true
		var who: String = DialogueEffects.npc_name(String(npc))
		who = who.left(1).to_upper() + who.substr(1)
		_side.add_child(UiTheme.small_label("%s — %s" % [who, relation_word(GameState.relation(StringName(npc)))], 18, UiTheme.INK))
		for key: Variant in GameState.npc_memory.get(npc, []):
			var text: String = DialogueLibrary.memory_text(StringName(npc), String(key))
			if not text.is_empty():
				_side.add_child(UiTheme.small_label("  • " + text, 16))
	if not any:
		_side.add_child(UiTheme.small_label("Ninguém ainda. Você é só mais um na fila.", 17))


func _quest_block(q: Dictionary) -> void:
	var state: String = String(q.get("state", "ativa"))
	var mark: String = {"ativa": "", "feita": "  ✓", "falhou": "  ✗"}.get(state, "")
	var kind: String = QuestBook.KIND_LABELS.get(String(q.get("kind", "")), "")
	var title: Label = UiTheme.small_label("%s%s" % [q.get("title", ""), mark], 20, UiTheme.INK if state == "ativa" else UiTheme.INK_SOFT)
	_quests.add_child(title)
	if not kind.is_empty():
		_quests.add_child(UiTheme.small_label(kind, 14, UiTheme.ACCENT))
	if state == "ativa":
		_quests.add_child(UiTheme.small_label(String(q.get("desc", "")), 16))
		for task: Dictionary in QuestBook.tasks(String(q["id"])):
			var done: bool = task["done"]
			_quests.add_child(UiTheme.small_label("  %s %s" % ["☑" if done else "☐", task["text"]], 16,
				UiTheme.INK_SOFT if done else UiTheme.INK))
	var log: Array = q.get("log", [])
	# Só o que aconteceu depois do começo (o começo já é a descrição).
	for i: int in range(1, log.size()):
		_quests.add_child(UiTheme.small_label("  " + String(log[i]), 15, UiTheme.INK_SOFT))


static func relation_word(r: int) -> String:
	if r <= -4:
		return "te odeia"
	if r < 0:
		return "não gosta de você"
	if r == 0:
		return "indiferente"
	if r < 4:
		return "simpatiza com você"
	return "confia em você"


func _clear(box: Node) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
