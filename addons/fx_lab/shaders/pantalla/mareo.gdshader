// @nombre: Mareo / sueño
// @tipo: pantalla
// @desc: Visión doble que se balancea. Para veneno, borrachera, recuerdos o pesadillas.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fuerza : hint_range(0.0, 0.05) = 0.015;
uniform float velocidad : hint_range(0.0, 5.0) = 1.0;
uniform float ondulacion : hint_range(0.0, 0.03) = 0.006;

void fragment() {
	float t = TIME * velocidad;
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(uv.y * 10.0 + t), cos(uv.x * 8.0 + t * 1.1)) * ondulacion;
	vec2 o = vec2(sin(t * 1.3), cos(t * 0.9)) * fuerza;
	vec3 a = texture(screen_tex, uv + o).rgb;
	vec3 b = texture(screen_tex, uv - o).rgb;
	COLOR = vec4(mix(a, b, 0.5), 1.0);
}
