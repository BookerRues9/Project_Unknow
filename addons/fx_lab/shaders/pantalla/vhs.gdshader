// @nombre: VHS (cinta)
// @tipo: pantalla
// @desc: Imagen temblorosa, color corrido, ruido y la franja de tracking de una cinta.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float temblor : hint_range(0.0, 0.02) = 0.003;
uniform float color_corrido : hint_range(0.0, 0.02) = 0.004;
uniform float ruido : hint_range(0.0, 1.0) = 0.15;
uniform float franja_tracking : hint_range(0.0, 1.0) = 0.5;
uniform float saturacion : hint_range(0.0, 2.0) = 0.8;
uniform float velocidad : hint_range(0.0, 5.0) = 1.0;

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	float t = TIME * velocidad;
	vec2 uv = SCREEN_UV;
	float linea = floor(uv.y * 240.0);
	uv.x += (azar(vec2(linea, floor(t * 12.0))) - 0.5) * temblor;
	float banda = fract(t * 0.13);
	float en_banda = smoothstep(0.0, 0.03, abs(uv.y - banda));
	uv.x += (1.0 - en_banda) * franja_tracking * 0.03 * sin(uv.y * 300.0 + t * 40.0);
	vec3 c;
	c.r = texture(screen_tex, uv + vec2(color_corrido, 0.0)).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - vec2(color_corrido, 0.0)).b;
	float gris = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(gris), c, saturacion);
	c += (azar(uv * 500.0 + t) - 0.5) * ruido;
	c += (1.0 - en_banda) * franja_tracking * 0.25 * azar(vec2(uv.x * 80.0, t));
	COLOR = vec4(c, 1.0);
}
