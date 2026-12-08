class_name Player
extends CharacterBody3D
## Personagem placeholder do M1: anda, corre, agacha e dá um pulo baixo.
## O movimento é relativo à câmera; só o modelo gira, o corpo físico não.

const WALK_SPEED: float = 3.2
const RUN_SPEED: float = 6.5
const CROUCH_SPEED: float = 1.6
const JUMP_VELOCITY: float = 3.6
const GROUND_ACCEL: float = 14.0
const AIR_ACCEL: float = 3.0
const TURN_SPEED: float = 10.0
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.2

signal crouch_changed(crouching: bool)

var crouching: bool = false
var sprinting: bool = false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _walk_phase: float = 0.0

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _model: PlayerModel = $Model
@onready var _rig: CameraRig = $CameraRig


## Velocidade alvo conforme o estado. Agachar tem prioridade sobre correr.
static func target_speed(is_sprinting: bool, is_crouching: bool) -> float:
	if is_crouching:
		return CROUCH_SPEED
	return RUN_SPEED if is_sprinting else WALK_SPEED


## Converte o input (x = lado, y = frente/trás como em Input.get_vector)
## numa direção no mundo, girada pelo yaw da câmera.
static func input_to_world(input: Vector2, camera_yaw: float) -> Vector3:
	var dir: Vector3 = Vector3(input.x, 0.0, input.y)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	return dir.rotated(Vector3.UP, camera_yaw)


func _ready() -> void:
	_model.rotation.y = PI  # começa de costas para a câmera


func get_camera_rig() -> CameraRig:
	return _rig


func set_crouching(value: bool) -> void:
	if value == crouching:
		return
	if not value and not _has_headroom():
		return
	crouching = value
	var capsule: CapsuleShape3D = _shape.shape as CapsuleShape3D
	capsule.height = CROUCH_HEIGHT if crouching else STAND_HEIGHT
	_shape.position.y = capsule.height * 0.5
	_model.set_crouch(crouching)
	crouch_changed.emit(crouching)


func _has_headroom() -> bool:
	var up: Vector3 = Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)
	return not test_move(global_transform, up)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"crouch"):
		set_crouching(not crouching)


func _physics_process(delta: float) -> void:
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	sprinting = Input.is_action_pressed(&"sprint") and input != Vector2.ZERO
	if sprinting and crouching:
		set_crouching(false)  # correr levanta o personagem

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed(&"jump") and not crouching:
		velocity.y = JUMP_VELOCITY

	var dir: Vector3 = input_to_world(input, _rig.get_yaw())
	var target: Vector3 = dir * target_speed(sprinting, crouching)
	var accel: float = GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(target, accel * delta * RUN_SPEED)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()

	# O modelo vira para onde anda.
	var flat_speed: float = horizontal.length()
	if flat_speed > 0.2:
		var want: float = atan2(horizontal.x, horizontal.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, want, 1.0 - exp(-TURN_SPEED * delta))
	_walk_phase += delta * flat_speed * 2.2
	_model.animate(delta, _walk_phase, flat_speed / RUN_SPEED, is_on_floor())
