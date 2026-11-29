// @nombre: Ondular
// @tipo: sprite
// @desc: Mueve el sprite como bandera, agua o fantasma.
shader_type canvas_item;

uniform float amplitud : hint_range(0.0, 0.1) = 0.02;
uniform float frecuencia : hint_range(0.0, 40.0) = 12.0;
uniform float velocidad : hint_range(0.0, 10.0) = 3.0;
uniform bool fijar_abajo = true;

void fragment() {
	float k = fijar_abajo ? (1.0 - UV.y) : 1.0;
	vec2 uv = UV + vec2(sin(UV.y * frecuencia + TIME * velocidad) * amplitud * k, 0.0);
	COLOR = texture(TEXTURE, uv) * COLOR;
}
