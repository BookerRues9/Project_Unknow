shader_type canvas_item;
// Desenfoca lo que haya detrás (el juego pausado) y lo oscurece/tiñe un poco.
// Pensado como fondo de un menú de pausa.

uniform float desenfoque : hint_range(0.0, 8.0) = 3.0;   // radio del blur en píxeles
uniform float oscurecer : hint_range(0.0, 1.0) = 0.35;   // cuánto se oscurece
uniform vec4 tinte : source_color = vec4(0.0, 0.0, 0.0, 1.0);

uniform sampler2D pantalla : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * desenfoque;
	vec4 suma = vec4(0.0);
	// Blur gaussiano sencillo de 9 muestras.
	suma += texture(pantalla, SCREEN_UV + vec2(-px.x, -px.y)) * 0.0625;
	suma += texture(pantalla, SCREEN_UV + vec2( 0.0,  -px.y)) * 0.125;
	suma += texture(pantalla, SCREEN_UV + vec2( px.x, -px.y)) * 0.0625;
	suma += texture(pantalla, SCREEN_UV + vec2(-px.x,  0.0 )) * 0.125;
	suma += texture(pantalla, SCREEN_UV) * 0.25;
	suma += texture(pantalla, SCREEN_UV + vec2( px.x,  0.0 )) * 0.125;
	suma += texture(pantalla, SCREEN_UV + vec2(-px.x,  px.y)) * 0.0625;
	suma += texture(pantalla, SCREEN_UV + vec2( 0.0,   px.y)) * 0.125;
	suma += texture(pantalla, SCREEN_UV + vec2( px.x,  px.y)) * 0.0625;

	vec3 col = mix(suma.rgb, tinte.rgb, oscurecer);
	COLOR = vec4(col, 1.0);
}
