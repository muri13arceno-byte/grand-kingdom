class_name Toon
extends RefCounted
## Fábrica de materiais toon. Reaproveita um material por cor
## (menos materiais = menos trocas de estado na GPU).

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")

static var _cache: Dictionary[String, ShaderMaterial] = {}


static func material(color: Color, outline: bool = false) -> ShaderMaterial:
	var key: String = "%s|%s" % [color.to_html(), outline]
	if _cache.has(key):
		return _cache[key]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter(&"albedo", color)
	mat.set_shader_parameter(&"shadow_tint", Palette.SHADOW_TINT)
	if outline:
		var line: ShaderMaterial = ShaderMaterial.new()
		line.shader = OUTLINE_SHADER
		line.set_shader_parameter(&"outline_color", Palette.OUTLINE)
		mat.next_pass = line
	_cache[key] = mat
	return mat
