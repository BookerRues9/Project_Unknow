// @nombre: Contorno
// @tipo: sprite
// @desc: Borde de color alrededor del sprite (seleccionado, interactuable, enemigo marcado).
shader_type canvas_item;

uniform vec4 color : source_color = vec4(1.0, 0.85, 0.2, 1.0);
uniform float grosor : hint_range(0.0, 10.0, 1.0) = 2.0;
uniform bool parpadeo = false;

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	vec2 p = TEXTURE_PIXEL_SIZE * grosor;
	float a = 0.0;
	a = max(a, texture(TEXTURE, UV + vec2(p.x, 0.0)).a);
	a = max(a, texture(TEXTURE, UV - vec2(p.x, 0.0)).a);
	a = max(a, texture(TEXTURE, UV + vec2(0.0, p.y)).a);
	a = max(a, texture(TEXTURE, UV - vec2(0.0, p.y)).a);
	a = max(a, texture(TEXTURE, UV + p).a);
	a = max(a, texture(TEXTURE, UV - p).a);
	a = max(a, texture(TEXTURE, UV + vec2(p.x, -p.y)).a);
	a = max(a, texture(TEXTURE, UV + vec2(-p.x, p.y)).a);
	float k = parpadeo ? 0.5 + 0.5 * sin(TIME * 8.0) : 1.0;
	vec4 borde = vec4(color.rgb, color.a * a * k);
	COLOR = mix(borde, t, t.a);
}
