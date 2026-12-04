shader_type canvas_item;
// "Desgarro del código": glitch agresivo que lee la pantalla y la rompe en
// bloques, con separación de color RGB y rasgado horizontal. Controla "fuerza".

uniform float fuerza : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D pantalla : hint_screen_texture, filter_nearest;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = floor(TIME * 20.0);

	// Rasgado por bandas horizontales: cada banda se desplaza al azar.
	float banda = floor(uv.y * 24.0);
	float salto = (rand(vec2(banda, t)) - 0.5) * fuerza * 0.3;
	// Solo algunas bandas se rompen (más cuanto mayor la fuerza).
	if (rand(vec2(banda, t + 1.0)) < fuerza) {
		uv.x += salto;
	}

	// Bloques que se desplazan (datamosh).
	vec2 bloque = floor(uv * 12.0);
	if (rand(bloque + t) < fuerza * 0.4) {
		uv += (vec2(rand(bloque), rand(bloque.yx)) - 0.5) * fuerza * 0.15;
	}

	// Separación de color RGB (aberración agresiva).
	float sep = fuerza * 0.02;
	float r = texture(pantalla, uv + vec2(sep, 0.0)).r;
	float g = texture(pantalla, uv).g;
	float b = texture(pantalla, uv - vec2(sep, 0.0)).b;
	vec3 col = vec3(r, g, b);

	// Líneas de ruido blanco encima (como datos corruptos).
	if (rand(vec2(uv.y * 100.0, t)) < fuerza * 0.15) {
		col = mix(col, vec3(rand(uv + t)), 0.6);
	}

	COLOR = vec4(col, 1.0);
}
