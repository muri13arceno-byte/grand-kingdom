shader_type spatial;
// Shader toon base do Grand Kingdom.
// Cor chapada por peça + luz toon (ver toon_light.gdshaderinc e docs/ARTE.md).
// down_shade escurece de leve as faces viradas para baixo (dá volume, como AO).

render_mode specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float down_shade : hint_range(0.0, 0.6) = 0.18;

varying float v_up;

#include "res://shaders/toon_light.gdshaderinc"

void vertex() {
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	ALBEDO = albedo.rgb * mix(1.0 - down_shade, 1.0, v_up * 0.5 + 0.5);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
