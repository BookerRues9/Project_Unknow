// @nombre: CRT (tele vieja)
// @tipo: pantalla
// @desc: Pantalla curva, líneas de barrido, máscara RGB y viñeta.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float curvatura : hint_range(0.0, 0.5) = 0.12;
uniform float lineas : hint_range(0.0, 1.0) = 0.35;
uniform float cantidad_lineas : hint_range(100.0, 1200.0, 1.0) = 480.0;
uniform float mascara_rgb : hint_range(0.0, 1.0) = 0.25;
uniform float separacion_color : hint_range(0.0, 0.01) = 0.0015;
uniform float vineta : hint_range(0.0, 2.0) = 0.6;
uniform float brillo : hint_range(0.5, 2.0) = 1.15;

vec2 curvar(vec2 uv) {
	uv = uv * 2.0 - 1.0;
	vec2 o = abs(uv.yx) * curvatura;
	uv = uv + uv * o * o;
	return uv * 0.5 + 0.5;
}

void fragment() {
	vec2 uv = curvar(SCREEN_UV);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec3 c;
		c.r = texture(screen_tex, uv + vec2(separacion_color, 0.0)).r;
		c.g = texture(screen_tex, uv).g;
		c.b = texture(screen_tex, uv - vec2(separacion_color, 0.0)).b;
		float s = sin(uv.y * cantidad_lineas * 3.14159);
		c *= 1.0 - lineas * (0.5 - 0.5 * s);
		float px = mod(FRAGCOORD.x, 3.0);
		vec3 m = vec3(px < 1.0 ? 1.0 : 0.6, (px >= 1.0 && px < 2.0) ? 1.0 : 0.6, px >= 2.0 ? 1.0 : 0.6);
		c *= mix(vec3(1.0), m, mascara_rgb);
		vec2 d = uv - 0.5;
		c *= 1.0 - dot(d, d) * vineta * 2.0;
		COLOR = vec4(c * brillo, 1.0);
	}
}
