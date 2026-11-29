@tool
class_name UIPlatform
extends RefCounted
## Detecta la plataforma actual y decide qué elementos de menú se muestran.
##
## Etiquetas: mobile, android, ios, desktop, windows, linux, macos, web,
## console, switch, playstation, xbox, touch.
## En un elemento, "platforms": ["mobile"] = solo móvil;
## ["!console"] = en todas menos consola; [] = en todas.
##
## Consolas: Godot no trae etiquetas de consola. Agrega la etiqueta como
## "Custom feature" en el preset de exportación (p. ej. "console" y "switch").

const GROUPS := {
	"mobile": ["android", "ios"],
	"desktop": ["windows", "linux", "macos"],
	"console": ["switch", "playstation", "xbox"],
}

## Nombres para el editor, en orden de presentación.
const LABELS := {
	"mobile": "Móvil (todos)", "android": "Android", "ios": "iOS",
	"desktop": "PC (todos)", "windows": "Windows", "linux": "Linux", "macos": "macOS",
	"console": "Consola (todas)", "switch": "Switch", "playstation": "PlayStation", "xbox": "Xbox",
	"web": "Web", "touch": "Pantalla táctil",
}

## Plataformas que se pueden previsualizar en el editor.
const PREVIEWS := ["windows", "linux", "macos", "android", "ios", "switch", "playstation", "xbox", "web"]

## Si no está vacío, reemplaza la detección (vista previa del editor o pruebas).
static var override_tags := PackedStringArray()

static var _cached := PackedStringArray()

static func current_tags() -> PackedStringArray:
	if not override_tags.is_empty():
		return override_tags
	if not _cached.is_empty():
		return _cached
	var t := PackedStringArray()
	for f in ["android", "ios", "windows", "macos", "web"]:
		if OS.has_feature(f):
			t.append(f)
	if OS.has_feature("linuxbsd"):
		t.append("linux")
	if OS.has_feature("web_android"):
		t.append("android")
	if OS.has_feature("web_ios"):
		t.append("ios")
	# Etiquetas personalizadas de exportación para consolas
	for f in ["console", "switch", "playstation", "ps4", "ps5", "xbox"]:
		if OS.has_feature(f):
			t.append("playstation" if f.begins_with("ps") else f)
	_add_groups(t)
	if DisplayServer.is_touchscreen_available():
		t.append("touch")
	_cached = t
	return t

## Etiquetas completas para previsualizar una plataforma (p. ej. "android").
static func tags_for(platform: String) -> PackedStringArray:
	var t := PackedStringArray([platform])
	_add_groups(t)
	if "mobile" in t:
		t.append("touch")
	return t

static func _add_groups(t: PackedStringArray) -> void:
	for g in GROUPS:
		for p in GROUPS[g]:
			if p in t and not g in t:
				t.append(g)

## true si un elemento con esta lista de plataformas debe mostrarse.
static func matches(platforms: Array, tags: PackedStringArray = PackedStringArray()) -> bool:
	if platforms.is_empty():
		return true
	if tags.is_empty():
		tags = current_tags()
	var has_positive := false
	var positive_hit := false
	for p in platforms:
		var s := str(p)
		if s.begins_with("!"):
			if s.substr(1) in tags:
				return false
		else:
			has_positive = true
			if s in tags:
				positive_hit = true
	return positive_hit or not has_positive

static func is_mobile() -> bool:
	return "mobile" in current_tags()

static func is_console() -> bool:
	return "console" in current_tags()

static func uses_touch() -> bool:
	return "touch" in current_tags()
