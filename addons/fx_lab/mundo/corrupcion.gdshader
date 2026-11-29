shader_type spatial;
// Corrupción en cuadritos (v2): colores, formas y animación configurables.
// Lo usan ZonaCorrupta3D (muro) y CorrupcionMalla3D (encima de cualquier malla).
// También puedes ponerlo tú como "Material Overlay" de cualquier MeshInstance3D.
render_mode unshaded, cull_disabled, shadows_disabled;

group_uniforms Colores;
uniform int num_colores : hint_range(1, 4) = 2;
uniform vec4 color_1 : source_color = vec4(1.0, 0.1, 0.45, 1.0);
uniform vec4 color_2 : source_color = vec4(0.1, 1.0, 0.9, 1.0);
uniform vec4 color_3 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 color_4 : source_color = vec4(0.5, 0.2, 1.0, 1.0);
/** 0 = al azar, 1 = degradado por altura, 2 = ciclo en el tiempo, 3 = azar que cambia */
uniform int modo_color : hint_range(0, 3) = 3;
uniform vec4 color_vacio : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float vacio : hint_range(0.0, 1.0) = 0.45;
uniform float brillo : hint_range(0.0, 4.0) = 1.4;
uniform float variacion_brillo : hint_range(0.0, 1.0) = 0.4;
uniform float pulso : hint_range(0.0, 1.0) = 0.0;
uniform float pulso_vel = 3.0;
uniform float altura_degradado = 3.0;

group_uniforms Forma;
/** 0 cuadrado, 1 círculo, 2 rombo, 3 cruz, 4 barras horiz., 5 barras vert., 6 marco, 7 textura */
uniform int forma : hint_range(0, 7) = 0;
uniform float tam_celda = 0.2;
uniform vec2 proporcion = vec2(1.0, 1.0);
uniform float relleno : hint_range(0.1, 1.0) = 1.0;
uniform float borde_celda : hint_range(0.0, 0.45) = 0.08;
uniform float oscuridad_borde : hint_range(0.0, 1.0) = 0.75;
uniform float celdas_grandes : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D textura_forma : filter_nearest, source_color;
uniform int cuadros_x : hint_range(1, 16) = 1;
uniform int cuadros_y : hint_range(1, 16) = 1;
uniform bool textura_con_color = false;

group_uniforms Animacion;
/** 0 enjambre, 1 desplazar, 2 lluvia, 3 rasgado, 4 quieto */
uniform int movimiento : hint_range(0, 4) = 0;
uniform float velocidad : hint_range(0.0, 30.0) = 6.0;
uniform float parpadeo : hint_range(0.0, 1.0) = 0.12;
uniform float deriva = 0.5;
uniform float tam_grupo = 5.0;
uniform vec3 direccion = vec3(0.0, -1.0, 0.0);
uniform float onda : hint_range(0.0, 1.0) = 0.0;
uniform float onda_vel = 2.0;
uniform float onda_largo = 2.0;
uniform float respirar : hint_range(0.0, 1.0) = 0.0;
uniform float respirar_vel = 1.0;

group_uniforms Area;
uniform float cantidad : hint_range(0.0, 1.0) = 0.7;
uniform float progreso : hint_range(0.0, 1.0) = 0.0;
uniform bool usar_centro = false;
uniform vec3 centro = vec3(0.0);
uniform float radio = 3.0;
uniform float suavidad = 1.5;

varying vec3 wpos;
varying vec3 wnorm;

float h(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 pick_color(vec3 c, float paso) {
	float k;
	if (modo_color == 1) {
		k = clamp((floor(wpos.y / (tam_celda * proporcion.y)) * tam_celda * proporcion.y - centro.y) / max(0.01, altura_degradado) + 0.5, 0.0, 0.999);
		k += (h(c + 2.2) - 0.5) * 0.15;
	} else if (modo_color == 2) {
		k = fract(TIME * 0.25 + h(c) * 0.15);
	} else if (modo_color == 3) {
		k = h(c + paso * 0.173);
	} else {
		k = h(c + 7.7);
	}
	int i = int(clamp(k, 0.0, 0.999) * float(num_colores));
	if (modo_color == 1 || modo_color == 2) {
		// degradado suave entre colores
		float x = clamp(k, 0.0, 0.999) * float(num_colores - 1);
		int a = int(floor(x));
		vec3 cols[4] = vec3[4](color_1.rgb, color_2.rgb, color_3.rgb, color_4.rgb);
		return num_colores == 1 ? color_1.rgb : mix(cols[a], cols[min(a + 1, num_colores - 1)], floor(fract(x) * 4.0) / 4.0);
	}
	if (i == 0) return color_1.rgb;
	if (i == 1) return color_2.rgb;
	if (i == 2) return color_3.rgb;
	return color_4.rgb;
}

// ¿El punto f (0..1 dentro de la celda) está dentro de la forma?
float dentro_forma(vec2 f, vec3 c) {
	vec2 p = (f - 0.5) / max(relleno, 0.001);
	if (abs(p.x) > 0.5 || abs(p.y) > 0.5) return 0.0;
	if (forma == 1) return step(length(p), 0.5);
	if (forma == 2) return step(abs(p.x) + abs(p.y), 0.5);
	if (forma == 3) return max(step(abs(p.x), 0.17), step(abs(p.y), 0.17));
	if (forma == 4) return step(abs(p.y), 0.2);
	if (forma == 5) return step(abs(p.x), 0.2);
	if (forma == 6) return 1.0 - step(abs(p.x), 0.28) * step(abs(p.y), 0.28);
	if (forma == 7) {
		float n = float(cuadros_x * cuadros_y);
		float fr = floor(h(c + 3.3) * n);
		vec2 celda_tex = vec2(mod(fr, float(cuadros_x)), floor(fr / float(cuadros_x)));
		vec2 uv = (celda_tex + vec2(p.x + 0.5, 0.5 - p.y)) / vec2(float(cuadros_x), float(cuadros_y));
		return texture(textura_forma, uv).a;
	}
	return 1.0;
}

void fragment() {
	float paso = floor(TIME * velocidad);
	vec3 escala = tam_celda * vec3(proporcion.x, proporcion.y, proporcion.x);
	vec3 q = wpos / escala;
	vec3 c0 = floor(q); // celda sin mover (para el área)

	if (movimiento == 0) {
		vec3 grupo = floor(q / tam_grupo);
		float tg = floor(TIME * deriva * 2.0 + h(grupo) * 7.0);
		vec3 dir = vec3(h(grupo + tg), h(grupo + tg + 1.7), h(grupo + tg + 3.1)) - 0.5;
		q += floor(dir * 6.0 * deriva + 0.5);
	} else if (movimiento == 1) {
		q -= direccion * TIME * deriva * 4.0;
	} else if (movimiento == 2) {
		float col = h(vec3(floor(q.x), 0.0, floor(q.z)));
		q.y += TIME * deriva * 6.0 * (0.4 + col);
	} else if (movimiento == 3) {
		float fila = floor(q.y);
		float tiron = step(h(vec3(fila, paso, 1.0)), 0.25 * deriva + 0.05);
		q.x += tiron * floor((h(vec3(fila, paso, 2.0)) - 0.5) * 12.0);
	}

	vec3 c = floor(q);
	vec3 n = abs(wnorm);
	vec2 f = n.x > n.y && n.x > n.z ? fract(q.zy) : (n.y > n.z ? fract(q.xz) : fract(q.xy));
	if (celdas_grandes > 0.0) {
		vec3 c2 = floor(q * 0.5);
		if (h(c2 + 1.9) < celdas_grandes) {
			c = c2 * 2.0;
			vec3 q2 = q * 0.5;
			f = n.x > n.y && n.x > n.z ? fract(q2.zy) : (n.y > n.z ? fract(q2.xz) : fract(q2.xy));
		}
	}

	float m = cantidad;
	m += respirar * 0.5 * sin(TIME * respirar_vel * 6.2831 + h(c) * 0.5);
	if (onda > 0.0) {
		float d = usar_centro ? distance(c0 * escala, centro) : c0.y * escala.y;
		m += onda * (sin(d / max(onda_largo, 0.01) * 6.2831 - TIME * onda_vel * 6.2831) * 0.5);
	}
	if (usar_centro) {
		float d2 = distance(c0 * escala, centro);
		m *= 1.0 - smoothstep(radio - suavidad, radio, d2 + h(c + 4.2) * suavidad);
	}
	float visible = step(h(c), m);
	visible *= step(parpadeo, h(c + paso * 0.731 + 0.5));
	visible *= step(progreso, h(c + 9.37) * 0.999);
	visible *= dentro_forma(f, c);
	if (visible < 0.5) {
		discard;
	}

	vec3 col;
	bool es_vacio = h(c + 5.1) < vacio;
	if (es_vacio) {
		col = color_vacio.rgb;
	} else {
		col = pick_color(c, paso);
		col *= brillo * (1.0 - variacion_brillo + variacion_brillo * h(c + paso));
		col *= 1.0 + pulso * sin(TIME * pulso_vel * 6.2831 + h(c) * 3.0);
	}
	if (forma == 7 && textura_con_color) {
		vec2 p = (f - 0.5) / max(relleno, 0.001);
		float nn = float(cuadros_x * cuadros_y);
		float fr = floor(h(c + 3.3) * nn);
		vec2 ct = vec2(mod(fr, float(cuadros_x)), floor(fr / float(cuadros_x)));
		vec2 uv = (ct + vec2(p.x + 0.5, 0.5 - p.y)) / vec2(float(cuadros_x), float(cuadros_y));
		col = texture(textura_forma, uv).rgb * (es_vacio ? 0.0 : brillo);
	}
	if (forma == 0 || forma == 6) {
		vec2 g = (f - 0.5) / max(relleno, 0.001) + 0.5;
		float b = step(g.x, borde_celda) + step(1.0 - borde_celda, g.x) + step(g.y, borde_celda) + step(1.0 - borde_celda, g.y);
		col = mix(col, col * (1.0 - oscuridad_borde), clamp(b, 0.0, 1.0));
	}
	ALBEDO = col;
}
