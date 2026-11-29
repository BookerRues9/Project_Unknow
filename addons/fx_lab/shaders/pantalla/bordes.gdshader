// @nombre: Bordes (dibujo / cómic)
// @tipo: pantalla
// @desc: Detecta los bordes de la imagen y los pinta como líneas. Puede dar un estilo único.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 color_linea : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float umbral : hint_range(0.0, 1.0) = 0.15;
uniform float grosor : hint_range(0.5, 4.0) = 1.0;
uniform float mezcla_original : hint_range(0.0, 1.0) = 1.0;
uniform vec4 color_papel : source_color = vec4(0.95, 0.92, 0.85, 1.0);

float lum(vec2 uv) { return dot(texture(screen_tex, uv).rgb, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE * grosor;
	float gx = -lum(SCREEN_UV + vec2(-p.x, -p.y)) - 2.0 * lum(SCREEN_UV + vec2(-p.x, 0.0)) - lum(SCREEN_UV + vec2(-p.x, p.y))
		+ lum(SCREEN_UV + vec2(p.x, -p.y)) + 2.0 * lum(SCREEN_UV + vec2(p.x, 0.0)) + lum(SCREEN_UV + vec2(p.x, p.y));
	float gy = -lum(SCREEN_UV + vec2(-p.x, -p.y)) - 2.0 * lum(SCREEN_UV + vec2(0.0, -p.y)) - lum(SCREEN_UV + vec2(p.x, -p.y))
		+ lum(SCREEN_UV + vec2(-p.x, p.y)) + 2.0 * lum(SCREEN_UV + vec2(0.0, p.y)) + lum(SCREEN_UV + vec2(p.x, p.y));
	float borde = step(umbral, length(vec2(gx, gy)));
	vec3 base = mix(color_papel.rgb, texture(screen_tex, SCREEN_UV).rgb, mezcla_original);
	COLOR = vec4(mix(base, color_linea.rgb, borde), 1.0);
}
