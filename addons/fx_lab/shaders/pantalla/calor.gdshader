// @nombre: Calor / distorsión
// @tipo: pantalla
// @desc: Ondas que deforman la imagen, como aire caliente o estar bajo el agua.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fuerza : hint_range(0.0, 0.05) = 0.006;
uniform float escala : hint_range(1.0, 60.0) = 18.0;
uniform float velocidad : hint_range(0.0, 10.0) = 2.0;
uniform vec4 tinte : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * escala + TIME * velocidad) * fuerza;
	uv.y += cos(uv.x * escala * 0.8 + TIME * velocidad * 1.3) * fuerza;
	COLOR = vec4(texture(screen_tex, uv).rgb * tinte.rgb, 1.0);
}
