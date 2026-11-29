// @nombre: PSX: pocos colores + dither
// @tipo: pantalla
// @desc: Reduce los colores como una PlayStation (15 bits) con tramado Bayer y baja la resolución.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float resolucion_y : hint_range(120.0, 1080.0, 1.0) = 240.0;
uniform float bits_por_canal : hint_range(1.0, 8.0, 1.0) = 5.0;
uniform float fuerza_dither : hint_range(0.0, 2.0) = 1.0;

const mat4 BAYER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0),
	vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0),
	vec4(15.0, 7.0, 13.0, 5.0)) / 16.0;

void fragment() {
	vec2 tam = vec2(resolucion_y * (1.0 / SCREEN_PIXEL_SIZE.x) / (1.0 / SCREEN_PIXEL_SIZE.y), resolucion_y);
	vec2 celda = floor(SCREEN_UV * tam);
	vec3 c = texture(screen_tex, (celda + 0.5) / tam).rgb;
	int x = int(mod(celda.x, 4.0));
	int y = int(mod(celda.y, 4.0));
	float umbral = BAYER[y][x] - 0.5;
	float niveles = pow(2.0, bits_por_canal) - 1.0;
	c += umbral * fuerza_dither / niveles;
	c = floor(c * niveles + 0.5) / niveles;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
