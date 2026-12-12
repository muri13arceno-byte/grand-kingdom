class_name SoundCaptions
extends VBoxContainer
## Legendas de sons (M10, acessibilidade): "[Gritos de guerra]" no canto da
## tela quando um som que conta algo toca (Sfx manda pelo EventBus). Ligar e
## desligar nas Opções. Mostra no máximo 3, cada uma por alguns segundos.

const SECONDS: float = 2.8
const MAX_LINES: int = 3


func _ready() -> void:
	name = "SoundCaptions"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -520
	offset_right = -28
	offset_top = -300
	offset_bottom = -150
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 4)
	EventBus.sound_caption.connect(show_caption)


func show_caption(text: String) -> void:
	while get_child_count() >= MAX_LINES:
		var old: Node = get_child(0)
		remove_child(old)
		old.queue_free()
	var l: Label = Label.new()
	l.text = "[%s]" % text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override(&"font_size", 22)
	l.add_theme_color_override(&"font_color", Color(1, 0.98, 0.92))
	l.add_theme_color_override(&"font_outline_color", Color(0.16, 0.11, 0.09))
	l.add_theme_constant_override(&"outline_size", 7)
	add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_interval(SECONDS)
	tw.tween_property(l, ^"modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func lines() -> PackedStringArray:
	var out: PackedStringArray = []
	for c: Node in get_children():
		if c is Label and not c.is_queued_for_deletion():
			out.append((c as Label).text)
	return out
