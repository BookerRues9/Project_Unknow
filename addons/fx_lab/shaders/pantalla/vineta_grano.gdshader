// @nombre: Viñeta y grano
// @tipo: pantalla
// @desc: Oscurece las esquinas y añade grano de película. Da tensión y ambiente.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vineta : hint_range(0.0, 3.0) = 1.2;
uniform float suavidad : hint_range(0.05, 1.5) = 0.6;
uniform vec4 color_vineta : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float grano : hint_range(0.0, 0.5) = 0.08;

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 d = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float v = smoothstep(0.8 - suavidad * 0.5, 0.8 + suavidad * 0.5 - 0.3, length(d) * vineta);
	c = mix(c, color_vineta.rgb, clamp(v, 0.0, 1.0) * color_vineta.a);
	c += (azar(SCREEN_UV * 731.0 + fract(TIME * 7.0)) - 0.5) * grano;
	COLOR = vec4(c, 1.0);
}
