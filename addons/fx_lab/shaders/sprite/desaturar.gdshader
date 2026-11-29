// @nombre: Gris / desactivado
// @tipo: sprite
// @desc: Quita el color y oscurece (botones bloqueados, objetos usados, recuerdos).
shader_type canvas_item;

uniform float cantidad : hint_range(0.0, 1.0) = 1.0;
uniform float oscurecer : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(t.rgb, vec3(l), cantidad) * (1.0 - oscurecer * cantidad), t.a);
}
