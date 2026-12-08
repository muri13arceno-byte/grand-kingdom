extends TestCase
## Testes do M1: shader toon, cenário de estilo, jogador e câmera.

const STAGE: String = "res://scenes/world/village_stage.tscn"
const PLAYER: String = "res://scenes/player/player.tscn"

var _nodes: Array[Node] = []


func after_each() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	await tree.process_frame


func _spawn(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(node)
	_nodes.append(node)
	return node


func _floor() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(200, 2, 200)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -1.0
	tree.root.add_child(body)
	_nodes.append(body)


func test_toon_material_is_cached() -> void:
	var a: ShaderMaterial = Toon.material(Palette.PLASTER)
	var b: ShaderMaterial = Toon.material(Palette.PLASTER)
	check(a == b, "material da mesma cor deveria ser reaproveitado")
	check(a.shader != null, "shader toon não carregou")
	check(a.next_pass == null, "contorno agora é pós-processo, não next_pass")
	check(Toon.material(Palette.PLASTER, 0.6) != a, "brilho diferente deveria gerar outro material")


func test_camera_has_screen_outline() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var line: Node = player.get_node_or_null(^"CameraRig/Pitch/SpringArm3D/Camera3D/ScreenOutline")
	check(line is ScreenOutline, "câmera deveria ter o contorno em tela")
	await tree.process_frame
	check((line as MeshInstance3D).material_override is ShaderMaterial, "contorno sem material")


func test_stage_has_village_field_and_castle() -> void:
	var stage: Node = _spawn(STAGE)
	check_eq(tree.get_nodes_in_group(&"house").size(), 3, "casas:")
	for child: String in ["Road", "Field", "Field/Wheat", "Castle", "Hills", "Trees", "Bounds"]:
		check(stage.get_node_or_null(child) != null, "faltando nó %s" % child)
	var env: WorldEnvironment = stage.get_node(^"WorldEnvironment")
	check(env.environment.fog_enabled, "névoa de distância deveria estar ligada")


func test_player_speeds() -> void:
	check_eq(Player.target_speed(false, false), Player.WALK_SPEED, "andar:")
	check_eq(Player.target_speed(true, false), Player.RUN_SPEED, "correr:")
	check_eq(Player.target_speed(true, true), Player.CROUCH_SPEED, "agachado:")
	check(Player.RUN_SPEED > Player.WALK_SPEED, "correr deve ser mais rápido que andar")


func test_input_is_relative_to_camera() -> void:
	var fwd: Vector3 = Player.input_to_world(Vector2(0, -1), 0.0)
	check(fwd.is_equal_approx(Vector3(0, 0, -1)), "frente com câmera em 0 deveria ser -Z, veio %s" % fwd)
	var turned: Vector3 = Player.input_to_world(Vector2(0, -1), PI * 0.5)
	check(turned.is_equal_approx(Vector3(-1, 0, 0)), "câmera girada 90° deveria mandar para -X, veio %s" % turned)
	var diag: Vector3 = Player.input_to_world(Vector2(1, -1), 0.0)
	check(is_equal_approx(diag.length(), 1.0), "diagonal não pode ser mais rápida")


func test_player_lands_and_walks_forward() -> void:
	_floor()
	var player: Player = _spawn(PLAYER) as Player
	player.global_position = Vector3(0, 0.5, 0)
	for i: int in 30:
		await tree.physics_frame
	check(player.is_on_floor(), "jogador deveria estar no chão")
	Input.action_press(&"move_forward")
	for i: int in 30:
		await tree.physics_frame
	check(player.global_position.z < -0.5, "jogador deveria andar para -Z, z=%.2f" % player.global_position.z)


func test_crouch_changes_capsule() -> void:
	_floor()
	var player: Player = _spawn(PLAYER) as Player
	await tree.physics_frame
	player.set_crouching(true)
	var capsule: CapsuleShape3D = (player.get_node(^"CollisionShape3D") as CollisionShape3D).shape
	check(is_equal_approx(capsule.height, Player.CROUCH_HEIGHT), "altura agachado: %.2f" % capsule.height)
	player.set_crouching(false)
	check(is_equal_approx(capsule.height, Player.STAND_HEIGHT), "altura em pé: %.2f" % capsule.height)


func test_camera_toggle_and_pitch_limit() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var rig: CameraRig = player.get_camera_rig()
	var start: CameraRig.Mode = rig.mode
	rig.toggle_mode()
	check(rig.mode != start, "V deveria trocar o modo da câmera")
	rig.toggle_mode()
	check_eq(rig.mode, start, "dois toques voltam ao modo inicial:")
	rig.rotate_view(0.0, -10.0)
	check_eq(rig.pitch, CameraRig.PITCH_MIN, "pitch mínimo:")
	rig.rotate_view(0.0, 10.0)
	check_eq(rig.pitch, CameraRig.PITCH_MAX, "pitch máximo:")


func test_camera_spring_arm_collides_with_world_only() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var arm: SpringArm3D = player.get_node(^"CameraRig/Pitch/SpringArm3D")
	check(arm.collision_mask & 1 != 0, "câmera deveria colidir com o mundo (camada 1)")
	check(arm.collision_mask & player.collision_layer == 0, "câmera não pode colidir com o próprio jogador")


func test_shoulder_offset_stops_at_wall() -> void:
	var player: Player = _spawn(PLAYER) as Player
	var rig: CameraRig = player.get_camera_rig()
	# Parede logo à direita do jogador (o ombro fica à direita).
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.2, 6, 6)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.45, 2, 0)
	tree.root.add_child(wall)
	_nodes.append(wall)
	await tree.physics_frame
	await tree.physics_frame
	var side: float = rig.call("_safe_side", 0.55, 0.15)
	check(side < 0.2, "ombro deveria encolher perto da parede, veio %.2f" % side)
	wall.position = Vector3(5, 2, 0)
	await tree.physics_frame
	await tree.physics_frame
	check(is_equal_approx(rig.call("_safe_side", 0.55, 0.15), 0.55), "sem parede o ombro fica inteiro")
