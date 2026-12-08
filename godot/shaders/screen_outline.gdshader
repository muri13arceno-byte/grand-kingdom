shader_type spatial;
// Contorno em tela (pós-processo), aplicado num quad colado na câmera.
// Acha bordas pela profundidade e pela normal e escurece a cor da própria cena
// (linha colorida, fina e lisa; sem as falhas do contorno por casco).

render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform float line_px : hint_range(0.5, 4.0) = 1.2;
uniform float depth_threshold : hint_range(0.0, 1.0) = 0.06;
uniform float normal_threshold : hint_range(0.0, 2.0) = 0.45;
uniform float strength : hint_range(0.0, 1.0) = 0.6;
uniform vec4 line_tint : source_color = vec4(0.30, 0.20, 0.26, 1.0);
uniform float fade_start = 35.0;
uniform float fade_end = 150.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = line_px * (1.0 / VIEWPORT_SIZE) * (VIEWPORT_SIZE.y / 1080.0);
	float d0 = linear_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 n0 = texture(normal_tex, SCREEN_UV).xyz * 2.0 - 1.0;
	float edge = 0.0;
	vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	for (int i = 0; i < 4; i++) {
		vec2 uv = SCREEN_UV + offs[i];
		float d = linear_depth(uv, INV_PROJECTION_MATRIX);
		// Linha só do lado do objeto mais perto (silhueta limpa, 1 linha só).
		edge = max(edge, smoothstep(depth_threshold * d0, depth_threshold * d0 * 1.6, d - d0));
		vec3 n = texture(normal_tex, uv).xyz * 2.0 - 1.0;
		edge = max(edge, smoothstep(normal_threshold, normal_threshold + 0.25, 1.0 - dot(n0, n)) * step(d0 - d, 0.05 * d0));
	}
	float fade = 1.0 - smoothstep(fade_start, fade_end, d0);
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	ALBEDO = mix(col, col * line_tint.rgb, edge * strength * fade);
}
