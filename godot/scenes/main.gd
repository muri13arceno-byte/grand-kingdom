extends Node3D
## Cena principal do M1 "Pé na estrada": cenário de estilo + jogador.
## Esc solta o mouse; clique na tela prende de novo.

@onready var _player: Player = $Player
@onready var _mode_label: Label = $UI/Help/Mode


func _ready() -> void:
	var rig: CameraRig = _player.get_camera_rig()
	rig.mode_changed.connect(_on_camera_mode_changed)
	_on_camera_mode_changed(rig.mode)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EventBus.game_started.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _on_camera_mode_changed(mode: CameraRig.Mode) -> void:
	_mode_label.text = "Câmera: %s" % ("ombro" if mode == CameraRig.Mode.SHOULDER else "distante")
