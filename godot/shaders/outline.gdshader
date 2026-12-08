shader_type spatial;
// Contorno discreto (casco invertido). Usado como next_pass do toon.

render_mode unshaded, cull_front, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.16, 0.11, 0.09, 1.0);
uniform float thickness : hint_range(0.0, 0.1) = 0.02;

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
