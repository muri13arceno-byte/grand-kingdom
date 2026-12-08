extends Node3D
## Cena inicial do M0: só confirma que o projeto abre e os autoloads existem.


func _ready() -> void:
	EventBus.game_started.emit()
