// @nombre: Desenfoque radial (velocidad)
// @tipo: pantalla
// @desc: Estira la imagen desde el centro. Úsalo al correr, en un dash o al recibir un golpe fuerte.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 centro = vec2(0.5, 0.5);
uniform float fuerza : hint_range(0.0, 0.3) = 0.06;
uniform int muestras : hint_range(2, 24) = 10;

void fragment() {
	vec2 dir = SCREEN_UV - centro;
	vec3 c = vec3(0.0);
	for (int i = 0; i < muestras; i++) {
		float k = float(i) / float(muestras - 1);
		c += texture(screen_tex, SCREEN_UV - dir * fuerza * k).rgb;
	}
	COLOR = vec4(c / float(muestras), 1.0);
}
