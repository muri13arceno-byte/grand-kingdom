class_name CameraRig
extends Node3D
## Câmera de terceira pessoa alternável (ombro / distante) com colisão.
## Estrutura: CameraRig (yaw) > Pitch (pitch) > SpringArm3D > Camera3D.
## O SpringArm3D encurta o braço quando há parede entre o jogador e a câmera.

enum Mode { SHOULDER, DISTANT }

const MOUSE_SENSITIVITY: float = 0.0025
const PAD_SENSITIVITY: float = 2.6  # radianos por segundo
const PITCH_MIN: float = deg_to_rad(-65.0)
const PITCH_MAX: float = deg_to_rad(35.0)
const BLEND_SPEED: float = 8.0
const SIDE_MARGIN: float = 0.3  # folga entre a câmera e a parede ao lado

## Braço, deslocamento lateral e altura de cada modo.
const PRESETS: Dictionary[Mode, Dictionary] = {
	Mode.SHOULDER: {"length": 2.4, "side": 0.55, "height": 0.15},
	Mode.DISTANT: {"length": 6.0, "side": 0.0, "height": 0.6},
}

signal mode_changed(mode: Mode)

@export var start_mode: Mode = Mode.DISTANT

var mode: Mode = Mode.DISTANT
var pitch: float = deg_to_rad(-12.0)
## Alvo travado (duelo): o yaw gira sozinho para mantê-lo à frente.
var lock_target: Node3D = null
## M7: braço mais longo montado (o cavalo ocupa a tela).
var extra_length: float = 0.0

@onready var _pitch: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var _camera: Camera3D = $Pitch/SpringArm3D/Camera3D


func _ready() -> void:
	set_mode(start_mode, true)
	_pitch.rotation.x = pitch


func set_mode(new_mode: Mode, instant: bool = false) -> void:
	mode = new_mode
	if instant:
		var p: Dictionary = PRESETS[mode]
		_arm.spring_length = p["length"]
		_arm.position = Vector3(_safe_side(p["side"], p["height"]), p["height"], 0)
	mode_changed.emit(mode)


func toggle_mode() -> void:
	set_mode(Mode.DISTANT if mode == Mode.SHOULDER else Mode.SHOULDER)


## Gira a câmera (yaw e pitch em radianos). O pitch fica limitado.
func rotate_view(yaw_delta: float, pitch_delta: float) -> void:
	rotation.y = wrapf(rotation.y + yaw_delta, -PI, PI)
	pitch = clampf(pitch + pitch_delta, PITCH_MIN, PITCH_MAX)
	_pitch.rotation.x = pitch


## Ângulo horizontal para o jogador andar relativo à câmera.
func get_yaw() -> float:
	return global_rotation.y


func get_camera() -> Camera3D:
	return _camera


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"camera_toggle"):
		toggle_mode()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and lock_target == null:
		var motion: InputEventMouseMotion = event
		var k: float = MOUSE_SENSITIVITY * GameSettings.look_sensitivity()
		rotate_view(-motion.relative.x * k, -motion.relative.y * k * _y_sign())


## Opção de acessibilidade (M10): eixo vertical invertido.
static func _y_sign() -> float:
	return -1.0 if GameSettings.invert_y() else 1.0


func _process(delta: float) -> void:
	var look: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if lock_target != null and is_instance_valid(lock_target):
		# Travado: o mouse e o analógico miram o golpe; a câmera segue o alvo.
		var to: Vector3 = lock_target.global_position - global_position
		var want: float = atan2(-to.x, -to.z)
		rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-6.0 * delta))
		look = Vector2.ZERO
	if look != Vector2.ZERO:
		var k: float = PAD_SENSITIVITY * GameSettings.look_sensitivity() * delta
		rotate_view(-look.x * k, -look.y * k * _y_sign())
	var p: Dictionary = PRESETS[mode]
	var t: float = 1.0 - exp(-BLEND_SPEED * delta)
	_arm.spring_length = lerpf(_arm.spring_length, p["length"] + extra_length, t)
	var side: float = _safe_side(p["side"], p["height"])
	_arm.position = _arm.position.lerp(Vector3(side, p["height"], 0), t)
	# Se a parede chegou perto, encolhe na hora (sem esperar a suavização).
	if absf(_arm.position.x) > absf(side):
		_arm.position.x = side


## Deslocamento lateral do ombro limitado por paredes: lança um raio do
## centro do rig até o ponto desejado e para antes do que bater.
func _safe_side(side: float, height: float) -> float:
	if is_zero_approx(side) or not is_inside_tree():
		return side
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return side
	var from: Vector3 = _pitch.global_position + global_basis.y * height
	var target: Vector3 = from + global_basis.x * (side + signf(side) * SIDE_MARGIN)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, target, _arm.collision_mask)
	query.hit_from_inside = true
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return side
	var free: float = maxf(from.distance_to(hit["position"]) - SIDE_MARGIN, 0.0)
	return signf(side) * minf(absf(side), free)
