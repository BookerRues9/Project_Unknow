// @nombre: Visión nocturna
// @tipo: pantalla
// @desc: Verde, amplificado, con ruido y lente circular.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float ganancia : hint_range(0.5, 8.0) = 3.0;
uniform vec4 color : source_color = vec4(0.2, 1.0, 0.3, 1.0);
uniform float ruido : hint_range(0.0, 0.5) = 0.12;
uniform float lente : hint_range(0.0, 1.0) = 0.8;

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114)) * ganancia;
	l += (azar(SCREEN_UV * 900.0 + TIME) - 0.5) * ruido;
	l *= 0.9 + 0.1 * sin(SCREEN_UV.y * 800.0);
	vec2 d = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	l *= mix(1.0, smoothstep(0.5, 0.42, length(d)), lente);
	COLOR = vec4(color.rgb * l, 1.0);
}
