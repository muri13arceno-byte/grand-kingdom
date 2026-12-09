class_name GameSettings
extends RefCounted
## Configurações do jogador (não vão no save): user://settings.cfg.
## Por enquanto só os ícones de impacto nas falas (modo imersivo = desligados).

const PATH: String = "user://settings.cfg"

static var _loaded: bool = false
static var _cfg: ConfigFile = ConfigFile.new()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_cfg.load(PATH)


static func dialogue_icons() -> bool:
	_load()
	return bool(_cfg.get_value("dialogo", "icones", true))


static func set_dialogue_icons(on: bool) -> void:
	_load()
	_cfg.set_value("dialogo", "icones", on)
	_cfg.save(PATH)
