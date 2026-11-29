// @nombre: (Plantilla vacía de pantalla)
// @tipo: pantalla
// @desc: Punto de partida para tu propio efecto de pantalla completa.
shader_type canvas_item;

// La imagen del juego (lo que hay detrás de este efecto)
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// Cada "uniform" aparece como control en el panel de parámetros
uniform float fuerza : hint_range(0.0, 1.0) = 0.5;
uniform vec4 color : source_color = vec4(1.0, 0.5, 0.2, 1.0);

void fragment() {
	// SCREEN_UV: posición en pantalla de 0 a 1.  TIME: segundos.
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	c = mix(c, c * color.rgb, fuerza);
	COLOR = vec4(c, 1.0);
}
