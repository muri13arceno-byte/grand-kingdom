class_name PlayerModel
extends Node3D
## Murilo Corvaz, o protagonista padrão (ficha em docs/lore/ficha-murilo-corvaz.md).
## Corpo base e animações CC0 da Quaternius (docs/LICENCAS.md); o visual é do jogo:
## roupas geradas por código (ClothBuilder), cores lisas com luz toon,
## cabeça e mãos um pouco maiores (docs/ARTE.md).
## O modelo olha para +Z local (o Player gira este nó).

const BODY_SCENE: PackedScene = preload("res://assets/characters/base/Superhero_Male_FullBody.gltf")
const HAIR_SCENE: PackedScene = preload("res://assets/characters/base/Hair_SimpleParted.gltf")
const ANIM_PATH: String = "res://assets/animations/UAL1_Standard.glb"
const CHAR_SHADER: Shader = preload("res://shaders/character.gdshader")

## Velocidade (m/s) em que cada animação de locomoção não escorrega o pé.
const IDLE_NATIVE: float = 0.0
const WALK_NATIVE: float = 0.975
const JOG_NATIVE: float = 5.36
const SPRINT_NATIVE: float = 8.25
const CROUCH_NATIVE: float = 0.75

const LOOPING: Array[String] = ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd"]
const ONE_SHOT: Array[String] = ["Jump"]

const HEAD_SCALE: float = 1.16
const HAND_SCALE: float = 1.12

static var _library: AnimationLibrary

var skeleton: Skeleton3D
var anim_tree: AnimationTree

var _crouch_amount: float = 0.0
var _crouch_target: float = 0.0
var _air_amount: float = 0.0
var _was_grounded: bool = true


func _ready() -> void:
	var body_root: Node3D = BODY_SCENE.instantiate()
	body_root.name = "Body"
	add_child(body_root)
	skeleton = body_root.get_node(^"Armature/Skeleton3D")
	var body_mesh: MeshInstance3D = skeleton.get_node(^"SuperHero_Male")
	_dress(body_mesh)
	_add_hair()
	_set_proportions()
	_setup_animation(body_root)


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


func _dress(body_mesh: MeshInstance3D) -> void:
	# Pele lisa (sem textura: rosto limpo), sombra quente em vez de lilás.
	body_mesh.material_override = material(Palette.SKIN, Palette.SKIN_SHADOW)
	var eyes: MeshInstance3D = skeleton.get_node(^"Eyes")
	var eye_tex: Texture2D = (eyes.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
	var eye_mat: ShaderMaterial = material(Color.WHITE, Palette.SKIN_SHADOW, 1.6, eye_tex)
	eye_mat.set_shader_parameter(&"spec_gloss", 160.0)
	eyes.material_override = eye_mat
	var brows: MeshInstance3D = skeleton.get_node(^"Eyebrows")
	brows.material_override = material(Palette.BROWS)

	var body: ClothBuilder.Body = ClothBuilder.Body.new(body_mesh, skeleton)
	# O corpo base é de herói musculoso; Murilo tem 16 anos e é magro de fome.
	body.slim({"spine_01": 0.84, "spine_02": 0.8, "spine_03": 0.8, "pelvis": 0.9, "neck_01": 0.85,
			"clavicle_l": 0.75, "clavicle_r": 0.75, "upperarm_l": 0.72, "upperarm_r": 0.72,
			"lowerarm_l": 0.8, "lowerarm_r": 0.8, "thigh_l": 0.84, "thigh_r": 0.84,
			"calf_l": 0.86, "calf_r": 0.86})
	_youthen_face(body, eyes, brows)
	var cloth: Dictionary[String, Vector2] = {}
	# Calça de pano grosso: da metade de cima da coxa (já dentro da túnica) até o tornozelo.
	cloth = {"thigh_l": Vector2(0.3, 1), "thigh_r": Vector2(0.3, 1), "calf_l": Vector2(0, 0.8), "calf_r": Vector2(0, 0.8)}
	ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth), 0.012),
			"Pants", material(Palette.PANTS))
	# Botas de couro gastas (por cima da calça).
	cloth = {"foot_l": Vector2(0, 1), "foot_r": Vector2(0, 1), "ball_l": Vector2(0, 1), "ball_r": Vector2(0, 1),
			"calf_l": Vector2(0.62, 1), "calf_r": Vector2(0.62, 1)}
	ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth), 0.024),
			"Boots", material(Palette.BOOTS, Palette.SHADOW_TINT, 0.25))
	# Túnica de lã crua marrom, mangas até o punho, remendos nos cotovelos.
	cloth = {"pelvis": Vector2(0, 1), "spine_01": Vector2(0, 1), "spine_02": Vector2(0, 1), "spine_03": Vector2(0, 1),
			"clavicle_l": Vector2(0, 1), "clavicle_r": Vector2(0, 1),
			"upperarm_l": Vector2(0, 1), "upperarm_r": Vector2(0, 1),
			"lowerarm_l": Vector2(0, 0.82), "lowerarm_r": Vector2(0, 0.82)}
	var patch: Callable = _elbow_patch.bind(body)
	ClothBuilder.attach(body, ClothBuilder.shell(body, ClothBuilder.Region.new(cloth, Vector2(0.9, INF)), 0.022, patch),
			"Tunic", material(Palette.TUNIC))
	ClothBuilder.attach(body, ClothBuilder.skirt(body, 0.99, 0.62, 1.38, 0.04, 0.0, 1.0), "TunicHem", material(Palette.TUNIC))
	# Quadril e alto da coxa ficam escondidos debaixo da barra da túnica:
	# tirá-los do corpo impede que pele ou calça atravessem a túnica ao andar.
	cloth = {"pelvis": Vector2(0, 1), "thigh_l": Vector2(0, 0.42), "thigh_r": Vector2(0, 0.42)}
	body.hide_under(ClothBuilder.Region.new(cloth, Vector2(-INF, 0.97)))
	# Corda amarrando a cintura (anel liso, arredondado).
	ClothBuilder.attach(body, ClothBuilder.skirt(body, 1.0, 0.965, 1.0, 0.05, 0.012, 0.0), "Rope",
			material(Palette.ROPE, Palette.SHADOW_TINT, 0.2))
	# Capuz de lã cinza caído nas costas: gola fina atrás do pescoço + saco do capuz.
	cloth = {"spine_03": Vector2(0, 1), "neck_01": Vector2(0, 0.45)}
	var neck_z: float = body.rest_pos("neck_01").z
	var region: ClothBuilder.Region = ClothBuilder.Region.new(cloth, Vector2(1.45, INF))
	region.z_max = neck_z + 0.02
	ClothBuilder.attach(body, ClothBuilder.shell(body, region, 0.035), "HoodCollar", material(Palette.HOOD))
	var back: Vector4 = ClothBuilder.cross_section(body, 1.42, 0.25)
	ClothBuilder.attach(body, ClothBuilder.blob(body, "spine_03", Vector3(0, 1.41, back.w - 0.05),
			Vector3(0.14, 0.12, 0.06), Basis(Vector3.RIGHT, 0.35)), "HoodBack", material(Palette.HOOD))
	# Cobertor enrolado atravessado nas costas, preso com duas tiras.
	var roll_basis: Basis = Basis(Vector3.FORWARD, deg_to_rad(-60.0)) * Basis(Vector3.FORWARD, PI * 0.5)
	var mid: Vector4 = ClothBuilder.cross_section(body, 1.2, 0.25)
	var roll_center: Vector3 = Vector3(0.0, 1.18, mid.w - 0.095)
	ClothBuilder.attach(body, ClothBuilder.blob(body, "spine_02", roll_center,
			Vector3(0.095, 0.27, 0.095), roll_basis), "BlanketRoll", material(Palette.BLANKET))
	for side: float in [-0.6, 0.6]:
		var tie: Vector3 = roll_center + roll_basis * Vector3(0, 0.27 * side, 0)
		ClothBuilder.attach(body, ClothBuilder.blob(body, "spine_02", tie, Vector3(0.105, 0.022, 0.105), roll_basis),
				"BlanketTie", material(Palette.ROPE))


## Rosto mais jovem (16 anos): queixo e mandíbula mais estreitos e curtos,
## olhos um pouco maiores e sobrancelhas mais finas. Mexe só perto da cabeça.
func _youthen_face(body: ClothBuilder.Body, eyes: MeshInstance3D, brows: MeshInstance3D) -> void:
	var head_y: float = body.rest_pos("Head").y
	var mouth_y: float = head_y + 0.07
	body.deform(func(p: Vector3, w: float) -> Vector3:
		if w <= 0.0:
			return p
		var jaw: float = smoothstep(mouth_y + 0.03, head_y - 0.02, p.y) * w
		var q: Vector3 = p
		q.x *= 1.0 - 0.14 * jaw
		q.y += (mouth_y + 0.03 - p.y) * 0.1 * jaw
		q.z = lerpf(p.z, p.z - 0.008, jaw)
		return q)
	_scale_parts(eyes, 1.12, 1.12)
	_scale_parts(brows, 1.0, 0.65, 0.004)


## Escala cada metade (esquerda/direita) de uma malha da cabeça em volta do
## próprio centro: sx no geral, sy na altura; lift sobe a peça.
func _scale_parts(mi: MeshInstance3D, sx: float, sy: float, lift: float = 0.0) -> void:
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var centers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var counts: Array[int] = [0, 0]
	for p: Vector3 in verts:
		var side: int = 0 if p.x < 0.0 else 1
		centers[side] += p
		counts[side] += 1
	for side: int in 2:
		centers[side] /= maxi(counts[side], 1)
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


## Remendo mais escuro atrás do cotovelo (antebraço começo / braço fim).
func _elbow_patch(p: Vector3, bone: int, body: ClothBuilder.Body) -> Color:
	var name_b: String = skeleton.get_bone_name(bone)
	var elbow_name: String = "lowerarm_l" if name_b.ends_with("_l") else "lowerarm_r"
	if not (name_b.begins_with("upperarm") or name_b.begins_with("lowerarm")):
		return Color.WHITE
	if p.distance_to(body.rest_pos(elbow_name)) < 0.075 and p.z < body.rest_pos(elbow_name).z + 0.01:
		return Palette.TUNIC_PATCH / Palette.TUNIC
	return Color.WHITE


func _add_hair() -> void:
	var head: int = skeleton.find_bone("Head")
	var att: BoneAttachment3D = BoneAttachment3D.new()
	att.name = "HeadAttachment"
	att.bone_name = "Head"
	skeleton.add_child(att)
	var hair_root: Node3D = HAIR_SCENE.instantiate()
	hair_root.name = "Hair"
	# O cabelo foi modelado na origem do personagem: desfaz a pose do osso da cabeça.
	hair_root.transform = skeleton.get_bone_global_rest(head).affine_inverse()
	att.add_child(hair_root)
	for mi: Node in hair_root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = material(Palette.HAIR_BLACK, Palette.SHADOW_TINT, 0.12)


func _set_proportions() -> void:
	# Cabeça e mãos um pouco maiores (guia de arte). Nenhuma animação mexe na escala.
	skeleton.set_bone_pose_scale(skeleton.find_bone("Head"), Vector3.ONE * HEAD_SCALE)
	for hand: String in ["hand_l", "hand_r"]:
		skeleton.set_bone_pose_scale(skeleton.find_bone(hand), Vector3.ONE * HAND_SCALE)


# ---------------------------------------------------------------- animação

## Biblioteca de animações adaptada a este corpo (lida uma vez só).
## Tira posição e escala de todos os ossos (ficam as proporções do nosso corpo),
## menos a posição da pélvis, ajustada à altura do quadril.
func _build_library() -> AnimationLibrary:
	if _library != null:
		return _library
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
	_library = lib
	return lib


func _setup_animation(body_root: Node3D) -> void:
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	body_root.add_child(player)
	player.add_animation_library(&"", _build_library())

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
	tree_root.connect_node(&"crouch_mix", 0, &"loco")
	tree_root.connect_node(&"crouch_mix", 1, &"crouch")
	tree_root.connect_node(&"air_mix", 0, &"crouch_mix")
	tree_root.connect_node(&"air_seek", 0, &"air")
	tree_root.connect_node(&"air_mix", 1, &"air_seek")
	tree_root.connect_node(&"speed", 0, &"air_mix")
	tree_root.connect_node(&"output", 0, &"speed")

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	body_root.add_child(anim_tree)
	anim_tree.tree_root = tree_root
	anim_tree.anim_player = anim_tree.get_path_to(player)
	anim_tree.active = true
	animate(0.0, 0.0, true)


func _clip(anim_name: String) -> AnimationNodeAnimation:
	var node: AnimationNodeAnimation = AnimationNodeAnimation.new()
	node.animation = anim_name
	return node


func set_crouch(value: bool) -> void:
	_crouch_target = 1.0 if value else 0.0


## speed: velocidade no chão (m/s); grounded: pisando no chão.
func animate(delta: float, speed: float, grounded: bool) -> void:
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
	# Agachado anda mais rápido que a animação: acelera para o pé não escorregar.
	var crouch_scale: float = clampf(speed / CROUCH_NATIVE, 1.0, 2.2)
	anim_tree.set(&"parameters/speed/scale", lerpf(1.0, crouch_scale, _crouch_amount))
