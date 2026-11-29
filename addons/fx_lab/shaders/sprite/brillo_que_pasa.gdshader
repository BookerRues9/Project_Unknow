// @nombre: Brillo que pasa
// @tipo: sprite
// @desc: Una franja de luz que cruza el sprite o el botón cada cierto tiempo (UI, objetos raros, monedas).
shader_type canvas_item;

uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 0.6);
uniform float ancho : hint_range(0.01, 0.5) = 0.12;
uniform float angulo : hint_range(-1.0, 1.0) = 0.4;
uniform float cada_segundos : hint_range(0.3, 10.0) = 2.0;
uniform float duracion : hint_range(0.1, 3.0) = 0.6;

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	float ciclo = mod(TIME, cada_segundos) / duracion;
	float pos = mix(-0.5, 1.5, ciclo);
	float d = abs(UV.x + UV.y * angulo - pos);
	float franja = (1.0 - smoothstep(0.0, ancho, d)) * step(ciclo, 1.0);
	COLOR = vec4(t.rgb + color.rgb * franja * color.a, t.a);
}
