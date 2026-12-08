shader_type spatial;
// Personagens: cor lisa (ou textura, nos olhos) + luz toon compartilhada.
// COLOR (cor de vértice) multiplica a cor: usado para remendos na roupa.
// Faces de trás (lado de dentro da roupa) saem mais escuras.

render_mode specular_schlick_ggx, cull_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float down_shade : hint_range(0.0, 0.6) = 0.14;

varying float v_up;

#include "res://shaders/toon_light.gdshaderinc"

void vertex() {
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 c = albedo.rgb * texture(albedo_tex, UV).rgb * COLOR.rgb;
	c *= mix(1.0 - down_shade, 1.0, v_up * 0.5 + 0.5);
	if (!FRONT_FACING) {
		c *= 0.45;
		NORMAL = -NORMAL;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
