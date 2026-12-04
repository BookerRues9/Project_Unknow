shader_type sky;
// Cielo distorsionado y psicodélico para el jefe. Controla "intensidad" (0-1).

uniform float intensidad : hint_range(0.0, 1.0) = 0.0;
uniform vec3 color_a : source_color = vec3(0.4, 0.1, 0.5);
uniform vec3 color_b : source_color = vec3(0.1, 0.3, 0.6);
uniform float velocidad = 0.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
			   mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

void sky() {
	vec2 uv = EYEDIR.xz / (abs(EYEDIR.y) + 0.3);
	float t = TIME * velocidad;
	// Ondas que se retuercen más cuanto mayor es la intensidad
	float warp = sin(uv.x * 4.0 + t) * cos(uv.y * 4.0 - t) * intensidad;
	uv += warp * 0.5;
	float n = noise(uv * 3.0 + t) * 0.6 + noise(uv * 7.0 - t) * 0.4;
	vec3 cielo_base = mix(color_a, color_b, EYEDIR.y * 0.5 + 0.5);
	vec3 distorsion = mix(color_a, color_b, n);
	COLOR = mix(cielo_base, distorsion, intensidad);
}
