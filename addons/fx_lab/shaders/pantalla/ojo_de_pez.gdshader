// @nombre: Ojo de pez / lente
// @tipo: pantalla
// @desc: Abomba (o encoge) la imagen. Bueno para mirillas, cámaras de seguridad o locura.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fuerza : hint_range(-1.0, 1.0) = 0.35;
uniform float zoom : hint_range(0.5, 2.0) = 1.0;

void fragment() {
	vec2 aspecto = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = (SCREEN_UV - 0.5) * aspecto;
	float r2 = dot(d, d);
	vec2 uv = 0.5 + d * (1.0 + fuerza * r2) / zoom / aspecto;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		COLOR = vec4(texture(screen_tex, uv).rgb, 1.0);
	}
}
