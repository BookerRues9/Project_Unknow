shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// 0 = intacto, 1 = borrado por completo
uniform float progreso : hint_range(0.0, 1.0) = 0.0;

uniform vec4 color : source_color = vec4(0.6, 0.6, 0.65, 1.0);
uniform sampler2D textura : source_color, hint_default_white;
uniform bool usar_textura = false;

// 0 = direccional (desde un lado), 1 = radial (desde un punto)
uniform int modo = 0;
// Dirección desde la que empieza el borrado. (0,-1,0) = de abajo hacia arriba.
uniform vec3 eje = vec3(0.0, -1.0, 0.0);
uniform vec3 centro = vec3(0.0);
// Tamaño del objeto en esa dirección (para que el frente recorra todo).
uniform float extension = 2.0;

uniform float ruido_escala = 5.0;
uniform float ruido_fuerza = 0.35;
uniform float borde = 0.06;
uniform vec4 color_borde : source_color = vec4(0.9, 0.85, 0.7, 1.0);
uniform float brillo_borde = 2.0;

varying vec3 vpos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0,0,0)), hash(i + vec3(1,0,0)), f.x),
				   mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
				   mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	vpos = VERTEX;
}

void fragment() {
	float d;
	if (modo == 0) {
		d = dot(vpos, normalize(eje)) / max(extension, 0.001) + 0.5;
	} else {
		d = length(vpos - centro) / max(extension, 0.001);
	}
	d = clamp(d, 0.0, 1.0);

	float n = (vnoise(vpos * ruido_escala) - 0.5) * ruido_fuerza;
	float umbral = d + n;                       // menor umbral = se borra primero
	float frente = progreso * (1.0 + ruido_fuerza);

	if (umbral < frente) {
		discard;                                // ya borrado
	}

	vec4 base = color;
	if (usar_textura) {
		base *= texture(textura, UV);
	}
	ALBEDO = base.rgb;
	ALPHA = base.a;

	// Borde encendido justo en el frente del borrado
	float e = 1.0 - smoothstep(frente, frente + borde, umbral);
	ALBEDO = mix(ALBEDO, color_borde.rgb, e * 0.6);
	EMISSION = color_borde.rgb * e * brillo_borde;
}
