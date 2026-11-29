// @nombre: Onda de choque
// @tipo: pantalla
// @desc: Anillo que deforma la pantalla desde un punto. Anima "radio" de 0 a 1.5 desde código (explosiones, golpes, poderes).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 centro = vec2(0.5, 0.5);
uniform float radio : hint_range(0.0, 1.5) = 0.35;
uniform float grosor : hint_range(0.01, 0.5) = 0.08;
uniform float fuerza : hint_range(-0.2, 0.2) = 0.05;
uniform bool repetir_solo = true;

void fragment() {
	float r = repetir_solo ? fract(TIME * 0.5) * 1.2 : radio;
	vec2 aspecto = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = (SCREEN_UV - centro) * aspecto;
	float dist = length(d);
	float anillo = smoothstep(r - grosor, r, dist) * (1.0 - smoothstep(r, r + grosor, dist));
	vec2 uv = SCREEN_UV - normalize(d + 0.0001) / aspecto * anillo * fuerza;
	COLOR = vec4(texture(screen_tex, uv).rgb + anillo * 0.05, 1.0);
}
