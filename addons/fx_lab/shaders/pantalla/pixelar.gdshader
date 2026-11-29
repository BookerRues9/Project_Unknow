// @nombre: Pixelar
// @tipo: pantalla
// @desc: Hace los píxeles más grandes (útil para transiciones o un estilo retro fuerte).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float tam_pixel : hint_range(1.0, 64.0, 1.0) = 6.0;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * tam_pixel;
	vec2 uv = (floor(SCREEN_UV / px) + 0.5) * px;
	COLOR = vec4(texture(screen_tex, uv).rgb, 1.0);
}
