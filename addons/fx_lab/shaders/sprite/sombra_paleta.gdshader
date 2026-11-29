// @nombre: Silueta
// @tipo: sprite
// @desc: Convierte el sprite en una silueta de un color (sombras, "¿quién es?", contraluz).
shader_type canvas_item;

uniform vec4 color : source_color = vec4(0.05, 0.02, 0.1, 1.0);
uniform float cantidad : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(t.rgb, color.rgb, cantidad), t.a * mix(1.0, color.a, cantidad));
}
