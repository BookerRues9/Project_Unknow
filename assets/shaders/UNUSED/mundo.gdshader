shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D texture_albedo : source_color, filter_nearest, repeat_enable;
uniform float jitter_resolution : hint_range(64.0, 640.0) = 160.0;
uniform bool enable_vertex_jitter = true;

void vertex() {
	// Transformamos el vértice a coordenadas de clip (pantalla)
	vec4 clip_position = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	
	if (enable_vertex_jitter) {
		// Aplicamos el ajuste de rejilla (Vertex Snapping / Jitter de PS1)
		// Multiplicamos y dividimos por la resolución simulada
		clip_position.xy = floor(clip_position.xy / clip_position.w * jitter_resolution) / jitter_resolution * clip_position.w;
	}
	
	POSITION = clip_position;
}

void fragment() {
	vec4 albedo_tex = texture(texture_albedo, UV);
	ALBEDO = albedo_tex.rgb;
	ALPHA = albedo_tex.a;
}