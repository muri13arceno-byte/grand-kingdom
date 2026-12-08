class_name ScreenOutline
extends MeshInstance3D
## Contorno em tela: um quad que cobre a tela inteira, preso à câmera,
## com shaders/screen_outline.gdshader. Linhas finas e contínuas em tudo
## (personagens, casas, árvores), sem as falhas do contorno por casco.

const SHADER: Shader = preload("res://shaders/screen_outline.gdshader")


func _ready() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1, 1)
	mesh = quad
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"line_tint", Palette.OUTLINE_TINT)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	position = Vector3(0, 0, -0.5)  # na frente da câmera; o shader ocupa a tela toda
