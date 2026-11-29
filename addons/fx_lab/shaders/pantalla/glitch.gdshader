// @nombre: Glitch digital
// @tipo: pantalla
// @desc: Bloques que se desplazan y colores separados a ratos. Sube "intensidad" desde código para un golpe.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float intensidad : hint_range(0.0, 1.0) = 0.4;
uniform float tam_bloque : hint_range(4.0, 120.0, 1.0) = 24.0;
uniform float frecuencia : hint_range(0.0, 30.0) = 8.0;

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	float t = floor(TIME * frecuencia);
	vec2 bloque = floor(FRAGCOORD.xy / tam_bloque);
	float r = azar(bloque.yy + t);
	vec2 uv = SCREEN_UV;
	if (r < intensidad * 0.35) {
		uv.x += (azar(vec2(bloque.y, t)) - 0.5) * 0.15 * intensidad;
	}
	float sep = step(1.0 - intensidad * 0.5, azar(vec2(t, 3.0))) * 0.01 * intensidad;
	vec3 c;
	c.r = texture(screen_tex, uv + vec2(sep, 0.0)).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - vec2(sep, 0.0)).b;
	if (azar(bloque + t) < intensidad * 0.03) {
		c = 1.0 - c;
	}
	COLOR = vec4(c, 1.0);
}
