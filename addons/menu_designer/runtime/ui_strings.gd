@tool
class_name UIStrings
extends RefCounted
## Textos del juego leídos de JSON: res://lang/es.json, res://lang/en.json...
##
##   { "menu": { "play": "Jugar", "quit": "Salir" }, "hud.coins": "Monedas: {n}" }
##
## Las claves anidadas se aplanan: "menu.play". Uso:
##   UIStrings.set_language("es")
##   UIStrings.t("menu.play")              -> "Jugar"
##   UIStrings.t("hud.coins", {"n": 5})     -> "Monedas: 5"
## Funciona también si los JSON están dentro de un paquete .gpak.

class Events extends RefCounted:
	signal language_changed(code: String)

static var events := Events.new()
static var directory := "res://lang"
static var fallback_language := "en"
static var language := ""

static var _tables := {}
static var _loaded := false

static func load_all(dir: String = "") -> void:
	if dir != "":
		directory = dir
	_tables.clear()
	_loaded = true
	for f in _list_json(directory):
		var code: String = f.get_basename()
		var parsed = JSON.parse_string(_read(directory.path_join(f)))
		if typeof(parsed) == TYPE_DICTIONARY:
			var flat := {}
			_flatten(parsed, "", flat)
			_tables[code] = flat
		else:
			push_warning("UIStrings: %s no es un JSON válido" % f)
	if language == "" or not _tables.has(language):
		var sys := OS.get_locale_language()
		language = sys if _tables.has(sys) else (fallback_language if _tables.has(fallback_language) else (_tables.keys()[0] if _tables.size() > 0 else ""))

static func reload() -> void:
	load_all(directory)
	events.language_changed.emit(language)

static func set_language(code: String) -> void:
	_ensure()
	language = code
	events.language_changed.emit(code)

static func available_languages() -> PackedStringArray:
	_ensure()
	var out := PackedStringArray(_tables.keys())
	out.sort()
	return out

static func has_key(key: String) -> bool:
	_ensure()
	return _tables.get(language, {}).has(key) or _tables.get(fallback_language, {}).has(key)

## Todas las claves conocidas (de todos los idiomas).
static func keys() -> PackedStringArray:
	_ensure()
	var seen := {}
	for t in _tables.values():
		for k in t.keys():
			seen[k] = true
	var out := PackedStringArray(seen.keys())
	out.sort()
	return out

## Traduce una clave. Si no existe, devuelve la clave tal cual (así también
## puedes escribir texto literal en el editor).
static func t(key: String, args: Dictionary = {}) -> String:
	if key == "":
		return ""
	_ensure()
	var text = _tables.get(language, {}).get(key)
	if text == null:
		text = _tables.get(fallback_language, {}).get(key, key)
	text = str(text)
	if not args.is_empty():
		text = text.format(args)
	return text

## Guarda/actualiza una clave en el JSON de un idioma (lo usa el editor).
static func set_text(code: String, key: String, value: String) -> Error:
	_ensure()
	if not _tables.has(code):
		_tables[code] = {}
	_tables[code][key] = value
	var path := directory.path_join(code + ".json")
	var data = JSON.parse_string(_read(path)) if FileAccess.file_exists(path) else {}
	if typeof(data) != TYPE_DICTIONARY:
		data = {}
	# Si ya existe como clave anidada se respeta; si no, se guarda plana.
	var parts := key.split(".")
	var node = data
	var nested := true
	for i in parts.size() - 1:
		if typeof(node) == TYPE_DICTIONARY and node.has(parts[i]) and typeof(node[parts[i]]) == TYPE_DICTIONARY:
			node = node[parts[i]]
		else:
			nested = false
			break
	if nested and parts.size() > 1:
		node[parts[-1]] = value
	else:
		data[key] = value
	DirAccess.make_dir_recursive_absolute(directory)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t", false))
	f.close()
	return OK

static func _ensure() -> void:
	if not _loaded:
		load_all()

static func _flatten(d: Dictionary, prefix: String, out: Dictionary) -> void:
	for k in d:
		var key: String = prefix + str(k)
		if typeof(d[k]) == TYPE_DICTIONARY:
			_flatten(d[k], key + ".", out)
		else:
			out[key] = str(d[k])

# --- Acceso a archivos (usa GPAK si está instalado) ---

static func _gpak():
	if ResourceLoader.exists("res://addons/gpak/gpak.gd"):
		return load("res://addons/gpak/gpak.gd")
	return null

static func _read(path: String) -> String:
	var g = _gpak()
	if g:
		return g.read_text(path)
	return FileAccess.get_file_as_string(path)

static func _list_json(dir: String) -> PackedStringArray:
	var g = _gpak()
	if g:
		return g.list_dir(dir, "json")
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d:
		for f in d.get_files():
			if f.get_extension().to_lower() == "json":
				out.append(f)
	return out
