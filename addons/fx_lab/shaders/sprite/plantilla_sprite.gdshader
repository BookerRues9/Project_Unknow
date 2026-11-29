// @nombre: (Plantilla vacía de sprite)
// @tipo: sprite
// @desc: Punto de partida para un efecto de sprite, botón o imagen de la interfaz.
shader_type canvas_item;

uniform float fuerza : hint_range(0.0, 1.0) = 0.5;
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.3, 1.0);

void fragment() {
	// TEXTURE: la imagen del sprite.  UV: posición dentro del sprite (0 a 1).
	vec4 t = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(t.rgb, color.rgb, fuerza * (0.5 + 0.5 * sin(TIME * 4.0))), t.a);
}
