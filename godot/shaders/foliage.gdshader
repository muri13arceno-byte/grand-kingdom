shader_type spatial;
// Grama, flores e trigo em MultiMesh: cor por instância (COLOR),
// base mais escura e balanço leve com o vento.

render_mode cull_disabled;

uniform float base_dark : hint_range(0.0, 1.0) = 0.45;
uniform float sway : hint_range(0.0, 0.5) = 0.08;
uniform float blade_height = 1.0;

varying float v_h;

global uniform vec4 season_tint;
global uniform float snow_amount;

#include "res://shaders/toon_light.gdshaderinc"

void vertex() {
	v_h = clamp(VERTEX.y / blade_height + 0.5, 0.0, 1.0);
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.6 + w.x * 0.35 + w.z * 0.27;
	VERTEX.x += sin(t) * sway * v_h * v_h;
	VERTEX.z += cos(t * 0.8) * sway * 0.5 * v_h * v_h;
	// Normal "para cima": folhagem iluminada por igual, sem faces escuras.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.7));  // instâncias só giram em Y
}

void fragment() {
	ALBEDO = COLOR.rgb * season_tint.rgb * mix(1.0 - base_dark, 1.0, v_h);
	ALBEDO = mix(ALBEDO, vec3(0.92, 0.94, 0.99), smoothstep(0.4, 0.9, v_h) * snow_amount * 0.85);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
