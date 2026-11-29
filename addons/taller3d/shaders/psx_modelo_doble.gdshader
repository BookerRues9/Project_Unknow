// Material de los modelos del Taller 3D: vértices que tiemblan como en PS1,
// texturas "afines" (que se deforman) opcionales, colores por vértice y brillo.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D textura : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform float resolucion_jitter : hint_range(0.0, 640.0) = 160.0;
uniform bool textura_afin = true;
uniform float brillo_propio : hint_range(0.0, 2.0) = 0.0;

varying vec3 uv_afin;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (resolucion_jitter > 0.0) {
		vec2 res = vec2(resolucion_jitter * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, resolucion_jitter);
		clip.xy = floor(clip.xy / clip.w * res * 0.5) / (res * 0.5) * clip.w;
	}
	POSITION = clip;
	uv_afin = vec3(UV * clip.w, clip.w);
}

void fragment() {
	vec2 uv = textura_afin ? uv_afin.xy / uv_afin.z : UV;
	vec4 t = texture(textura, uv);
	ALBEDO = t.rgb * COLOR.rgb;
	EMISSION = ALBEDO * brillo_propio;
}
