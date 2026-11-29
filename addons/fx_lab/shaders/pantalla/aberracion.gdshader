// @nombre: Aberración cromática
// @tipo: pantalla
// @desc: Separa rojo y azul hacia los bordes, como un lente barato. Bueno para golpes o mareo.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fuerza : hint_range(0.0, 0.05) = 0.006;
uniform bool solo_bordes = true;

void fragment() {
	vec2 d = SCREEN_UV - 0.5;
	float k = solo_bordes ? length(d) * 2.0 : 1.0;
	vec2 o = normalize(d + 0.0001) * fuerza * k;
	vec3 c;
	c.r = texture(screen_tex, SCREEN_UV + o).r;
	c.g = texture(screen_tex, SCREEN_UV).g;
	c.b = texture(screen_tex, SCREEN_UV - o).b;
	COLOR = vec4(c, 1.0);
}
