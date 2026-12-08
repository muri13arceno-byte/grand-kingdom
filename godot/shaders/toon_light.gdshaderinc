// Luz toon compartilhada (toon, chão, personagem).
// Um degrau de luz com borda macia (estilo cel "anime 3D"), sombra lilás
// clara, sombras projetadas suaves, brilho de borda e brilho especular opcional.

uniform vec4 shadow_tint : source_color = vec4(0.62, 0.56, 0.80, 1.0);
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.42;
uniform float step_softness : hint_range(0.0, 0.5) = 0.1;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;
uniform float spec_strength : hint_range(0.0, 2.0) = 0.0;
uniform float spec_gloss : hint_range(2.0, 256.0) = 48.0;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Terminador perto de ndl = 0.1: mais área iluminada, cara limpa.
	float lit = smoothstep(0.1 - step_softness, 0.1 + step_softness, ndl);
	// Sombra projetada com borda macia (sem serrilhado duro).
	lit *= smoothstep(0.2, 0.8, ATTENUATION);
	vec3 shade = mix(shadow_tint.rgb * shadow_floor, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * shade;
	// Brilho de borda só do lado iluminado.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * lit;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * rim * rim_strength;
	if (spec_strength > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float s = pow(clamp(dot(NORMAL, h), 0.0, 1.0), spec_gloss);
		s = smoothstep(0.45, 0.55, s) * lit;
		SPECULAR_LIGHT += LIGHT_COLOR * s * spec_strength * 0.25;
	}
}
