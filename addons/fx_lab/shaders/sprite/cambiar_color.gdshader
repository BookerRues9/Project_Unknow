// @nombre: Cambiar tono
// @tipo: sprite
// @desc: Gira el color (variantes de enemigos, equipos, poderes) sin hacer otro sprite.
shader_type canvas_item;

uniform float tono : hint_range(0.0, 1.0) = 0.3;
uniform float saturacion : hint_range(0.0, 2.0) = 1.0;
uniform float brillo : hint_range(0.0, 2.0) = 1.0;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV) * COLOR;
	vec3 h = rgb2hsv(t.rgb);
	h.x = fract(h.x + tono);
	h.y *= saturacion;
	h.z *= brillo;
	COLOR = vec4(hsv2rgb(h), t.a);
}
