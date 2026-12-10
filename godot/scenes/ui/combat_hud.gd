class_name CombatHud
extends Control
## HUD de combate: vida e stamina do jogador, mira de 4 direções no centro
## (branco = sua direção, azul = seu bloqueio, vermelho = de onde vem o golpe
## do adversário), barra do adversário no duelo, placar, legendas e avisos.

const ARROW_DIST: float = 34.0
const ARROW_SIZE: float = 11.0
const COL_AIM: Color = Color(1.0, 0.98, 0.92, 0.95)
const COL_IDLE: Color = Color(1.0, 0.98, 0.92, 0.22)
const COL_BLOCK: Color = Color("#7FB8FF")
const COL_THREAT: Color = Color("#FF5A4E")

var player: Player
var enemy: Fighter
## Briga: todos os inimigos (a seta vermelha mostra quem está golpeando perto).
var foes: Array[Fighter] = []

var _health: ProgressBar
var _stamina: ProgressBar
var _bars: Control
var _enemy_box: VBoxContainer
var _enemy_name: Label
var _enemy_health: ProgressBar
var _score: Label
var _subtitle: Label
var _prompt: Label
var _flash: Label
var _status: Label
## Relógio (M6): dia, estação, hora e clima, no canto de cima.
var _clock: Label
var _gait: Label
var _horse_bar: ProgressBar
var _horse_row: Control
var _sub_timer: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	name = "CombatHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars = VBoxContainer.new()
	_bars.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bars.offset_left = -360
	_bars.offset_right = -28
	_bars.offset_top = -124
	_bars.offset_bottom = -28
	_bars.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bars.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bars)
	_status = _label(17)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bars.add_child(_status)
	# M7: montado, marcha e fôlego do cavalo por cima das barras.
	_gait = _label(19)
	_gait.name = "Gait"
	_gait.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bars.add_child(_gait)
	_horse_bar = _bar(_bars, "Cavalo", Color("#B07A4A"))
	_horse_row = _horse_bar.get_parent() as Control
	_health = _bar(_bars, "Vida", Color("#C8443A"))
	_stamina = _bar(_bars, "Stamina", Color("#E8C35A"))

	_enemy_box = VBoxContainer.new()
	_enemy_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_enemy_box.offset_left = -240
	_enemy_box.offset_right = 240
	_enemy_box.offset_top = 56
	_enemy_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_enemy_box.visible = false
	add_child(_enemy_box)
	_enemy_name = _label(22)
	_enemy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_box.add_child(_enemy_name)
	_enemy_health = ProgressBar.new()
	_enemy_health.custom_minimum_size = Vector2(480, 14)
	_enemy_health.show_percentage = false
	_style_bar(_enemy_health, Color("#C8443A"))
	_enemy_box.add_child(_enemy_health)
	_score = _label(20)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_box.add_child(_score)

	_subtitle = _label(24)
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.offset_left = -560
	_subtitle.offset_right = 560
	_subtitle.offset_top = -190
	_subtitle.offset_bottom = -130
	_subtitle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_subtitle)

	_prompt = _label(22)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.offset_top = 90
	_prompt.offset_bottom = 130
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)

	_clock = _label(18)
	_clock.name = "Clock"
	_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock.offset_left = -560
	_clock.offset_right = -24
	_clock.offset_top = 16
	_clock.offset_bottom = 44
	_clock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_clock)

	_flash = _label(26)
	_flash.set_anchors_preset(Control.PRESET_CENTER)
	_flash.offset_left = -300
	_flash.offset_right = 300
	_flash.offset_top = -120
	_flash.offset_bottom = -80
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_flash)


func setup(p: Player) -> void:
	player = p
	p.fighter.attack_resolved.connect(_on_my_attack)
	p.fighter.hit_taken.connect(_on_hit_taken)
	p.fighter.kicked.connect(func(_t: Fighter, broke: bool) -> void:
		show_flash("Guarda quebrada!" if broke else "Chute!", Color("#F6D04D")))


## Mostra a barra do adversário (null = esconde).
func set_enemy(f: Fighter) -> void:
	enemy = f
	_enemy_box.visible = f != null
	if f != null:
		foes.clear()
		_enemy_health.visible = true
		_enemy_name.text = f.display_name
		_score.text = ""


## Briga: mostra quantos estão de pé (sem barra de adversário).
func set_brawl(list: Array[Fighter], title: String = "Briga das levas") -> void:
	foes = list
	enemy = null
	_enemy_box.visible = not list.is_empty()
	_enemy_name.text = title if not list.is_empty() else ""
	_enemy_health.visible = list.is_empty()
	_score.text = ""


func set_brawl_count(mine: int, theirs: int) -> void:
	_score.text = "De pé: seu grupo (azul) %d × %d vermelho" % [mine, theirs]


## Briga do acampamento: quantos ainda estão de pé do outro lado.
func set_foes_standing(standing: int, total: int) -> void:
	_score.text = "De pé: %d de %d" % [standing, total]


func set_score(mine: int, theirs: int) -> void:
	_score.text = "Rodadas: você %d × %d %s" % [mine, theirs, enemy.display_name if enemy != null else ""]


func show_line(speaker: String, text: String, seconds: float) -> void:
	_subtitle.text = ("%s: %s" % [speaker, text]) if not speaker.is_empty() else text
	_sub_timer = seconds


## Cada fonte (acampamento, pátio) manda só quando o texto dela muda; a dica
## mostra a primeira que tem algo, para uma vazia não apagar a outra.
var _prompts: Dictionary[StringName, String] = {}


func set_prompt(text: String) -> void:
	_prompt.text = text


func set_source_prompt(text: String, source: StringName) -> void:
	_prompts[source] = text
	var shown: String = ""
	for t: String in _prompts.values():
		if not t.is_empty():
			shown = t
			break
	_prompt.text = shown


func show_flash(text: String, color: Color = COL_AIM) -> void:
	_flash.text = text
	_flash.add_theme_color_override(&"font_color", color)
	_flash_timer = 1.1


func _on_my_attack(_target: Fighter, result: CombatRules.Result, amount: int) -> void:
	match result:
		CombatRules.Result.HIT: show_flash("Acertou (%d)" % amount)
		CombatRules.Result.BLOCKED: show_flash("Bloqueado", COL_BLOCK)
		CombatRules.Result.PARRIED: show_flash("Aparado! Você ficou aberto", COL_THREAT)
		CombatRules.Result.GUARD_BROKEN: show_flash("Quebrou a guarda (%d)" % amount, Color("#F6D04D"))


func _on_hit_taken(_attacker: Fighter, result: CombatRules.Result, amount: int, type: CombatRules.DmgType) -> void:
	match result:
		CombatRules.Result.HIT: show_flash("Levou %d (%s)" % [amount, CombatRules.TYPE_NAMES[type]], COL_THREAT)
		CombatRules.Result.BLOCKED: show_flash("Bloqueou", COL_BLOCK)
		CombatRules.Result.PARRIED: show_flash("Aparou!", Color("#9ED15C"))
		CombatRules.Result.GUARD_BROKEN: show_flash("Sem fôlego: guarda quebrada", COL_THREAT)


func _process(delta: float) -> void:
	_sub_timer -= delta
	_subtitle.visible = _sub_timer > 0.0
	_flash_timer -= delta
	_flash.visible = _flash_timer > 0.0
	_clock.text = clock_text()
	if player == null:
		return
	var f: Fighter = player.fighter
	_health.max_value = f.max_health
	_health.value = f.health
	_stamina.max_value = f.max_stamina
	_stamina.value = f.stamina
	var status: PackedStringArray = []
	if f.wounds.bleed_rate() > 0.0:
		status.append("Sangrando — [B] atadura")
	if f.wounds.fever() >= 1.0:
		status.append("Febre")
	elif f.wounds.fever() > 0.25:
		status.append("Ferida infeccionando")
	if not f.wounds.can_sprint():
		status.append("Perna quebrada")
	if f.wounds.arm_mult() < 1.0:
		status.append("Braço quebrado")
	_status.text = "  ·  ".join(status)
	_status.add_theme_color_override(&"font_color", Color("#FF8A7E") if f.wounds.bleed_rate() > 0.0 else Color(1, 0.98, 0.92))
	var h: Horse = player.mount
	_gait.visible = h != null
	_horse_row.visible = h != null
	if h != null:
		# A fonte padrão não tem ▮▯: marcha em barras simples.
		var pips: String = ""
		for g: int in range(HorseRules.Gait.WALK, HorseRules.Gait.GALLOP + 1):
			pips += "I" if g <= h.gait and h.speed > 0.05 else "·"
		_gait.text = "%s · %s  %s" % [h.horse_name, h.gait_label(), pips]
		_horse_bar.max_value = HorseRules.STAMINA_MAX
		_horse_bar.value = h.stamina
	_bars.visible = h != null or player.in_stance() or f.health < f.max_health or f.stamina < f.max_stamina - 0.5 or not status.is_empty()
	if enemy != null:
		_enemy_health.max_value = enemy.max_health
		_enemy_health.value = enemy.health
	queue_redraw()


## "Dia 3 · Outono · 14h05 · Chuva"
static func clock_text() -> String:
	return "Dia %d · %s · %s · %s" % [GameState.day, Calendar.season_label(GameState.day),
		Calendar.clock_text(GameState.minute), Weather.label(GameState.weather())]


func _draw() -> void:
	if player == null:
		return
	_draw_lance()
	if not player.in_stance():
		return
	var c: Vector2 = size * 0.5
	var f: Fighter = player.fighter
	var threat: int = -1
	if enemy != null and enemy.is_attacking():
		threat = CombatRules.incoming_side(enemy.attack_dir)
	# Briga: o golpe mais perto vindo para cima de você.
	var me: Node3D = player
	var best: float = INF
	for foe: Fighter in foes:
		if not is_instance_valid(foe) or not foe.is_attacking() or foe.body() == null:
			continue
		var d: float = foe.body().global_position.distance_to(me.global_position)
		if d < foe.weapon.reach + 0.6 and d < best:
			best = d
			threat = CombatRules.incoming_side(foe.attack_dir)
	for d: int in [CombatRules.Dir.UP, CombatRules.Dir.DOWN, CombatRules.Dir.LEFT, CombatRules.Dir.RIGHT]:
		var col: Color = COL_IDLE
		if f.is_blocking() and f.block_dir == d:
			col = COL_BLOCK
		elif d == player.aim_dir:
			col = COL_AIM
		_arrow(c, d, col, 1.0)
		if d == threat:
			_arrow(c, d, COL_THREAT, 1.55)
	draw_circle(c, 2.5, COL_AIM)


## M7: onde a ponta da lança vai passar (para mirar na quintana e nas argolas).
func _draw_lance() -> void:
	if not player.is_mounted() or player.couch <= 0.0:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var tip: Vector3 = player.lance_tip()
	if cam.is_position_behind(tip):
		return
	var p: Vector2 = cam.unproject_position(tip)
	var armed: bool = player.couch >= 1.0 and player.mount != null \
			and absf(player.mount.speed) >= HorseRules.CHARGE_MIN_SPEED
	var col: Color = COL_AIM if armed else Color(1, 1, 1, 0.5)
	draw_arc(p, 11.0, 0.0, TAU, 24, Color(0.16, 0.11, 0.09, 0.9), 5.0)
	draw_arc(p, 11.0, 0.0, TAU, 24, col, 2.5)
	draw_circle(p, 2.5, col)


func _arrow(c: Vector2, d: int, col: Color, dist_k: float) -> void:
	var dir: Vector2 = {CombatRules.Dir.UP: Vector2.UP, CombatRules.Dir.DOWN: Vector2.DOWN,
			CombatRules.Dir.LEFT: Vector2.LEFT, CombatRules.Dir.RIGHT: Vector2.RIGHT}[d]
	var tip: Vector2 = c + dir * (ARROW_DIST * dist_k + ARROW_SIZE)
	var base: Vector2 = c + dir * ARROW_DIST * dist_k
	var side: Vector2 = Vector2(-dir.y, dir.x) * ARROW_SIZE
	var pts: PackedVector2Array = [tip, base + side, base - side]
	draw_colored_polygon(pts, col)
	draw_polyline(PackedVector2Array([tip, base + side, base - side, tip]), Color(0.16, 0.11, 0.09, col.a), 2.0)


func _label(font_size: int) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", Color(1, 0.98, 0.92))
	l.add_theme_color_override(&"font_outline_color", Color(0.16, 0.11, 0.09))
	l.add_theme_constant_override(&"outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(parent: Control, caption: String, color: Color) -> ProgressBar:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	var l: Label = _label(18)
	l.text = caption
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var b: ProgressBar = ProgressBar.new()
	b.custom_minimum_size = Vector2(230, 16)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.show_percentage = false
	_style_bar(b, color)
	row.add_child(b)
	return b


func _style_bar(b: ProgressBar, color: Color) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.11, 0.09, 0.75)
	bg.set_corner_radius_all(4)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	b.add_theme_stylebox_override(&"background", bg)
	b.add_theme_stylebox_override(&"fill", fill)
