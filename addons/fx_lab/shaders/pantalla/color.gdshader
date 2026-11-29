// @nombre: Corrección de color
// @tipo: pantalla
// @desc: Brillo, contraste, saturación, tinte y sepia. La base para dar "tono" a cada zona.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float brillo : hint_range(-1.0, 1.0) = 0.0;
uniform float contraste : hint_range(0.0, 3.0) = 1.1;
uniform float saturacion : hint_range(0.0, 3.0) = 1.0;
uniform vec4 tinte : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sepia : hint_range(0.0, 1.0) = 0.0;
uniform float gamma : hint_range(0.2, 3.0) = 1.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	c = pow(max(c, vec3(0.0)), vec3(1.0 / gamma));
	c = (c - 0.5) * contraste + 0.5 + brillo;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturacion);
	vec3 s = vec3(dot(c, vec3(0.393, 0.769, 0.189)), dot(c, vec3(0.349, 0.686, 0.168)), dot(c, vec3(0.272, 0.534, 0.131)));
	c = mix(c, s, sepia) * tinte.rgb;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
