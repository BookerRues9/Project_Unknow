shader_type particles;
// Cuadritos sueltos de ZonaCorrupta3D (v2).
render_mode disable_velocity;

uniform vec3 caja = vec3(2.0, 2.5, 0.6);
/** 0 enjambre, 1 orbitar, 2 caer, 3 subir, 4 tormenta, 5 quietos con tirones */
uniform int modo = 0;
uniform float velocidad = 1.0;
uniform float tam_min = 0.04;
uniform float tam_max = 0.14;
uniform float saltos = 10.0;
uniform float parpadeo : hint_range(0.0, 1.0) = 0.08;
uniform float dispersion = 0.0;
uniform float aparicion = 1.0;
uniform bool girar = false;
uniform int num_colores = 2;
uniform vec4 color_1 : source_color = vec4(1.0, 0.1, 0.45, 1.0);
uniform vec4 color_2 : source_color = vec4(0.1, 1.0, 0.9, 1.0);
uniform vec4 color_3 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 color_4 : source_color = vec4(0.5, 0.2, 1.0, 1.0);
uniform vec4 color_vacio : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float vacio : hint_range(0.0, 1.0) = 0.4;

float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

mat3 rot(vec3 a) {
	float cx = cos(a.x), sx = sin(a.x), cy = cos(a.y), sy = sin(a.y), cz = cos(a.z), sz = sin(a.z);
	mat3 rx = mat3(vec3(1, 0, 0), vec3(0, cx, sx), vec3(0, -sx, cx));
	mat3 ry = mat3(vec3(cy, 0, -sy), vec3(0, 1, 0), vec3(sy, 0, cy));
	mat3 rz = mat3(vec3(cz, sz, 0), vec3(-sz, cz, 0), vec3(0, 0, 1));
	return rz * ry * rx;
}

void start() {
	CUSTOM = vec4(0.0);
}

void process() {
	float i = float(INDEX) + 1.0;
	float t = TIME * velocidad;
	vec3 base = (vec3(h(i), h(i + 1.7), h(i + 3.1)) - 0.5) * caja;
	vec3 pos = base;
	if (modo == 0) {
		vec3 orb = vec3(sin(t * (0.6 + h(i + 5.0)) + i * 1.3), sin(t * (0.8 + h(i + 6.0)) * 1.3 + i * 1.7), cos(t * (0.7 + h(i + 7.0)) + i * 2.3)) * caja * 0.22;
		vec3 corriente = vec3(sin(t * 0.45 + base.y), sin(t * 0.3) * 0.5, cos(t * 0.37 + base.x)) * caja * 0.18;
		pos = clamp(base + orb + corriente, -caja * 0.5, caja * 0.5);
	} else if (modo == 1) {
		float r = length(base.xz) + 0.3;
		float a = atan(base.z, base.x) + t * (0.5 + h(i + 4.0)) / r;
		pos = vec3(cos(a) * r, base.y + sin(t + i) * 0.1, sin(a) * r);
	} else if (modo == 2 || modo == 3) {
		float s = (modo == 2 ? -1.0 : 1.0);
		float y = fract(h(i + 2.0) + s * t * (0.15 + 0.2 * h(i + 8.0)));
		pos.y = (y - 0.5) * caja.y;
	} else if (modo == 4) {
		vec3 caos = vec3(sin(t * 3.1 + i), sin(t * 2.7 + i * 2.0), sin(t * 3.7 + i * 3.0));
		pos = clamp(base + caos * caja * 0.35, -caja * 0.6, caja * 0.6);
	}
	float st = floor(TIME * saltos);
	pos += (vec3(h(i + st), h(i + st + 1.0), h(i + st + 2.0)) - 0.5) * (modo == 5 ? 0.25 : 0.06);
	vec3 fuera = normalize(base + vec3(0.001, 0.3, 0.001));
	pos += fuera * dispersion * dispersion * 5.0 * (0.5 + h(i + 9.0));
	float s = mix(tam_min, tam_max, h(i + 11.0));
	s *= step(parpadeo, h(i + st * 0.37));
	s *= aparicion * (1.0 - dispersion);
	mat3 b = mat3(s);
	if (girar) {
		b = rot(vec3(t * 2.0 + i, t * 1.3 + i * 2.0, h(i) * 6.0)) * s;
	}
	TRANSFORM = mat4(vec4(b[0], 0.0), vec4(b[1], 0.0), vec4(b[2], 0.0), vec4(pos, 1.0));
	float k = h(i + floor(TIME * saltos * 0.3) * 0.11);
	if (k < vacio) {
		COLOR = color_vacio;
	} else {
		int c = int(h(i + 13.0 + floor(TIME * saltos * 0.2)) * float(num_colores));
		COLOR = c == 0 ? color_1 : (c == 1 ? color_2 : (c == 2 ? color_3 : color_4));
	}
	ACTIVE = true;
}
