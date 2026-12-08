extends Node
## Estado global do jogo (o que precisa sobreviver a troca de cenas).
## Save/load chega no M2; aqui só o básico.

const START_YEAR: int = 1187

var year: int = START_YEAR
var day: int = 1
var coins: int = 0
var paused: bool = false
var _flags: Dictionary[StringName, Variant] = {}


func reset() -> void:
	year = START_YEAR
	day = 1
	coins = 0
	paused = false
	_flags.clear()


func set_flag(flag: StringName, value: Variant = true) -> void:
	_flags[flag] = value
	EventBus.flag_changed.emit(flag, value)


func get_flag(flag: StringName, default: Variant = null) -> Variant:
	return _flags.get(flag, default)


func has_flag(flag: StringName) -> bool:
	return _flags.has(flag)


## Soma (ou subtrai) moedas. Retorna false se não houver o bastante.
func add_coins(amount: int) -> bool:
	if coins + amount < 0:
		return false
	coins += amount
	EventBus.coins_changed.emit(coins)
	return true


func set_paused(value: bool) -> void:
	if paused == value:
		return
	paused = value
	get_tree().paused = value
	EventBus.game_paused.emit(value)
