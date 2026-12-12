shader_type canvas_item;
// Gravura medieval (M10): transforma a cena 3D do destino numa gravura em
// madeira/cobre impressa em pergaminho. Tons viram linhas paralelas cuja
// espessura cresce com o escuro (como o buril), com hachura cruzada nas
// sombras fundas; contornos fortes pelas bordas da imagem; papel com fibras,
// tinta que falha um pouco e uma vinheta nas bordas.

uniform vec4 paper : source_color = vec4(0.93, 0.87, 0.73, 1.0);
uniform vec4 paper_dark : source_color = vec4(0.80, 0.70, 0.52, 1.0);
uniform vec4 ink : source_color = vec4(0.16, 0.11, 0.08, 1.0);
// Espaço entre as linhas do buril (pixels da imagem).
uniform float spacing = 5.0;
// Ângulo das linhas principais (radianos).
uniform float angle = 0.72;
uniform float contrast = 1.25;
uniform float brightness = 0.04;
uniform float edge_strength = 1.4;
// Só um pouco de cor da cena por baixo (0 = gravura pura).
uniform float tint = 0.12;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Linha do buril: 1 = tinta. `dark` (0..1) engrossa a linha.
float burin(vec2 px, float ang, float space, float dark, float wobble) {
	float c = cos(ang);
	float s = sin(ang);
	vec2 r = vec2(c * px.x - s * px.y, s * px.x + c * px.y);
	r.y += wobble;
	float d = abs(fract(r.y / space) - 0.5) * space;
	float half_w = dark * space * 0.5;
	return 1.0 - smoothstep(half_w - 0.6, half_w + 0.6, d);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = UV * size;
	vec3 col = texture(TEXTURE, UV).rgb;
	float l = clamp((luma(col) - 0.5) * contrast + 0.5 + brightness, 0.0, 1.0);

	// Bordas (Sobel na luminância) = contorno entalhado.
	vec2 t = TEXTURE_PIXEL_SIZE * 1.2;
	float tl = luma(texture(TEXTURE, UV + vec2(-t.x, -t.y)).rgb);
	float tc = luma(texture(TEXTURE, UV + vec2(0.0, -t.y)).rgb);
	float tr = luma(texture(TEXTURE, UV + vec2(t.x, -t.y)).rgb);
	float ml = luma(texture(TEXTURE, UV + vec2(-t.x, 0.0)).rgb);
	float mr = luma(texture(TEXTURE, UV + vec2(t.x, 0.0)).rgb);
	float bl = luma(texture(TEXTURE, UV + vec2(-t.x, t.y)).rgb);
	float bc = luma(texture(TEXTURE, UV + vec2(0.0, t.y)).rgb);
	float br = luma(texture(TEXTURE, UV + vec2(t.x, t.y)).rgb);
	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	float edge = smoothstep(0.18, 0.55, length(vec2(gx, gy)) * edge_strength);

	// A linha ondula de leve com o tom (parece seguir a forma) e com ruído (mão).
	float wob = (l - 0.5) * spacing * 1.6 + (vnoise(px * 0.02) - 0.5) * spacing * 1.2;
	float dark = 1.0 - l;
	float ink_amt = burin(px, angle, spacing, clamp(dark * 1.05, 0.0, 0.95), wob);
	// Hachura cruzada nas sombras e um terceiro corte nas mais fundas.
	ink_amt = max(ink_amt, burin(px, angle + 1.35, spacing * 1.1, clamp((dark - 0.45) * 1.6, 0.0, 0.9), wob * 0.5));
	ink_amt = max(ink_amt, burin(px, angle - 0.6, spacing * 0.9, clamp((dark - 0.72) * 2.2, 0.0, 0.9), 0.0));
	// Céu e luz quase brancos: sem linha.
	ink_amt *= smoothstep(0.97, 0.88, l);
	ink_amt = max(ink_amt, edge);
	// A tinta falha um pouco (prensa de madeira).
	float skip = smoothstep(0.78, 0.92, vnoise(px * 0.09 + 13.0));
	ink_amt *= 1.0 - skip * 0.45;

	// Papel: fibras, manchas e vinheta.
	float fib = vnoise(px * vec2(0.6, 0.05)) * 0.5 + vnoise(px * 0.012) * 0.5;
	vec2 cuv = UV - 0.5;
	float vig = smoothstep(0.32, 0.75, length(cuv * vec2(1.0, 1.15)));
	vec3 pap = mix(paper.rgb, paper_dark.rgb, clamp(fib * 0.45 + vig * 0.8, 0.0, 1.0));
	pap = mix(pap, pap * (0.85 + col * 0.3), tint);
	vec3 outc = mix(pap, ink.rgb, clamp(ink_amt, 0.0, 1.0));
	COLOR = vec4(outc, COLOR.a);  // COLOR.a traz o modulate: a gravura acompanha o fade da página
}
