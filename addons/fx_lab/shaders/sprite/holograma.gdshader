// @nombre: Holograma
// @tipo: sprite
// @desc: Tinte azul, líneas que suben y parpadeo. Para mensajes, fantasmas o tecnología.
shader_type canvas_item;

uniform vec4 tinte : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float lineas : hint_range(10.0, 400.0) = 120.0;
uniform float velocidad : hint_range(0.0, 10.0) = 2.0;
uniform float parpadeo : hint_range(0.0, 1.0) = 0.2;
uniform float desplazamiento : hint_range(0.0, 0.05) = 0.01;

float azar(float x) { return fract(sin(x * 91.3458) * 47453.5453); }

void fragment() {
	float fila = floor(UV.y * 40.0);
	vec2 uv = UV + vec2((azar(fila + floor(TIME * 10.0)) - 0.5) * desplazamiento, 0.0);
	vec4 t = texture(TEXTURE, uv) * COLOR;
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	float s = 0.6 + 0.4 * sin((UV.y + TIME * velocidad * 0.1) * lineas);
	float f = 1.0 - parpadeo * step(0.92, azar(floor(TIME * 20.0)));
	COLOR = vec4(tinte.rgb * (l * 0.7 + 0.5) * s, t.a * 0.85 * f);
}
