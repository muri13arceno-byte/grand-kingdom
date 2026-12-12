class_name GameSettings
extends RefCounted
## Configurações do jogador (não vão no save): user://settings.cfg.
## Ícones de impacto nas falas (modo imersivo = desligados) e, no M10, as
## opções de acessibilidade: tamanho do texto, volumes, legendas de som,
## sensibilidade do mouse e eixo vertical invertido.

const PATH: String = "user://settings.cfg"
## Tamanhos de texto (escala da interface inteira).
const TEXT_SCALES: Array[float] = [1.0, 1.15, 1.3]
const TEXT_SCALE_NAMES: Array[String] = ["Normal", "Grande", "Muito grande"]
const SENS_MIN: float = 0.3
const SENS_MAX: float = 2.5

## Os testes trocam o arquivo para não mexer nas opções de quem joga.
static var path: String = PATH
static var _loaded: bool = false
static var _cfg: ConfigFile = ConfigFile.new()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_cfg = ConfigFile.new()
	_cfg.load(path)


static func _save() -> void:
	_cfg.save(path)


## Usa outro arquivo (testes) e esquece o que estava carregado.
static func use_path(new_path: String) -> void:
	path = new_path
	_loaded = false


static func dialogue_icons() -> bool:
	_load()
	return bool(_cfg.get_value("dialogo", "icones", true))


static func set_dialogue_icons(on: bool) -> void:
	_load()
	_cfg.set_value("dialogo", "icones", on)
	_save()


# ---------------------------------------------------------------- M10: acessibilidade

## Volume (0..1): &"geral" ou &"efeitos".
static func volume(which: StringName) -> float:
	_load()
	return clampf(float(_cfg.get_value("som", String(which), 0.8)), 0.0, 1.0)


static func set_volume(which: StringName, v: float) -> void:
	_load()
	_cfg.set_value("som", String(which), clampf(v, 0.0, 1.0))
	_save()


## Legendas para sons que contam algo (gritos, trompa, cascos).
static func sound_captions() -> bool:
	_load()
	return bool(_cfg.get_value("acessibilidade", "legendas_som", false))


static func set_sound_captions(on: bool) -> void:
	_load()
	_cfg.set_value("acessibilidade", "legendas_som", on)
	_save()


## Índice em TEXT_SCALES.
static func text_size() -> int:
	_load()
	return clampi(int(_cfg.get_value("acessibilidade", "texto", 0)), 0, TEXT_SCALES.size() - 1)


static func set_text_size(i: int) -> void:
	_load()
	_cfg.set_value("acessibilidade", "texto", clampi(i, 0, TEXT_SCALES.size() - 1))
	_save()


static func text_scale() -> float:
	return TEXT_SCALES[text_size()]


## Multiplica a sensibilidade da câmera (mouse e analógico).
static func look_sensitivity() -> float:
	_load()
	return clampf(float(_cfg.get_value("controles", "sensibilidade", 1.0)), SENS_MIN, SENS_MAX)


static func set_look_sensitivity(v: float) -> void:
	_load()
	_cfg.set_value("controles", "sensibilidade", clampf(v, SENS_MIN, SENS_MAX))
	_save()


static func invert_y() -> bool:
	_load()
	return bool(_cfg.get_value("controles", "inverter_y", false))


static func set_invert_y(on: bool) -> void:
	_load()
	_cfg.set_value("controles", "inverter_y", on)
	_save()


## Aplica o tamanho do texto na janela (escala da interface).
static func apply_text_scale(tree: SceneTree) -> void:
	if tree != null and tree.root != null:
		tree.root.content_scale_factor = text_scale()
