class_name PlayerModel
extends Node3D
## Corpo do personagem do jogador, montado a partir da ficha (CharacterSheet).
## Sem ficha, usa o Murilo Corvaz (docs/lore/ficha-murilo-corvaz.md).
## Corpo base, cabelos e animações CC0 da Quaternius (docs/LICENCAS.md); o visual
## é do jogo: roupas geradas por código (ClothBuilder), rosto ajustado por
## deformação, cores lisas com luz toon, cabeça e mãos maiores (docs/ARTE.md).
## O modelo olha para +Z local (o Player gira este nó).

const BODY_SCENES: Dictionary[StringName, PackedScene] = {
	&"masculino": preload("res://assets/characters/base/Superhero_Male_FullBody.gltf"),
	&"feminino": preload("res://assets/characters/base/Superhero_Female_FullBody.gltf"),
}
const BODY_MESH: Dictionary[StringName, String] = {&"masculino": "SuperHero_Male", &"feminino": "Superhero_Female"}
## Posição do osso da cabeça (descanso) em cada corpo base, medida nos glTF.
## Cabelo modelado para um corpo vai para o outro deslocado por essa diferença.
const MODEL_HEAD: Dictionary[StringName, Vector3] = {
	&"masculino": Vector3(0.0, 1.5998, -0.0174),
	&"feminino": Vector3(0.0, 1.5496, -0.0109),
}
## Altura do corpo base (m) sem a cabeça maior, para escalar até a altura da ficha.
const BASE_HEIGHT: Dictionary[StringName, float] = {&"masculino": 1.82, &"feminino": 1.775}
const HAIR_DIR: String = "res://assets/characters/base/%s.gltf"
const ANIM_PATH: String = "res://assets/animations/UAL1_Standard.glb"
const CHAR_SHADER: Shader = preload("res://shaders/character.gdshader")

## Velocidade (m/s) em que cada animação de locomoção não escorrega o pé.
const IDLE_NATIVE: float = 0.0
const WALK_NATIVE: float = 0.975
const JOG_NATIVE: float = 5.36
const SPRINT_NATIVE: float = 8.25
const CROUCH_NATIVE: float = 0.75

const LOOPING: Array[String] = ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Sword_Idle", "Driving"]
const ONE_SHOT: Array[String] = ["Jump", "Hit_Chest", "Death01", "Pistol_Aim_Neutral"]
## Ossos em que a guarda de combate (Sword_Idle) vale: os dois braços, a partir
## das clavículas. O tronco e a cabeça ficam da locomoção (a guarda curvava demais).
const STANCE_ROOTS: Array[String] = ["clavicle_l", "clavicle_r"]

const HEAD_SCALE: float = 1.16
const HAND_SCALE: float = 1.12

## Afinamento por osso do porte "magro" (o corpo base é de herói musculoso).
const SLIM_THIN: Dictionary[String, float] = {"spine_01": 0.84, "spine_02": 0.8, "spine_03": 0.8, "pelvis": 0.9,
		"neck_01": 0.85, "clavicle_l": 0.75, "clavicle_r": 0.75, "upperarm_l": 0.72, "upperarm_r": 0.72,
		"lowerarm_l": 0.8, "lowerarm_r": 0.8, "thigh_l": 0.84, "thigh_r": 0.84, "calf_l": 0.86, "calf_r": 0.86}
## Quanto do afinamento "magro" fica em cada porte (1 = todo, 0 = corpo base).
const BUILD_SLIM: Dictionary[StringName, float] = {&"magro": 1.0, &"medio": 0.6, &"forte": 0.2, &"atarracado": 0.1}

## Animações adaptadas a cada corpo (lidas uma vez só por corpo).
static var _libraries: Dictionary[StringName, AnimationLibrary] = {}
## M9: corpos já vestidos, guardados por `cache_key` (soldados do mesmo molde
## copiam o corpo pronto em vez de costurar a roupa de novo).
static var _body_cache: Dictionary[String, Node3D] = {}

## Emitido depois de remontar o corpo (esqueleto novo).
signal rebuilt

## Ficha usada. Troque com apply_sheet() para remontar o corpo.
var sheet: CharacterSheet
## Armadura vestida (M4): elmo e peça do corpo (null = nada). Troque com set_gear().
var head_gear: ItemData = null
var body_gear: ItemData = null
## Braçadeira do grupo na briga (cor; transparente = sem).
var armband: Color = Color(0, 0, 0, 0)
var skeleton: Skeleton3D
var anim_tree: AnimationTree
## M9: chave do molde (vazio = monta do zero, sem guardar).
var cache_key: String = ""
## M9: arco armado (0..1): braços na pose de mira.
var _aim: float = 0.0
var _aim_target: float = 0.0

var _crouch_amount: float = 0.0
var _crouch_target: float = 0.0
var _air_amount: float = 0.0
var _was_grounded: bool = true
var _stance: float = 0.0
var _down_amount: float = 0.0
var _down_target: float = 0.0
## M7: montado (pose sentada com as pernas abertas na sela e as mãos nas rédeas).
var riding: bool = false
var _ride_amount: float = 0.0
var _ride_pose: RidePose
var _stand_pelvis_y: float = -1.0


func _ready() -> void:
	if sheet == null:
		# Sem referência direta ao autoload: o modelo também roda em ferramentas (-s).
		var state: Node = get_node_or_null(^"/root/GameState")
		var current: Variant = state.get(&"sheet") if state != null else null
		sheet = current if current is CharacterSheet else CharacterOptions.murilo()
	_build()


## Remonta o corpo com outra ficha (prévia da criação de personagem).
func apply_sheet(new_sheet: CharacterSheet) -> void:
	sheet = new_sheet.copy()
	if not is_inside_tree():
		return
	var old: Node = get_node_or_null(^"Body")
	if old != null:
		remove_child(old)
		old.free()
	skeleton = null
	anim_tree = null
	_build()


## Veste elmo e peça do corpo. Só remonta o corpo se mudou algo.
func set_gear(head: ItemData, body_piece: ItemData, band: Color = armband) -> void:
	if head == head_gear and body_piece == body_gear and band == armband:
		return
	head_gear = head
	body_gear = body_piece
	armband = band
	if sheet != null and is_inside_tree():
		apply_sheet(sheet)


func _build() -> void:
	var sex: StringName = &"feminino" if sheet.is_female() else &"masculino"
	var body_root: Node3D
	if not cache_key.is_empty() and _body_cache.has(cache_key):
		body_root = _body_cache[cache_key].duplicate() as Node3D
		body_root.name = "Body"
		add_child(body_root)
		skeleton = body_root.get_node(^"Armature/Skeleton3D")
	else:
		body_root = BODY_SCENES[sex].instantiate()
		body_root.name = "Body"
		add_child(body_root)
		skeleton = body_root.get_node(^"Armature/Skeleton3D")
		_dress(skeleton.get_node(NodePath(BODY_MESH[sex])))
		_set_proportions()
		var s: float = CharacterOptions.height_m(sheet) / BASE_HEIGHT[sex]
		body_root.scale = Vector3(s, s, s)
		if sheet.build == &"atarracado":
			body_root.scale *= Vector3(1.06, 1.0, 1.06)
		if not cache_key.is_empty():
			_body_cache[cache_key] = body_root.duplicate() as Node3D
	_setup_animation(body_root, sex)
	rebuilt.emit()


## Esquece os corpos guardados (fim da batalha).
static func clear_body_cache() -> void:
	for n: Node3D in _body_cache.values():
		if is_instance_valid(n):
			n.free()
	_body_cache.clear()


static func cached_bodies() -> int:
	return _body_cache.size()


# ---------------------------------------------------------------- visual

static func material(color: Color, shadow: Color = Palette.SHADOW_TINT, spec: float = 0.0,
		texture: Texture2D = null) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = CHAR_SHADER
	mat.set_shader_parameter(&"albedo", color)
	mat.set_shader_parameter(&"shadow_tint", shadow)
	mat.set_shader_parameter(&"spec_strength", spec)
	if texture != null:
		mat.set_shader_parameter(&"albedo_tex", texture)
	return mat


## Jovem (até ~25 anos): 1 aos 15, 0 aos 25. Deixa o rosto mais novo.
func _youth() -> float:
	return clampf((25.0 - sheet.age) / 10.0, 0.0, 1.0)


func _skin_color() -> Color:
	return CharacterOptions.color_of(&"skin", sheet.skin)


## Cor do cabelo, ficando grisalho depois dos 40.
func _hair_color() -> Color:
	var c: Color = CharacterOptions.color_of(&"hair_color", sheet.hair_color)
	var grey: float = clampf((sheet.age - 40.0) / 20.0, 0.0, 0.6)
	return c.lerp(Color("#9A9894"), grey)


func _outfit(part: String) -> Color:
	var outfit: Dictionary = Palette.OUTFITS.get(sheet.social_class, Palette.OUTFITS[&"campones"])
	return outfit[part]


func _dress(body_mesh: MeshInstance3D) -> void:
	# Pele lisa (sem textura: rosto limpo), sombra quente em vez de lilás.
	body_mesh.material_override = material(_skin_color(), Palette.SKIN_SHADOW)
	var eyes: MeshInstance3D = skeleton.get_node(^"Eyes")
	var eye_tex: Texture2D = (eyes.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
	var eye_mat: ShaderMaterial = material(Color.WHITE, Palette.SKIN_SHADOW, 1.6, eye_tex)
	eye_mat.set_shader_parameter(&"spec_gloss", 160.0)
	eye_mat.set_shader_parameter(&"iris_color", CharacterOptions.color_of(&"eye_color", sheet.eye_color))
	eye_mat.set_shader_parameter(&"iris_strength", 1.0)
	eyes.material_override = eye_mat
	var brows: MeshInstance3D = skeleton.get_node(^"Eyebrows")
	var hair: Color = _hair_color()
	brows.material_override = material(Palette.BROWS if hair.get_luminance() < 0.2 else hair.darkened(0.15))

	var body: ClothBuilder.Body = ClothBuilder.Body.new(body_mesh, skeleton)
	var slim: Dictionary[String, float] = {}
	var amount: float = BUILD_SLIM.get(sheet.build, 1.0)
	if sheet.is_female():
		amount *= 0.55  # o corpo base feminino já é mais fino
	for bone: String in SLIM_THIN:
		slim[bone] = lerpf(1.0, SLIM_THIN[bone], amount)
	body.slim(slim)
	var face: Dictionary = _shape_face(body, eyes, brows)
	_paint_skin(body, face)
	_dress_clothes(body)
	_dress_gear(body, face)
	_add_marks(body, face)
	var style: Dictionary = CharacterOptions.find(&"hair_style", sheet.hair_style)
	# Com elmo, o cabelo fica escondido debaixo dele.
	if head_gear == null:
		_add_hair_piece(_hair_model(), _hair_model_for(), "Hair", hair, float(style.get("spec", 0.0)))
	if sheet.beard == &"cheia" and not sheet.is_female():
		_add_hair_piece("Hair_Beard", &"masculino", "Beard", hair)


func _dress_clothes(body: ClothBuilder.Body) -> void:
	# Alturas relativas a pélvis e pescoço: servem para os dois corpos base.
	var pel: float = body.rest_pos("pelvis").y
	var neck: float = body.rest_pos("neck_01").y
	var cloth: Dictionary[String, Vector2] = {}
	# Calça de pano grosso: da metade de cima da coxa (já dentro da túnica) até o tornozelo.
	cloth = {"thigh_l": Vector2(0.3, 1), "thigh_r": Vector2(0.3, 1), "calf_l": Vector2(0, 0.8), "calf_r": Vector2(0, 0.8)}
	ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth), 0.012),
			"Pants", material(_outfit("pants")))
	# Botas de couro gastas (por cima da calça).
	cloth = {"foot_l": Vector2(0, 1), "foot_r": Vector2(0, 1), "ball_l": Vector2(0, 1), "ball_r": Vector2(0, 1),
			"calf_l": Vector2(0.62, 1), "calf_r": Vector2(0.62, 1)}
	ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth), 0.024),
			"Boots", material(_outfit("boots"), Palette.SHADOW_TINT, 0.25))
	# Túnica, mangas até o punho, remendos nos cotovelos.
	cloth = {"pelvis": Vector2(0, 1), "spine_01": Vector2(0, 1), "spine_02": Vector2(0, 1), "spine_03": Vector2(0, 1),
			"clavicle_l": Vector2(0, 1), "clavicle_r": Vector2(0, 1),
			"upperarm_l": Vector2(0, 1), "upperarm_r": Vector2(0, 1),
			"lowerarm_l": Vector2(0, 0.82), "lowerarm_r": Vector2(0, 0.82)}
	var patch: Callable = _elbow_patch.bind(body)
	var tunic: Color = _outfit("tunic")
	ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth, Vector2(pel - 0.049, INF)), 0.022, patch),
			"Tunic", material(tunic))
	ClothBuilder.attach(body, ClothBuilder.skirt(body, pel + 0.041, pel - 0.329, 1.38, 0.04, 0.0, 1.0), "TunicHem",
			material(tunic))
	# Quadril e alto da coxa ficam escondidos debaixo da barra da túnica:
	# tirá-los do corpo impede que pele ou calça atravessem a túnica ao andar.
	cloth = {"pelvis": Vector2(0, 1), "thigh_l": Vector2(0, 0.42), "thigh_r": Vector2(0, 0.42)}
	body.hide_under(ClothBuilder.Region.new(cloth, Vector2(-INF, pel + 0.021)))
	# Corda (ou cinto) amarrando a cintura (anel liso, arredondado).
	ClothBuilder.attach(body, ClothBuilder.skirt(body, pel + 0.051, pel + 0.016, 1.0, 0.05, 0.012, 0.0), "Rope",
			material(_outfit("rope"), Palette.SHADOW_TINT, 0.2))
	# Capuz de lã caído nas costas: gola fina atrás do pescoço + saco do capuz.
	cloth = {"spine_03": Vector2(0, 1), "neck_01": Vector2(0, 0.45)}
	var neck_z: float = body.rest_pos("neck_01").z
	var region: ClothBuilder.Region = ClothBuilder.Region.new(cloth, Vector2(neck - 0.07, INF))
	region.z_max = neck_z + 0.02
	var hood: Color = _outfit("hood")
	ClothBuilder.attach(body, ClothBuilder.shell(body, region, 0.035), "HoodCollar", material(hood))
	var back: Vector4 = ClothBuilder.cross_section(body, neck - 0.1, 0.25)
	ClothBuilder.attach(body, ClothBuilder.blob(body, "spine_03", Vector3(0, neck - 0.11, back.w - 0.05),
			Vector3(0.14, 0.12, 0.06), Basis(Vector3.RIGHT, 0.35)), "HoodBack", material(hood))
	# Cobertor enrolado atravessado nas costas, preso com duas tiras.
	var roll_basis: Basis = Basis(Vector3.FORWARD, deg_to_rad(-60.0)) * Basis(Vector3.FORWARD, PI * 0.5)
	var mid: Vector4 = ClothBuilder.cross_section(body, neck - 0.32, 0.25)
	var roll_center: Vector3 = Vector3(0.0, neck - 0.34, mid.w - 0.095)
	ClothBuilder.attach(body, ClothBuilder.blob(body, "spine_02", roll_center,
			Vector3(0.095, 0.27, 0.095), roll_basis), "BlanketRoll", material(_outfit("blanket")))
	for side: float in [-0.6, 0.6]:
		var tie: Vector3 = roll_center + roll_basis * Vector3(0, 0.27 * side, 0)
		ClothBuilder.attach(body, ClothBuilder.blob(body, "spine_02", tie, Vector3(0.105, 0.022, 0.105), roll_basis),
				"BlanketTie", material(_outfit("rope")))


## Armadura por cima da roupa (M4): gambeson acolchoado, elmo e braçadeira.
func _dress_gear(body: ClothBuilder.Body, face: Dictionary) -> void:
	var pel: float = body.rest_pos("pelvis").y
	if body_gear != null:
		var thick: float = 0.045 if body_gear.armor_blunt >= 0.2 else 0.032
		var cloth: Dictionary[String, Vector2] = {"pelvis": Vector2(0, 1), "spine_01": Vector2(0, 1), "spine_02": Vector2(0, 1),
				"spine_03": Vector2(0, 1), "clavicle_l": Vector2(0, 1), "clavicle_r": Vector2(0, 1),
				"upperarm_l": Vector2(0, 1), "upperarm_r": Vector2(0, 1),
				"lowerarm_l": Vector2(0, 0.4), "lowerarm_r": Vector2(0, 0.4)}
		var neck: float = body.rest_pos("neck_01").y
		var mat: ShaderMaterial = material(body_gear.color, Palette.SHADOW_TINT, 0.05)
		# Costuras do acolchoado: faixas verticais mais escuras a cada 5 cm.
		var quilt: Callable = func(p: Vector3, _bone: int) -> Color:
			return Color(0.7, 0.7, 0.7) if fposmod(p.x + 0.4, 0.05) < 0.007 and p.y < neck - 0.04 else Color.WHITE
		ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth, Vector2(pel - 0.03, neck - 0.01)),
				thick, quilt), "Gambeson", mat)
		ClothBuilder.attach(body, ClothBuilder.skirt(body, pel + 0.05, pel - 0.27, 1.32, thick + 0.012, 0.0, 1.0),
				"GambesonHem", mat)
		ClothBuilder.attach(body, ClothBuilder.skirt(body, pel + 0.06, pel + 0.025, 1.0, thick + 0.02, 0.012, 0.0),
				"GambesonBelt", material(body_gear.trim_color, Palette.SHADOW_TINT, 0.25))
	if head_gear != null:
		var eye: Vector3 = face["eye"]
		var helm: Dictionary[String, Vector2] = {"Head": Vector2(0, 1)}
		ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(helm, Vector2(eye.y + 0.032, INF)), 0.03),
				"Helmet", material(head_gear.color, Palette.SHADOW_TINT, 0.5))
		ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(helm,
				Vector2(eye.y + 0.032, eye.y + 0.05)), 0.038), "HelmetRim", material(head_gear.trim_color, Palette.SHADOW_TINT, 0.3))
	if armband.a > 0.0:
		var band: Dictionary[String, Vector2] = {"upperarm_l": Vector2(0.35, 0.6)}
		ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(band), 0.06 if body_gear != null else 0.035),
				"Armband", material(armband))


## Rosto: idade, formato, nariz, boca e orelhas por deformação (só perto da
## cabeça), e olhos/sobrancelhas por escala. Retorna pontos de referência
## (nariz, boca, olhos) para as marcas e a barba por fazer.
func _shape_face(body: ClothBuilder.Body, eyes: MeshInstance3D, brows: MeshInstance3D) -> Dictionary:
	var head_y: float = body.rest_pos("Head").y
	var verts: PackedVector3Array = body.arrays[Mesh.ARRAY_VERTEX]
	var head: int = skeleton.find_bone("Head")
	var nose: Vector3 = Vector3(0.0, head_y + 0.06, -INF)
	var ear_x: float = 0.0
	var ear_y: float = head_y + 0.1
	for v: int in verts.size():
		var p: Vector3 = verts[v]
		if p.y < head_y - 0.02:
			continue
		if absf(p.x) < 0.015 and p.z > nose.z and body.weight_of(v, head) > 0.5:
			nose = p
		if p.y > head_y and p.x > ear_x and body.weight_of(v, head) > 0.5:
			ear_x = p.x
			ear_y = p.y
	var mouth: Vector3 = Vector3(0.0, nose.y - 0.045, nose.z - 0.02)
	var young: float = _youth()
	var jaw_top: float = head_y + 0.1
	var shape: StringName = sheet.face_shape
	var nw: float = sheet.nose_width
	var nl: float = sheet.nose_length
	var mw: float = sheet.mouth_width
	var ear_k: float = sheet.ear_size
	var ear_cx: float = ear_x - 0.02
	body.deform(func(p: Vector3, w: float) -> Vector3:
		if w <= 0.0:
			return p
		var q: Vector3 = p
		# Parte de baixo do rosto (mandíbula e queixo).
		var jaw: float = smoothstep(jaw_top, head_y - 0.02, p.y) * w
		# Jovem: queixo e mandíbula mais estreitos e curtos.
		q.x *= 1.0 - 0.14 * jaw * young
		q.y += (jaw_top - p.y) * 0.1 * jaw * young
		q.z = lerpf(q.z, q.z - 0.008, jaw * young)
		var face: float = (1.0 - smoothstep(nose.y + 0.02, nose.y + 0.06, p.y)) * w
		match shape:
			&"quadrado":
				q.x *= 1.0 + 0.1 * jaw
			&"fino":
				q.x *= 1.0 - 0.07 * face
				q.y -= 0.012 * jaw
			&"redondo":
				var cheek: float = (1.0 - smoothstep(0.0, 0.045, absf(p.y - (nose.y - 0.02)))) * w
				q.x *= 1.0 + 0.07 * cheek
				q.y += 0.008 * jaw
		# Nariz: largura e comprimento perto da ponta.
		if p.z > nose.z - 0.04:
			var fn: float = (1.0 - smoothstep(0.012, 0.042, p.distance_to(nose))) * w
			q.x += p.x * 0.4 * nw * fn
			q.z += 0.012 * nl * fn
			q.y -= 0.004 * nl * fn
		# Boca: largura.
		if p.z > mouth.z - 0.03:
			var fm: float = (1.0 - smoothstep(0.01, 0.036, p.distance_to(mouth))) * w
			q.x += p.x * 0.28 * mw * fm
		# Orelhas: crescem a partir da base.
		var fe: float = smoothstep(ear_cx - 0.006, ear_cx + 0.004, absf(p.x)) \
				* (1.0 - smoothstep(0.03, 0.07, absf(p.y - ear_y))) * w
		if fe > 0.0 and p.z < nose.z - 0.08:
			var c: Vector3 = Vector3(signf(p.x) * ear_cx, ear_y, p.z)
			q += (p - c) * 0.35 * ear_k * fe
		return q)
	var eye_shapes: Dictionary[StringName, Vector2] = {&"amendoado": Vector2(1.0, 0.92), &"redondo": Vector2(1.06, 1.1),
			&"estreito": Vector2(1.02, 0.74), &"grande": Vector2(1.16, 1.16)}
	var es: Vector2 = eye_shapes.get(sheet.eye_shape, Vector2.ONE) * (1.0 + 0.12 * young)
	_scale_parts(eyes, es.x, es.y)
	var brow_shapes: Dictionary[StringName, Vector3] = {&"fina": Vector3(1.0, 0.6, 0.002), &"reta": Vector3(1.0, 0.9, 0.0),
			&"grossa": Vector3(1.06, 1.35, 0.0), &"arqueada": Vector3(1.0, 0.8, 0.005)}
	var bs: Vector3 = brow_shapes.get(sheet.brows, Vector3.ONE)
	_scale_parts(brows, bs.x, bs.y * (1.0 - 0.3 * young), bs.z + 0.004 * young)
	var eye_center: Vector3 = _part_center(eyes, 1)
	return {"nose": nose, "mouth": mouth, "eye": eye_center, "head_y": head_y, "ear_z": nose.z - 0.1}


## Barba por fazer: escurece a pele do queixo, mandíbula e buço com a cor do cabelo.
func _paint_skin(body: ClothBuilder.Body, face: Dictionary) -> void:
	if sheet.beard != &"por_fazer" or sheet.is_female():
		return
	var skin: Color = _skin_color()
	var hair: Color = _hair_color()
	# Cor de vértice multiplica a cor já em espaço linear: a razão tem que ser linear.
	# Ela só escurece; se o cabelo for mais claro que a pele (loiro ou branco em
	# pele escura), a barba vira uma sombra da própria pele puxada para o cabelo.
	var target: Color = hair.lerp(skin, 0.25)
	if target.get_luminance() > skin.get_luminance() * 0.8:
		target = skin.darkened(0.3).lerp(hair, 0.15)
	var tint: Color = _ratio(target, skin)
	var nose: Vector3 = face["nose"]
	var mouth: Vector3 = face["mouth"]
	var head_y: float = face["head_y"]
	var ear_z: float = face["ear_z"]
	body.paint(func(p: Vector3, w: float) -> Color:
		if w <= 0.0:
			return Color.WHITE
		var below_nose: float = 1.0 - smoothstep(nose.y - 0.02, nose.y - 0.008, p.y)
		var lip: float = 1.0 - smoothstep(0.018, 0.03, absf(p.x))
		var jawline: float = 1.0 - smoothstep(mouth.y, mouth.y + 0.02, p.y)
		var mask: float = below_nose * maxf(lip, jawline)
		mask *= smoothstep(head_y - 0.07, head_y - 0.03, p.y) * smoothstep(ear_z, ear_z + 0.04, p.z) * w
		return Color.WHITE.lerp(tint, 0.93 * mask))


## Marcas no rosto: peças lisas e achatadas presas ao osso da cabeça.
func _add_marks(body: ClothBuilder.Body, face: Dictionary) -> void:
	var skin: Color = _skin_color()
	var nose: Vector3 = face["nose"]
	var mouth: Vector3 = face["mouth"]
	var eye: Vector3 = face["eye"]
	for mark: StringName in sheet.marks:
		match mark:
			&"sardas":
				var rng: RandomNumberGenerator = RandomNumberGenerator.new()
				rng.seed = 71
				var freckle: ShaderMaterial = material(skin.darkened(0.16).lerp(Color("#8A5A3C"), 0.2))
				for i: int in 12:
					var x: float = rng.randf_range(-0.05, 0.05)
					var y: float = eye.y - rng.randf_range(0.018, 0.04) + absf(x) * 0.15
					if absf(x) < 0.008:
						x += 0.012 * signf(x + 0.0001)
					_mark(body, Vector2(x, y), Vector3(0.0021, 0.0019, 0.0003), 0.0, freckle, "Freckle%d" % i, 0.0006)
			&"cicatriz_bochecha":
				_mark(body, Vector2(-0.042, nose.y - 0.008), Vector3(0.0035, 0.022, 0.001), 0.5,
						material(skin.lightened(0.16).lerp(Color("#D98C8C"), 0.25)), "ScarCheek")
			&"cicatriz_sobrancelha":
				_mark(body, Vector2(eye.x, eye.y + 0.028), Vector3(0.0026, 0.009, 0.002), -0.25,
						material(skin.lightened(0.1)), "ScarBrow", 0.006)
			&"pinta":
				_mark(body, Vector2(0.03, mouth.y + 0.006), Vector3(0.0045, 0.0045, 0.0015), 0.0,
						material(Color("#3A2620")), "Mole")
			# Marcas de NPC (não aparecem na criação): tapa-olho e cicatriz do olho esquerdo.
			&"tapa_olho":
				var leather: ShaderMaterial = material(Color("#2B1E18"), Palette.SHADOW_TINT, 0.2)
				var ex: float = absf(eye.x)
				_mark(body, Vector2(ex, eye.y), Vector3(0.019, 0.016, 0.005), 0.0, leather, "EyePatch", 0.004)
				_mark(body, Vector2(ex + 0.03, eye.y + 0.022), Vector3(0.0035, 0.026, 0.002), -1.0, leather, "PatchStrap", 0.002)
				_mark(body, Vector2(0.0, eye.y + 0.04), Vector3(0.0035, 0.05, 0.002), 1.35, leather, "PatchBand", 0.002)
			&"cicatriz_olho":
				_mark(body, Vector2(absf(eye.x) + 0.006, eye.y - 0.05), Vector3(0.003, 0.034, 0.001), 0.12,
						material(skin.lightened(0.14).lerp(Color("#D98C8C"), 0.3)), "ScarEye")


func _mark(body: ClothBuilder.Body, at: Vector2, radii: Vector3, tilt: float, mat: Material,
		piece_name: String, lift: float = 0.0015) -> void:
	var hit: Array[Vector3] = body.face_point(at.x, at.y)
	var n: Vector3 = hit[1].normalized()
	var basis: Basis = Basis.looking_at(-n, Vector3.UP) * Basis(Vector3.BACK, tilt)
	ClothBuilder.attach(body, ClothBuilder.blob(body, "Head", hit[0] + n * lift, radii, basis), piece_name, mat)


## Escala cada metade (esquerda/direita) de uma malha da cabeça em volta do
## próprio centro: sx no geral, sy na altura; lift sobe a peça.
func _scale_parts(mi: MeshInstance3D, sx: float, sy: float, lift: float = 0.0) -> void:
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var centers: Array[Vector3] = [_part_center(mi, 0), _part_center(mi, 1)]
	for v: int in verts.size():
		var c: Vector3 = centers[0 if verts[v].x < 0.0 else 1]
		var d: Vector3 = verts[v] - c
		verts[v] = c + Vector3(d.x * sx, d.y * sy, d.z * sx) + Vector3(0, lift, 0)
	arr[Mesh.ARRAY_VERTEX] = verts
	for custom: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arr[custom] = null  # canais extras do glTF que não usamos
	var flags: int = mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	mi.mesh = mesh


## Centro de uma metade da malha (side 0 = x negativo, 1 = x positivo).
static func _part_center(mi: MeshInstance3D, side: int) -> Vector3:
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for p: Vector3 in verts:
		if (p.x < 0.0) == (side == 0):
			sum += p
			count += 1
	return sum / maxi(count, 1)


## Cor de vértice que transforma `base` em `target` (as duas em sRGB).
static func _ratio(target: Color, base: Color) -> Color:
	var t: Color = target.srgb_to_linear()
	var b: Color = base.srgb_to_linear()
	return Color(minf(t.r / maxf(b.r, 0.001), 1.0), minf(t.g / maxf(b.g, 0.001), 1.0), minf(t.b / maxf(b.b, 0.001), 1.0))


## Remendo mais escuro atrás do cotovelo (antebraço começo / braço fim).
func _elbow_patch(p: Vector3, bone: int, body: ClothBuilder.Body) -> Color:
	var name_b: String = skeleton.get_bone_name(bone)
	var elbow_name: String = "lowerarm_l" if name_b.ends_with("_l") else "lowerarm_r"
	if not (name_b.begins_with("upperarm") or name_b.begins_with("lowerarm")):
		return Color.WHITE
	if p.distance_to(body.rest_pos(elbow_name)) < 0.075 and p.z < body.rest_pos(elbow_name).z + 0.01:
		return _ratio(_outfit("patch"), _outfit("tunic"))
	return Color.WHITE


func _hair_model() -> String:
	var opt: Dictionary = CharacterOptions.find(&"hair_style", sheet.hair_style)
	if sheet.is_female() and opt.has("model_f"):
		return opt["model_f"]
	return opt.get("model", "")


func _hair_model_for() -> StringName:
	var opt: Dictionary = CharacterOptions.find(&"hair_style", sheet.hair_style)
	if sheet.is_female() and opt.has("for_f"):
		return opt["for_f"]
	return opt.get("for", &"masculino")


## Cabelo ou barba presos ao osso da cabeça. Peças feitas para o outro corpo
## base andam a diferença entre as cabeças.
func _add_hair_piece(model: String, made_for: StringName, piece_name: String, color: Color,
		spec: float = 0.0) -> void:
	if model.is_empty():
		return
	var head: int = skeleton.find_bone("Head")
	var att: BoneAttachment3D = skeleton.get_node_or_null(^"HeadAttachment")
	if att == null:
		att = BoneAttachment3D.new()
		att.name = "HeadAttachment"
		att.bone_name = "Head"
		skeleton.add_child(att)
	var root: Node3D = (load(HAIR_DIR % model) as PackedScene).instantiate()
	root.name = piece_name
	var own_head: Vector3 = skeleton.get_bone_global_rest(head).origin
	var shift: Transform3D = Transform3D(Basis.IDENTITY, own_head - MODEL_HEAD[made_for])
	# O cabelo foi modelado na origem do personagem: desfaz a pose do osso da cabeça.
	root.transform = skeleton.get_bone_global_rest(head).affine_inverse() * shift
	att.add_child(root)
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = material(color, Palette.SHADOW_TINT, spec)


func _set_proportions() -> void:
	# Cabeça e mãos um pouco maiores (guia de arte). Nenhuma animação mexe na escala.
	skeleton.set_bone_pose_scale(skeleton.find_bone("Head"), Vector3.ONE * HEAD_SCALE)
	for hand: String in ["hand_l", "hand_r"]:
		skeleton.set_bone_pose_scale(skeleton.find_bone(hand), Vector3.ONE * HAND_SCALE)


# ---------------------------------------------------------------- animação

## Biblioteca de animações adaptada a um corpo (lida uma vez por corpo).
## Tira posição e escala de todos os ossos (ficam as proporções do nosso corpo),
## menos a posição da pélvis, ajustada à altura do quadril.
func _build_library(key: StringName) -> AnimationLibrary:
	if _libraries.has(key):
		return _libraries[key]
	var src: Node = (load(ANIM_PATH) as PackedScene).instantiate()
	var player: AnimationPlayer = src.find_child("AnimationPlayer", true, false)
	var their_skel: Skeleton3D = src.find_child("Skeleton3D", true, false)
	var ours: float = skeleton.get_bone_rest(skeleton.find_bone("pelvis")).origin.length()
	var theirs: float = their_skel.get_bone_rest(their_skel.find_bone("pelvis")).origin.length()
	var ratio: float = ours / maxf(theirs, 0.001)
	var lib: AnimationLibrary = AnimationLibrary.new()
	for anim_name: String in LOOPING + ONE_SHOT:
		var anim: Animation = player.get_animation(anim_name).duplicate(true)
		for t: int in range(anim.get_track_count() - 1, -1, -1):
			var path: String = str(anim.track_get_path(t))
			var kind: Animation.TrackType = anim.track_get_type(t)
			if kind == Animation.TYPE_SCALE_3D:
				anim.remove_track(t)
			elif kind == Animation.TYPE_POSITION_3D:
				if not path.ends_with(":pelvis"):
					anim.remove_track(t)
					continue
				for k: int in anim.track_get_key_count(t):
					anim.track_set_key_value(t, k, (anim.track_get_key_value(t, k) as Vector3) * ratio)
		anim.loop_mode = Animation.LOOP_LINEAR if anim_name in LOOPING else Animation.LOOP_NONE
		lib.add_animation(anim_name, anim)
	src.free()
	_libraries[key] = lib
	return lib


func _setup_animation(body_root: Node3D, key: StringName) -> void:
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	body_root.add_child(player)
	player.add_animation_library(&"", _build_library(key))

	var loco: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = SPRINT_NATIVE
	loco.sync = true
	loco.add_blend_point(_clip("Idle"), IDLE_NATIVE, -1, &"Idle")
	loco.add_blend_point(_clip("Walk"), WALK_NATIVE, -1, &"Walk")
	loco.add_blend_point(_clip("Jog_Fwd"), JOG_NATIVE, -1, &"Jog_Fwd")
	loco.add_blend_point(_clip("Sprint"), SPRINT_NATIVE, -1, &"Sprint")
	var crouch: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	crouch.min_space = 0.0
	crouch.max_space = CROUCH_NATIVE
	crouch.add_blend_point(_clip("Crouch_Idle"), 0.0, -1, &"Crouch_Idle")
	crouch.add_blend_point(_clip("Crouch_Fwd"), CROUCH_NATIVE, -1, &"Crouch_Fwd")

	var tree_root: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	tree_root.add_node(&"loco", loco)
	tree_root.add_node(&"crouch", crouch)
	tree_root.add_node(&"crouch_mix", AnimationNodeBlend2.new())
	tree_root.add_node(&"air", _clip("Jump"))
	tree_root.add_node(&"air_seek", AnimationNodeTimeSeek.new())
	tree_root.add_node(&"air_mix", AnimationNodeBlend2.new())
	tree_root.add_node(&"speed", AnimationNodeTimeScale.new())
	# M7: sentado na sela, segurando as rédeas (Driving tem as mãos para frente).
	tree_root.add_node(&"ride", _clip("Driving"))
	tree_root.add_node(&"ride_mix", AnimationNodeBlend2.new())
	# Combate: guarda (Sword_Idle) só no tronco, reação a golpe e queda.
	var stance_mix: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	stance_mix.filter_enabled = true
	for path: NodePath in _upper_body_paths(player):
		stance_mix.set_filter_path(path, true)
	tree_root.add_node(&"stance_mix", stance_mix)
	tree_root.add_node(&"stance", _clip("Sword_Idle"))
	# M9: arqueiro mirando (braços esticados para a frente, só nos braços).
	var aim_mix: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	aim_mix.filter_enabled = true
	for path: NodePath in _upper_body_paths(player):
		aim_mix.set_filter_path(path, true)
	tree_root.add_node(&"aim_mix", aim_mix)
	tree_root.add_node(&"aim", _clip("Pistol_Aim_Neutral"))
	var hit: AnimationNodeOneShot = AnimationNodeOneShot.new()
	hit.fadein_time = 0.05
	hit.fadeout_time = 0.15
	tree_root.add_node(&"hit", hit)
	tree_root.add_node(&"hit_clip", _clip("Hit_Chest"))
	tree_root.add_node(&"down", _clip("Death01"))
	tree_root.add_node(&"down_seek", AnimationNodeTimeSeek.new())
	tree_root.add_node(&"down_mix", AnimationNodeBlend2.new())
	tree_root.connect_node(&"crouch_mix", 0, &"loco")
	tree_root.connect_node(&"crouch_mix", 1, &"crouch")
	tree_root.connect_node(&"air_mix", 0, &"crouch_mix")
	tree_root.connect_node(&"air_seek", 0, &"air")
	tree_root.connect_node(&"air_mix", 1, &"air_seek")
	tree_root.connect_node(&"ride_mix", 0, &"air_mix")
	tree_root.connect_node(&"ride_mix", 1, &"ride")
	tree_root.connect_node(&"stance_mix", 0, &"ride_mix")
	tree_root.connect_node(&"stance_mix", 1, &"stance")
	tree_root.connect_node(&"aim_mix", 0, &"stance_mix")
	tree_root.connect_node(&"aim_mix", 1, &"aim")
	tree_root.connect_node(&"hit", 0, &"aim_mix")
	tree_root.connect_node(&"hit", 1, &"hit_clip")
	tree_root.connect_node(&"down_seek", 0, &"down")
	tree_root.connect_node(&"down_mix", 0, &"hit")
	tree_root.connect_node(&"down_mix", 1, &"down_seek")
	tree_root.connect_node(&"speed", 0, &"down_mix")
	tree_root.connect_node(&"output", 0, &"speed")

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	body_root.add_child(anim_tree)
	anim_tree.tree_root = tree_root
	anim_tree.anim_player = anim_tree.get_path_to(player)
	anim_tree.active = true
	_ride_pose = RidePose.new()
	_ride_pose.name = "RidePose"
	_ride_pose.model = self
	skeleton.add_child(_ride_pose)
	_stand_pelvis_y = -1.0
	animate(0.0, 0.0, true)


## Trilhas dos ossos dos braços (STANCE_ROOTS e filhos), no formato das animações.
func _upper_body_paths(player: AnimationPlayer) -> Array[NodePath]:
	var out: Array[NodePath] = []
	var anim: Animation = player.get_animation(&"Sword_Idle")
	var roots: Array[int] = []
	for r: String in STANCE_ROOTS:
		roots.append(skeleton.find_bone(r))
	for t: int in anim.get_track_count():
		var path: String = str(anim.track_get_path(t))
		var bone: int = skeleton.find_bone(path.get_slice(":", 1))
		var b: int = bone
		while b >= 0 and not roots.has(b):
			b = skeleton.get_bone_parent(b)
		if bone >= 0 and b >= 0:
			out.append(NodePath(path))
	return out


func _clip(anim_name: String) -> AnimationNodeAnimation:
	var node: AnimationNodeAnimation = AnimationNodeAnimation.new()
	node.animation = anim_name
	return node


## Liga a pose de combate: arma na mão, braço por IK, tronco que gira.
func enable_combat(fighter: Fighter) -> CombatPoser:
	var poser: CombatPoser = CombatPoser.new()
	add_child(poser)
	poser.setup(self, fighter)
	return poser


## Quanto da guarda de combate vale no tronco (0..1).
func set_stance(amount: float) -> void:
	_stance = clampf(amount, 0.0, 1.0)


## M9: arco armado (braços para a frente) ou não.
func set_aim(on: bool) -> void:
	_aim_target = 1.0 if on else 0.0


## M9 (LOD): a animação passa a andar só quando chamam advance_animation().
func set_manual_animation(on: bool) -> void:
	if anim_tree != null:
		anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if on \
				else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func advance_animation(dt: float) -> void:
	if anim_tree != null:
		anim_tree.advance(dt)


## M9 (LOD): sombra de verdade (perto) ou nenhuma (longe; fica a sombra redonda).
func set_real_shadow(on: bool) -> void:
	var mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = mode


## Tranco de golpe recebido.
func play_hit() -> void:
	if anim_tree != null:
		anim_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Cair (fim da luta) ou levantar.
func set_down(value: bool) -> void:
	var target: float = 1.0 if value else 0.0
	if value and _down_target < 0.5 and anim_tree != null:
		anim_tree.set(&"parameters/down_seek/seek_request", 0.0)
	_down_target = target
	if not value:
		_down_amount = 0.0


## M7: monta ou desce do cavalo.
func set_riding(value: bool) -> void:
	riding = value
	if not value:
		position = Vector3.ZERO


## Quadril no espaço do modelo (pose de agora).
func pelvis_local() -> Vector3:
	if skeleton == null:
		return Vector3(0, 0.95, 0)
	var id: int = skeleton.find_bone("pelvis")
	return to_local(skeleton.global_transform * skeleton.get_bone_global_pose(id).origin)


## Quanto o quadril está abaixo do quadril em pé (sentado: negativo).
func pelvis_drop() -> float:
	if skeleton == null:
		return 0.0
	if _stand_pelvis_y < 0.0:
		var id: int = skeleton.find_bone("pelvis")
		_stand_pelvis_y = to_local(skeleton.global_transform * skeleton.get_bone_global_rest(id).origin).y
	return pelvis_local().y - _stand_pelvis_y


func set_crouch(value: bool) -> void:
	_crouch_target = 1.0 if value else 0.0


## speed: velocidade no chão (m/s); grounded: pisando no chão.
func animate(delta: float, speed: float, grounded: bool) -> void:
	if anim_tree == null:
		return
	_crouch_amount = move_toward(_crouch_amount, _crouch_target, delta * 6.0)
	_air_amount = move_toward(_air_amount, 0.0 if grounded else 1.0, delta * 8.0)
	# Cada pulo começa o clipe do zero (ele não repete sozinho).
	if _was_grounded and not grounded:
		anim_tree.set(&"parameters/air_seek/seek_request", 0.0)
	_was_grounded = grounded
	anim_tree.set(&"parameters/loco/blend_position", clampf(speed, 0.0, SPRINT_NATIVE))
	anim_tree.set(&"parameters/crouch/blend_position", clampf(speed, 0.0, CROUCH_NATIVE))
	anim_tree.set(&"parameters/crouch_mix/blend_amount", _crouch_amount)
	anim_tree.set(&"parameters/air_mix/blend_amount", _air_amount)
	anim_tree.set(&"parameters/stance_mix/blend_amount", _stance)
	_aim = move_toward(_aim, _aim_target, delta * 4.0) if delta > 0.0 else _aim_target
	anim_tree.set(&"parameters/aim_mix/blend_amount", _aim)
	_ride_amount = move_toward(_ride_amount, 1.0 if riding else 0.0, delta * 5.0) if delta > 0.0 else (1.0 if riding else 0.0)
	anim_tree.set(&"parameters/ride_mix/blend_amount", _ride_amount)
	if _ride_pose != null:
		_ride_pose.amount = _ride_amount
	_down_amount = move_toward(_down_amount, _down_target, delta * 6.0)
	anim_tree.set(&"parameters/down_mix/blend_amount", _down_amount)
	# Agachado anda mais rápido que a animação: acelera para o pé não escorregar.
	var crouch_scale: float = clampf(speed / CROUCH_NATIVE, 1.0, 2.2)
	anim_tree.set(&"parameters/speed/scale", lerpf(1.0, crouch_scale, _crouch_amount))
