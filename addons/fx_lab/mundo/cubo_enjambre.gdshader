shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float brillo = 1.4;
uniform bool mirar_camara = false;
uniform sampler2D textura : filter_nearest, source_color;
uniform bool usar_textura = false;
void vertex() {
	if (mirar_camara) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (usar_textura) {
		vec4 t = texture(textura, UV);
		if (t.a < 0.5) discard;
		c *= t.rgb;
	}
	ALBEDO = c * (c.r + c.g + c.b > 0.05 ? brillo : 1.0);
}
