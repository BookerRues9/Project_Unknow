shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, blend_mix;
// Desvanece el objeto. Controla "desvanecer" de 0 (visible) a 1 (invisible).
// Simple y predecible: ponlo como material (o material_override) del objeto.

// 0 = objeto entero, 1 = totalmente desvanecido
uniform float desvanecer : hint_range(0.0, 1.0) = 0.0;

uniform vec4 color : source_color = vec4(0.7, 0.7, 0.75, 1.0);
uniform sampler2D textura : source_color, hint_default_white;
uniform bool usar_textura = false;

// Borde irregular al desvanecer (0 = fundido liso, más = más "deshecho")
uniform float ruido_borde : hint_range(0.0, 1.0) = 0.4;
uniform float ruido_escala = 8.0;
// Color encendido en el borde del desvanecido (como papel quemándose)
uniform vec4 color_borde : source_color = vec4(0.9, 0.85, 0.7, 1.0);
uniform float brillo_borde : hint_range(0.0, 4.0) = 1.5;
uniform bool sin_luz = false;   // true = colores planos (unshaded)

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
	return mix(mix(mix(hash(i+vec3(0,0,0)), hash(i+vec3(1,0,0)), f.x),
				   mix(hash(i+vec3(0,1,0)), hash(i+vec3(1,1,0)), f.x), f.y),
			   mix(mix(hash(i+vec3(0,0,1)), hash(i+vec3(1,0,1)), f.x),
				   mix(hash(i+vec3(0,1,1)), hash(i+vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	vpos = VERTEX;
}

void fragment() {
	vec4 base = color;
	if (usar_textura) {
		base *= texture(textura, UV);
	}

	// Umbral de desvanecido: con ruido, los píxeles se van a distinto ritmo.
	float n = (vnoise(vpos * ruido_escala) - 0.5) * ruido_borde;
	float corte = desvanecer + n;

	if (corte > 0.5) {
		discard;   // ya desvanecido
	}

	ALBEDO = base.rgb;
	ALPHA = base.a * (1.0 - smoothstep(0.35, 0.5, corte));

	// Borde encendido justo donde se está desvaneciendo
	float e = smoothstep(0.3, 0.5, corte);
	EMISSION = color_borde.rgb * e * brillo_borde;

	if (sin_luz) {
		EMISSION += base.rgb;   // se ve plano, sin sombras
	}
}
