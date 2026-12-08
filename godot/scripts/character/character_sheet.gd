class_name CharacterSheet
extends Resource
## Ficha do personagem: tudo o que foi escolhido nas 11 etapas da criação
## (ver docs/GDD.md e o modelo em docs/lore/ficha-murilo-corvaz.md).
## Guarda só as escolhas. O que vem delas (atributos, habilidades, moedas,
## itens, missão pessoal, frase de história) sai de CharacterOptions.derive(),
## então uma regra nova vale também para fichas antigas.
## Os ids das escolhas estão em CharacterOptions.

# 1. Corpo
@export var sex: StringName = &"masculino"
## 0 = o mais baixo, 1 = o mais alto (ver CharacterOptions.height_m).
@export_range(0.0, 1.0) var height: float = 0.75
@export var build: StringName = &"magro"
@export_range(15, 50) var age: int = 16

# 2. Rosto
@export var face_shape: StringName = &"oval"
## -1 fino ... +1 largo
@export_range(-1.0, 1.0) var nose_width: float = 0.0
## -1 curto ... +1 comprido
@export_range(-1.0, 1.0) var nose_length: float = 0.0
@export_range(-1.0, 1.0) var mouth_width: float = 0.0
@export var brows: StringName = &"reta"
@export var eye_shape: StringName = &"amendoado"
@export var eye_color: StringName = &"castanho_escuro"
@export_range(-1.0, 1.0) var ear_size: float = 0.0
@export var skin: StringName = &"morena"
@export var marks: Array[StringName] = []

# 3. Cabelo e barba
@export var hair_style: StringName = &"curto"
@export var hair_color: StringName = &"preto"
@export var beard: StringName = &"nenhuma"

# 4. Origem
@export var kingdom: StringName = &"valdoria"
@export var social_class: StringName = &"campones"
@export var parents: StringName = &"pai_morto"
@export_range(0, 6) var siblings: int = 2
@export var reason: StringName = &"divida"

# 5. Aptidões
@export var craft: StringName = &"arar"
@export var fight_exp: StringName = &"brigas"
@export var horse_exp: StringName = &"carga"

# 6. Fé
@export var faith: StringName = &"habito"

# 7. Temperamento
@export var temperament: StringName = &"teimoso"

# 8. Segredo
@export var secret: StringName = &"mentira"

# 9. Pertences (o resto sai da origem)
@export var keepsake: StringName = &"pingente_chama"

# 10. Nome
@export var first_name: String = ""
@export var family_name: String = ""
## Opcional: de onde vem o apelido da família.
@export_multiline var family_origin: String = ""


## Campos salvos, na ordem das etapas. Usado por to_dict/from_dict.
const FIELDS: Array[StringName] = [
	&"sex", &"height", &"build", &"age",
	&"face_shape", &"nose_width", &"nose_length", &"mouth_width", &"brows",
	&"eye_shape", &"eye_color", &"ear_size", &"skin", &"marks",
	&"hair_style", &"hair_color", &"beard",
	&"kingdom", &"social_class", &"parents", &"siblings", &"reason",
	&"craft", &"fight_exp", &"horse_exp",
	&"faith", &"temperament", &"secret", &"keepsake",
	&"first_name", &"family_name", &"family_origin",
]


func full_name() -> String:
	return ("%s %s" % [first_name.strip_edges(), family_name.strip_edges()]).strip_edges()


func is_female() -> bool:
	return sex == &"feminino"


## Só tipos simples (vale para JSON): StringName vira String, listas viram Array.
func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for field: StringName in FIELDS:
		var value: Variant = get(field)
		if value is StringName:
			value = String(value)
		elif value is Array:
			var list: Array = []
			for item: Variant in value:
				list.append(String(item))
			value = list
		out[String(field)] = value
	return out


## Lê um dicionário (de save ou JSON). Campo ausente ou de tipo errado fica
## com o valor padrão; nada além dos campos conhecidos é lido.
static func from_dict(data: Dictionary) -> CharacterSheet:
	var sheet: CharacterSheet = CharacterSheet.new()
	for field: StringName in FIELDS:
		var key: String = String(field)
		if not data.has(key):
			continue
		var current: Variant = sheet.get(field)
		var value: Variant = data[key]
		match typeof(current):
			TYPE_STRING_NAME:
				if value is String or value is StringName:
					sheet.set(field, StringName(value))
			TYPE_STRING:
				if value is String:
					sheet.set(field, value)
			TYPE_INT:
				if value is int or value is float:
					sheet.set(field, int(value))
			TYPE_FLOAT:
				if value is int or value is float:
					sheet.set(field, float(value))
			TYPE_ARRAY:
				if value is Array:
					var list: Array[StringName] = []
					for item: Variant in value:
						if item is String or item is StringName:
							list.append(StringName(item))
					sheet.set(field, list)
	return sheet


func copy() -> CharacterSheet:
	return CharacterSheet.from_dict(to_dict())
