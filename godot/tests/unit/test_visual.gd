extends TestCase
## Testes da melhoria visual: Murilo (corpo base + roupas + animações),
## cenário com grama/flores e contorno em tela.

const PLAYER: String = "res://scenes/player/player.tscn"
const STAGE: String = "res://scenes/world/village_stage.tscn"

var _nodes: Array[Node] = []


func after_each() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	await tree.process_frame


func _spawn(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(node)
	_nodes.append(node)
	return node


func test_murilo_is_dressed() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var model: PlayerModel = player.get_node(^"Model")
	check(model.skeleton != null, "esqueleto do corpo base não carregou")
	for piece: String in ["Tunic", "TunicHem", "Pants", "Boots", "Rope", "HoodCollar", "HoodBack", "BlanketRoll"]:
		var mi: MeshInstance3D = model.skeleton.get_node_or_null(piece)
		check(mi != null, "faltando peça de roupa: %s" % piece)
		if mi != null:
			check(mi.mesh.get_surface_count() > 0, "peça vazia: %s" % piece)
			check(mi.skin == (model.skeleton.get_node(^"SuperHero_Male") as MeshInstance3D).skin,
					"peça %s deveria usar a pele do corpo" % piece)
	check(model.skeleton.get_node_or_null(^"HeadAttachment/Hair") != null, "faltando cabelo")


func test_head_and_hands_are_bigger() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var skel: Skeleton3D = (player.get_node(^"Model") as PlayerModel).skeleton
	check(is_equal_approx(skel.get_bone_pose_scale(skel.find_bone("Head")).x, PlayerModel.HEAD_SCALE), "cabeça maior")
	check(is_equal_approx(skel.get_bone_pose_scale(skel.find_bone("hand_l")).x, PlayerModel.HAND_SCALE), "mão maior")


func test_animations_follow_speed() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var model: PlayerModel = player.get_node(^"Model")
	check(model.anim_tree.active, "AnimationTree deveria estar ativa")
	var player_anim: AnimationPlayer = model.get_node(^"Body/AnimationPlayer")
	for anim: String in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Jump"]:
		check(player_anim.has_animation(anim), "faltando animação %s" % anim)
	model.animate(0.016, Player.WALK_SPEED, true)
	check(is_equal_approx(model.anim_tree.get(&"parameters/loco/blend_position"), Player.WALK_SPEED), "blend de andar")
	model.set_crouch(true)
	for i: int in 30:
		model.animate(0.016, Player.CROUCH_SPEED, true)
	check(is_equal_approx(model.anim_tree.get(&"parameters/crouch_mix/blend_amount"), 1.0), "agachado deveria ir a 1")
	check(model.anim_tree.get(&"parameters/speed/scale") > 1.0, "agachado andando acelera a animação")


func test_jump_clip_restarts_on_takeoff() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var model: PlayerModel = player.get_node(^"Model")
	model.animate(0.016, 0.0, true)
	model.animate(0.016, 0.0, false)
	check(is_equal_approx(model.anim_tree.get(&"parameters/air_seek/seek_request"), 0.0),
			"ao sair do chão o pulo deveria voltar ao começo")


func test_animation_keeps_body_proportions() -> void:
	# Só a pélvis pode ter trilha de posição; nenhuma trilha de escala.
	var player: Player = _spawn(PLAYER) as Player
	var anim_player: AnimationPlayer = player.get_node(^"Model/Body/AnimationPlayer")
	var walk: Animation = anim_player.get_animation(&"Walk")
	for t: int in walk.get_track_count():
		var kind: Animation.TrackType = walk.track_get_type(t)
		check(kind != Animation.TYPE_SCALE_3D, "trilha de escala sobrou")
		if kind == Animation.TYPE_POSITION_3D:
			check(str(walk.track_get_path(t)).ends_with(":pelvis"), "posição fora da pélvis: %s" % walk.track_get_path(t))


func test_stage_has_grass_and_painted_road() -> void:
	var stage: Node = _spawn(STAGE)
	var blades: MultiMeshInstance3D = stage.get_node(^"Grass/Blades")
	check(blades.multimesh.instance_count > 1000, "pouca grama: %d" % blades.multimesh.instance_count)
	check(stage.get_node_or_null(^"Grass/Flowers") != null, "faltando flores")
	var ground: MeshInstance3D = stage.get_node(^"Ground/GroundMesh")
	check((ground.material_override as ShaderMaterial).shader.resource_path.ends_with("ground.gdshader"),
			"chão deveria usar o shader com a estrada pintada")
