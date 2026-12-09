shader_type spatial;
// Shader toon base do Grand Kingdom.
// Cor chapada por peça + luz toon (ver toon_light.gdshaderinc e docs/ARTE.md).
// down_shade escurece de leve as faces viradas para baixo (dá volume, como AO).

render_mode specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float down_shade : hint_range(0.0, 0.6) = 0.18;
// Neve nas faces de cima (telhados, copas) no inverno (M6). Ligado por peça:
// o que é carregado na mão fica com 0.
uniform float snow_mask : hint_range(0.0, 1.0) = 1.0;
global uniform float snow_amount;

varying float v_up;

#include "res://shaders/toon_light.gdshaderinc"

void vertex() {
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	ALBEDO = albedo.rgb * mix(1.0 - down_shade, 1.0, v_up * 0.5 + 0.5);
	float snow = smoothstep(0.55, 0.8, v_up) * snow_amount * snow_mask;
	ALBEDO = mix(ALBEDO, vec3(0.93, 0.95, 1.0), snow);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
