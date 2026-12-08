shader_type spatial;
// Shader toon base do Grand Kingdom (M1).
// Luz em degraus suaves, sombra puxada para lilás, brilho de borda leve.
// Ver docs/ARTE.md para as regras de uso.

render_mode specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.62, 0.56, 0.80, 1.0);
uniform int steps : hint_range(1, 5) = 2;
uniform float step_softness : hint_range(0.0, 0.3) = 0.06;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	// Quantiza em degraus com borda suave (cel shading leve).
	float s = float(steps);
	float scaled = ndl * s;
	float band = floor(scaled);
	float frac_part = scaled - band;
	float lit = (band + smoothstep(0.5 - step_softness, 0.5 + step_softness, frac_part)) / s;
	// Godot multiplica DIFFUSE_LIGHT pelo ALBEDO depois.
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(shadow_tint.rgb * 0.35, vec3(1.0), lit);
	// Brilho de borda só do lado iluminado.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * lit;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * rim * rim_strength;
}
