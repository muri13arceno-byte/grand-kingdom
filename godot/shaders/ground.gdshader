shader_type spatial;
// Chão do vale: grama com manchas suaves + estrada de terra com sulcos,
// tudo num shader só (borda da estrada irregular, sem blocos).
// A curva da estrada é a mesma de VillageStage._road_x (mudou lá, mude aqui).

uniform vec4 grass : source_color = vec4(0.42, 0.76, 0.29, 1.0);
uniform vec4 grass_dark : source_color = vec4(0.25, 0.56, 0.23, 1.0);
uniform vec4 grass_light : source_color = vec4(0.62, 0.82, 0.36, 1.0);
uniform vec4 dirt : source_color = vec4(0.78, 0.61, 0.38, 1.0);
uniform vec4 dirt_dark : source_color = vec4(0.60, 0.44, 0.27, 1.0);
uniform float road_half = 2.1;
uniform float road_amp = 6.0;
uniform float road_freq = 0.035;
uniform float road_z_min = -170.0;
uniform float road_z_max = 44.0;
// M8: regiões ficam longe da origem; a estrada delas passa pelo centro delas.
uniform vec2 road_origin = vec2(0.0, 0.0);

varying vec3 v_world;

// Estação, neve e chuva (M6, postos pelo DayNight).
global uniform vec4 season_tint;
global uniform float snow_amount;
global uniform float wetness;

#include "res://shaders/toon_light.gdshaderinc"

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

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.03 + 11.0) * 0.3 + vnoise(p * 4.1 + 37.0) * 0.15;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz - road_origin;
	float n = fbm(p * 0.09);
	float fine = vnoise(p * 0.7);
	// Grama: manchas grandes escuras/claras com borda macia (pintado à mão).
	vec3 g = mix(grass_dark.rgb, grass.rgb, smoothstep(0.3, 0.6, n));
	g = mix(g, grass_light.rgb, smoothstep(0.62, 0.8, fbm(p * 0.05 + 23.0)) * 0.7);
	g *= 0.96 + fine * 0.08;
	// Estrada.
	float rx = p.x - sin(p.y * road_freq) * road_amp;
	float edge = road_half + (fine - 0.5) * 0.45 + (n - 0.5) * 0.3;
	float road = 1.0 - smoothstep(edge - 0.06, edge + 0.06, abs(rx));
	road *= step(road_z_min, p.y) * step(p.y, road_z_max);
	float rut = 0.0;
	for (float s = -1.0; s <= 1.0; s += 2.0) {
		rut = max(rut, 1.0 - smoothstep(0.12, 0.24, abs(rx - s * 0.9) + (fine - 0.5) * 0.08));
	}
	// Faixa de grama mais escura colada na borda da estrada (pisada).
	float border = (1.0 - smoothstep(edge, edge + 0.6, abs(rx))) * (1.0 - road);
	g = mix(g, grass_dark.rgb, border * 0.45 * step(road_z_min, p.y) * step(p.y, road_z_max));
	vec3 d = mix(dirt.rgb, dirt_dark.rgb, rut * 0.75 + (n - 0.5) * 0.3);
	g *= season_tint.rgb;
	// Chuva: terra vira lama escura, grama escurece um pouco.
	d = mix(d, d * vec3(0.62, 0.55, 0.5), wetness);
	g *= 1.0 - wetness * 0.12;
	vec3 col = mix(g, d, road);
	// Neve em manchas: some primeiro nos sulcos da estrada.
	float cover = smoothstep(1.0 - snow_amount * 1.15, 1.0 - snow_amount * 1.15 + 0.18, n * 0.6 + fine * 0.4);
	cover *= mix(1.0, 0.55, road);
	col = mix(col, vec3(0.92, 0.94, 0.99) * (0.96 + fine * 0.04), cover * step(0.01, snow_amount));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
