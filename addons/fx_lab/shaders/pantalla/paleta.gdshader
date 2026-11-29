// @nombre: Paleta limitada
// @tipo: pantalla
// @desc: Lleva todo a 4 colores (estilo Game Boy por defecto). Cambia los colores para tu propia paleta.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 color_1 : source_color = vec4(0.06, 0.22, 0.06, 1.0);
uniform vec4 color_2 : source_color = vec4(0.19, 0.38, 0.19, 1.0);
uniform vec4 color_3 : source_color = vec4(0.55, 0.67, 0.06, 1.0);
uniform vec4 color_4 : source_color = vec4(0.61, 0.74, 0.06, 1.0);
uniform float contraste : hint_range(0.5, 2.0) = 1.0;
uniform float dither : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = clamp((dot(c, vec3(0.299, 0.587, 0.114)) - 0.5) * contraste + 0.5, 0.0, 1.0);
	float chk = mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) - 0.5;
	l = clamp(l + chk * dither * 0.25, 0.0, 0.999);
	int i = int(l * 4.0);
	vec3 o = i == 0 ? color_1.rgb : (i == 1 ? color_2.rgb : (i == 2 ? color_3.rgb : color_4.rgb));
	COLOR = vec4(o, 1.0);
}
