// @nombre: Destello de daño
// @tipo: sprite
// @desc: Pinta el sprite de un color (blanco al recibir daño). Anima "cantidad" de 1 a 0 desde código.
shader_type canvas_item;

uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float cantidad : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(t.rgb, color.rgb, cantidad), t.a);
}
