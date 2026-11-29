// @nombre: Gotas en la cámara
// @tipo: pantalla
// @desc: Gotas que refractan la imagen, como lluvia sobre el lente.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float cantidad : hint_range(1.0, 40.0) = 12.0;
uniform float tam : hint_range(0.05, 0.5) = 0.18;
uniform float refraccion : hint_range(0.0, 0.1) = 0.03;
uniform float velocidad : hint_range(0.0, 2.0) = 0.3;

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 aspecto = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 g = SCREEN_UV * aspecto * cantidad;
	g.y += TIME * velocidad;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	vec2 centro = vec2(azar(id) - 0.5, azar(id + 7.3) - 0.5) * 0.6;
	float existe = step(0.55, azar(id + 3.1));
	vec2 d = f - centro;
	float gota = (1.0 - smoothstep(tam * 0.7, tam, length(d))) * existe;
	vec2 uv = SCREEN_UV - d / aspecto * gota * refraccion * 10.0 / cantidad;
	COLOR = vec4(texture(screen_tex, uv).rgb + gota * 0.05, 1.0);
}
