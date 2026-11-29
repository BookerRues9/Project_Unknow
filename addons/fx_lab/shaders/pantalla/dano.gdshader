// @nombre: Borde de daño / peligro
// @tipo: pantalla
// @desc: Pulso rojo en los bordes. Sube "cantidad" según la vida que pierdas.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float cantidad : hint_range(0.0, 1.0) = 0.6;
uniform vec4 color : source_color = vec4(0.8, 0.0, 0.0, 1.0);
uniform float latido : hint_range(0.0, 10.0) = 2.5;
uniform float desaturar : hint_range(0.0, 1.0) = 0.4;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desaturar * cantidad);
	vec2 d = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float pulso = 0.75 + 0.25 * sin(TIME * latido * 3.14159);
	float borde = smoothstep(0.25, 0.8, length(d)) * cantidad * pulso;
	COLOR = vec4(mix(c, color.rgb, clamp(borde, 0.0, 1.0)), 1.0);
}
