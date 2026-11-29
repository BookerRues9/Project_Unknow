// @nombre: Disolver
// @tipo: sprite
// @desc: El sprite desaparece con bordes brillantes. Anima "progreso" de 0 a 1 (muerte, teletransporte, aparecer).
shader_type canvas_item;

uniform float progreso : hint_range(0.0, 1.0) = 0.4;
uniform float escala_ruido : hint_range(1.0, 60.0) = 14.0;
uniform float ancho_borde : hint_range(0.0, 0.2) = 0.05;
uniform vec4 color_borde : source_color = vec4(1.0, 0.5, 0.1, 1.0);

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	float n = ruido(UV * escala_ruido) * 0.6 + ruido(UV * escala_ruido * 2.3) * 0.4;
	float corte = progreso * (1.0 + ancho_borde);
	if (n < corte - ancho_borde) {
		t.a = 0.0;
	} else if (n < corte) {
		t.rgb = color_borde.rgb * 1.5;
	}
	COLOR = t;
}
