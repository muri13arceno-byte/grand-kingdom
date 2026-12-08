class_name Toon
extends RefCounted
## Fábrica de materiais toon. Reaproveita um material por cor
## (menos materiais = menos trocas de estado na GPU).
## O contorno não é mais por material: é um pós-processo em tela
## (shaders/screen_outline.gdshader, preso à câmera).

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")

static var _cache: Dictionary[String, ShaderMaterial] = {}


## spec: brilho especular (0 = fosco; cabelo ~0.6; metal ~1.2).
static func material(color: Color, spec: float = 0.0) -> ShaderMaterial:
	var key: String = "%s|%.2f" % [color.to_html(), spec]
	if _cache.has(key):
		return _cache[key]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter(&"albedo", color)
	mat.set_shader_parameter(&"shadow_tint", Palette.SHADOW_TINT)
	mat.set_shader_parameter(&"spec_strength", spec)
	_cache[key] = mat
	return mat
