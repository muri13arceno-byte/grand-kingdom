class_name HelpScreen
extends PanelContainer
## Ajuda (M10): a lista de comandos saiu da tela e mora aqui, por assunto.
## Abre com H (ou "Comandos" no menu de pausa) e pausa o jogo. O que vale
## agora (batalha, a cavalo) aparece primeiro e marcado.

signal close_requested

## [título, [[tecla, o que faz], ...]]
const SECTIONS: Array = [
	["Andar e câmera", [
		["W A S D", "andar"], ["Shift", "correr"], ["C", "agachar"], ["Espaço", "pular"],
		["V", "trocar câmera (ombro ou distante)"], ["Mouse", "olhar em volta"],
		["E", "interagir, conversar, montar"], ["Esc", "menu (salvar, opções, sair)"]]],
	["Combate a pé", [
		["Mexa o mouse", "escolhe a direção do golpe (cima, baixo, esquerda, direita)"],
		["Clique esquerdo", "ataca (segure para armar mais forte)"],
		["Clique direito", "bloqueia o lado escolhido"], ["F", "chuta (com escudo: empurrão)"],
		["B", "atadura no ferimento que sangra"], ["R", "briga das levas (perto do Mestre Dagan)"]]],
	["A cavalo", [
		["W / S", "sobem e descem a marcha"], ["A / D", "rédeas"], ["Shift", "esporas"],
		["Clique direito", "abaixa a lança"], ["X", "troca espada e lança"], ["E parado", "desce do cavalo"]]],
	["Vida no acampamento", [
		["E perto de alguém", "conversar"], ["1 a 4", "escolhem a fala"], ["I ou Tab", "inventário e ferimentos"],
		["J", "diário (missões, patente, o que dizem de você)"], ["T", "esperar"], ["E na fogueira", "dormir"]]],
	["Viagem", [
		["M", "mapa de viagem"], ["Quadro de ordens", "ao lado do sargento, no Pátio"],
		["Curral do Yesun", "cavalos, a oeste do Pátio"], ["Mesa do Marechal", "Acampamento de Sorvale: batalhas e a sua lança"]]],
	["Batalha", [
		["F1 a F4", "escolhem um esquadrão"], ["F5", "todos os seus"], ["1", "Carregar"], ["2", "Segurar aqui"],
		["3", "Seguir você"], ["4", "Recuar"], ["5", "Avançar"], ["6", "Formação"], ["7", "Arqueiros atiram ou seguram"]]],
	["Controle (gamepad)", [
		["Analógicos", "andar e olhar; clique do esquerdo corre, do direito agacha"],
		["RB / LB", "ataca / bloqueia"], ["Y", "chuta"], ["A B X Y", "escolhem a fala nas conversas"]]],
]

var _cols: Array[VBoxContainer] = []


func _ready() -> void:
	name = "HelpScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -800
	offset_right = 800
	offset_top = -460
	offset_bottom = 460
	visible = false
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	v.add_child(head)
	var t: Label = UiTheme.title_label("Comandos", 32)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close: Button = Button.new()
	close.name = "Close"
	close.text = "Fechar (H ou Esc)"
	close.pressed.connect(close_requested.emit)
	head.add_child(close)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 40)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(row)
	for i: int in 2:
		var c: VBoxContainer = VBoxContainer.new()
		c.add_theme_constant_override(&"separation", 4)
		c.custom_minimum_size = Vector2(740, 0)
		row.add_child(c)
		_cols.append(c)
	refresh(false, false)
	UiTheme.keep_in_view(self)


## Monta as seções; a que vale agora vem primeiro.
func refresh(in_battle: bool, mounted: bool) -> void:
	for c: VBoxContainer in _cols:
		for n: Node in c.get_children():
			c.remove_child(n)
			n.queue_free()
	var now: String = "Batalha" if in_battle else ("A cavalo" if mounted else "")
	var order: Array = []
	for s: Array in SECTIONS:
		if s[0] == now:
			order.push_front(s)
		else:
			order.append(s)
	var lines: Array[int] = [0, 0]
	for s: Array in order:
		var col: int = 0 if lines[0] <= lines[1] else 1
		lines[col] += (s[1] as Array).size() + 2
		var box: VBoxContainer = _cols[col]
		var title: String = String(s[0]) + ("  · agora" if s[0] == now else "")
		box.add_child(UiTheme.title_label(title, 22))
		for k: Array in s[1]:
			var r: HBoxContainer = HBoxContainer.new()
			r.add_theme_constant_override(&"separation", 12)
			box.add_child(r)
			var key: Label = UiTheme.small_label(String(k[0]), 17, UiTheme.ACCENT)
			key.custom_minimum_size = Vector2(190, 0)
			r.add_child(key)
			var what: Label = UiTheme.small_label(String(k[1]), 17, UiTheme.INK)
			what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			what.custom_minimum_size = Vector2(530, 0)
			r.add_child(what)
		box.add_child(HSeparator.new())


func section_titles() -> PackedStringArray:
	var out: PackedStringArray = []
	for s: Array in SECTIONS:
		out.append(String(s[0]))
	return out
