class_name Dagan
extends NpcFighter
## Mestre de Armas Dagan Volk (docs/lore/enciclopedia.md): instrutor das levas.
## Alto, magro, tapa-olho no olho esquerdo, espada de treino de madeira.
## Luta com a IA de NpcFighter, bem afiada: lê o golpe ~68% das vezes e reage
## rápido. Fala pouco e humilha com uma frase.

const LINE_COOLDOWN: float = 3.5

## Fala curta (legenda na tela).
signal said(text: String)

const LINES: Dictionary[StringName, Array] = {
	&"parry": ["Lento.", "Eu vi esse golpe antes de você pensar nele.", "Você avisa com o ombro."],
	&"hit_player": ["Morto. De novo.", "Guarda.", "Na frente de verdade, isso era o seu pescoço."],
	&"took_hit": ["Bom. De novo.", "Isso. Não comemora.", "Sorte. Prova que não foi."],
	&"turtle": ["Bloquear não ganha luta.", "Guarda parada é porta aberta."],
	&"tired": ["Respira. O inimigo não espera."],
}

var _line_timer: float = 0.0


## Ficha do Dagan para o modelo (corpo, rosto e marcas).
static func make_sheet() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"masculino"
	s.height = 0.95
	s.build = &"magro"
	s.age = 41
	s.face_shape = &"fino"
	s.nose_length = 0.5
	s.nose_width = -0.2
	s.mouth_width = -0.3
	s.brows = &"grossa"
	s.eye_shape = &"estreito"
	s.eye_color = &"cinza"
	s.skin = &"trigueira"
	s.marks = [&"tapa_olho", &"cicatriz_olho"]
	s.hair_style = &"raspado"
	s.hair_color = &"preto"
	s.beard = &"por_fazer"
	s.social_class = &"ferreiro"
	s.first_name = "Dagan"
	s.family_name = "Volk"
	return s


func _init() -> void:
	super._init()
	name = "Dagan"
	sheet = make_sheet()
	display_name = "Mestre Dagan"
	forca = 6
	vigor = 7
	esgrima = 45
	read_chance = 0.68
	react_min = 0.14
	react_max = 0.34
	move_speed = 2.1
	attack_wait = Vector2(1.0, 2.2)
	_rng.seed = 41


func say(key: StringName, force: bool = false) -> void:
	if _line_timer > 0.0 and not force:
		return
	var options: Array = LINES.get(key, [])
	if options.is_empty():
		return
	_line_timer = LINE_COOLDOWN
	said.emit(options[_rng.randi() % options.size()])


func _tick_lines(delta: float) -> void:
	_line_timer = maxf(_line_timer - delta, 0.0)


func _on_event(key: StringName) -> void:
	say(key, key == &"parry")
