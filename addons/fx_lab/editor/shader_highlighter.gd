@tool
extends RefCounted
## Colores para el lenguaje de shaders de Godot en el CodeEdit.

const KEYWORDS := ["shader_type", "render_mode", "uniform", "varying", "const", "void", "return", "if", "else", "for", "while",
	"do", "break", "continue", "discard", "switch", "case", "default", "in", "out", "inout", "struct", "global", "instance",
	"group_uniforms", "lowp", "mediump", "highp", "true", "false"]
const TYPES := ["float", "int", "uint", "bool", "vec2", "vec3", "vec4", "ivec2", "ivec3", "ivec4", "uvec2", "uvec3", "uvec4",
	"bvec2", "bvec3", "bvec4", "mat2", "mat3", "mat4", "sampler2D", "isampler2D", "usampler2D", "sampler2DArray",
	"sampler3D", "samplerCube", "canvas_item", "spatial", "particles", "sky", "fog"]
const BUILTINS := ["TIME", "UV", "UV2", "COLOR", "TEXTURE", "TEXTURE_PIXEL_SIZE", "SCREEN_UV", "SCREEN_PIXEL_SIZE", "FRAGCOORD",
	"VERTEX", "NORMAL", "ALBEDO", "ALPHA", "EMISSION", "ROUGHNESS", "METALLIC", "POINT_COORD", "AT_LIGHT_PASS",
	"MODEL_MATRIX", "CANVAS_MATRIX", "SCREEN_MATRIX", "PI", "TAU", "E", "INSTANCE_CUSTOM", "VIEWPORT_SIZE", "LIGHT", "SHADOW_MODULATE"]
const FUNCS := ["texture", "textureLod", "texelFetch", "mix", "clamp", "smoothstep", "step", "sin", "cos", "tan", "abs", "floor",
	"ceil", "fract", "mod", "min", "max", "pow", "sqrt", "exp", "log", "length", "distance", "dot", "cross", "normalize",
	"reflect", "refract", "sign", "atan", "asin", "acos", "radians", "degrees", "inversesqrt", "round", "trunc",
	"hint_range", "source_color", "hint_screen_texture", "hint_default_white", "hint_default_black", "filter_nearest",
	"filter_linear", "filter_linear_mipmap", "filter_nearest_mipmap", "repeat_enable", "repeat_disable", "hint_normal"]

static func create() -> CodeHighlighter:
	var h := CodeHighlighter.new()
	var t := EditorInterface.get_editor_settings()
	var c_kw: Color = t.get_setting("text_editor/theme/highlighting/keyword_color")
	var c_ty: Color = t.get_setting("text_editor/theme/highlighting/base_type_color")
	var c_fn: Color = t.get_setting("text_editor/theme/highlighting/function_color")
	var c_mem: Color = t.get_setting("text_editor/theme/highlighting/member_variable_color")
	h.number_color = t.get_setting("text_editor/theme/highlighting/number_color")
	h.symbol_color = t.get_setting("text_editor/theme/highlighting/symbol_color")
	h.function_color = c_fn
	h.member_variable_color = c_mem
	for k in KEYWORDS:
		h.add_keyword_color(k, c_kw)
	for k in TYPES:
		h.add_keyword_color(k, c_ty)
	for k in BUILTINS:
		h.add_keyword_color(k, Color(0.95, 0.6, 0.85))
	for k in FUNCS:
		h.add_keyword_color(k, c_fn)
	var cc: Color = t.get_setting("text_editor/theme/highlighting/comment_color")
	h.add_color_region("//", "", cc, true)
	h.add_color_region("/*", "*/", cc, false)
	h.add_color_region("#", "", t.get_setting("text_editor/theme/highlighting/keyword_color"), true)
	return h
