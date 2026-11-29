@tool
extends RefCounted
## Construye los .gpak descritos en res://gpak_build.cfg.
## Lo usan el menú del editor (Proyecto > Herramientas) y la línea de comandos.

const F = preload("gpak_format.gd")
const Writer = preload("gpak_writer.gd")

const CONFIG_PATH := "res://gpak_build.cfg"
const KEY_SCRIPT := "res://addons/gpak/gpak_key.gd"

## Archivos que nunca se empacan.
const SKIP_EXT := ["import", "uid", "gdignore", "godot", "cfg", "gpak", "pck", "tmp", "translation", "md"]
## Formatos que Godot solo entiende en el editor (no se pueden leer en el juego).
const EDITOR_ONLY_EXT := ["blend", "fbx", "obj", "dae", "psd", "aseprite", "ase", "kra", "xcf", "exr", "hdr"]

const DEFAULT_CONFIG := """; Configuración de paquetes GPAK
; Cada sección [pack.NOMBRE] genera output_dir/NOMBRE.gpak

[gpak]
; Clave de cifrado. Cámbiala por algo largo y único.
key="%s"
; Carpeta donde se guardan los .gpak
output_dir="res://packs"

[pack.base]
; Carpetas o archivos a incluir
include=["res://assets", "res://scenes"]
; Patrones a excluir (estilo *.psd o res://assets/wip/*)
exclude=["*.import", "res://assets/wip/*"]
compress=true
encrypt=true
; Los scripts .gd: lee la guía antes de activarlo
include_scripts=false
"""

var log_lines: PackedStringArray = []
var warnings: PackedStringArray = []
var packed_files: PackedStringArray = []

static func ensure_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		var key := Marshalls.raw_to_base64(F.random_bytes(24))
		var f := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
		f.store_string(DEFAULT_CONFIG % key)
		f.close()

func build_all(config_path: String = CONFIG_PATH) -> Error:
	log_lines.clear()
	warnings.clear()
	packed_files.clear()
	var cfg := ConfigFile.new()
	var err := cfg.load(config_path)
	if err != OK:
		_log("No se pudo leer %s" % config_path)
		return err
	var key: String = cfg.get_value("gpak", "key", "")
	var out_dir: String = cfg.get_value("gpak", "output_dir", "res://packs")
	var any_encrypted := false
	for section in cfg.get_sections():
		if not section.begins_with("pack."):
			continue
		var name := section.substr(5)
		var opts := {
			"include": cfg.get_value(section, "include", []),
			"exclude": cfg.get_value(section, "exclude", []),
			"compress": cfg.get_value(section, "compress", true),
			"encrypt": cfg.get_value(section, "encrypt", true),
			"include_scripts": cfg.get_value(section, "include_scripts", false),
		}
		if opts.encrypt and key == "":
			_warn("[%s] encrypt=true pero no hay key en [gpak]; se crea sin cifrar" % name)
			opts.encrypt = false
		any_encrypted = any_encrypted or opts.encrypt
		err = build_pack(out_dir.path_join(name + ".gpak"), opts, key if opts.encrypt else "")
		if err != OK:
			return err
	if any_encrypted:
		write_key_script(key)
	return OK

func build_pack(out_path: String, opts: Dictionary, key: String) -> Error:
	var files := PackedStringArray()
	for inc in opts.get("include", []):
		_collect(F.normalize(inc), opts, files)
	var w := Writer.new()
	w.compress = opts.get("compress", true)
	var err := w.open(out_path, key)
	if err != OK:
		_log("No se pudo crear %s (%s)" % [out_path, error_string(err)])
		return err
	var scripts := PackedStringArray()
	for path in files:
		var ext := path.get_extension().to_lower()
		if ext == "gd":
			scripts.append(path)
		if ext in ["tscn", "tres"]:
			# Quitar uid:// de las referencias: en el juego exportado los
			# archivos empacados no están en la caché de UIDs.
			var text := FileAccess.get_file_as_string(path)
			err = w.add_bytes(path, _strip_uids(text).to_utf8_buffer())
		else:
			err = w.add_file(path)
		if err != OK:
			_warn("No se pudo leer %s" % path)
		else:
			packed_files.append(path)
	_check_scripts(scripts)
	w.close()
	var raw := w.get_raw_size()
	var stored := w.get_stored_size()
	_log("%s: %d archivos, %s → %s (%d%%)%s" % [
		out_path.get_file(), w.get_file_count(), String.humanize_size(raw),
		String.humanize_size(stored), int(100.0 * stored / max(raw, 1)),
		" [cifrado]" if key != "" else ""])
	return OK

func _collect(path: String, opts: Dictionary, out: PackedStringArray) -> void:
	if DirAccess.dir_exists_absolute(path):
		if FileAccess.file_exists(path.path_join(".gdignore")):
			return
		var d := DirAccess.open(path)
		for f in d.get_files():
			_collect(path.path_join(f), opts, out)
		for sub in d.get_directories():
			if not sub.begins_with("."):
				_collect(path.path_join(sub), opts, out)
		return
	if not FileAccess.file_exists(path):
		_warn("No existe: %s" % path)
		return
	var ext := path.get_extension().to_lower()
	if ext in SKIP_EXT or path.begins_with("res://addons/gpak/") or path.begins_with("res://.godot/"):
		return
	for pat in opts.get("exclude", []):
		var p := str(pat)
		if path.matchn(p) or path.get_file().matchn(p) or path.matchn("res://" + p):
			return
	if ext in EDITOR_ONLY_EXT:
		_warn("%s: formato solo de editor; expórtalo a .glb/.png/.ogg para empacarlo" % path)
		return
	if ext == "gd" and not opts.get("include_scripts", false):
		return
	if ext == "wav":
		_warn("%s: .wav en paquetes requiere Godot 4.4+; mejor usa .ogg" % path)
	if not out.has(path):
		out.append(path)

static func _strip_uids(text: String) -> String:
	var re := RegEx.new()
	re.compile(" uid=\"uid://[a-z0-9]+\"")
	return re.sub(text, "", true)

## Los scripts dentro de un paquete funcionan si no dependen de OTROS scripts
## empacados (Godot compila extends/preload/class_name leyendo el disco).
func _check_scripts(scripts: PackedStringArray) -> void:
	if scripts.is_empty():
		return
	var class_re := RegEx.new()
	class_re.compile("(?m)^class_name\\s+(\\w+)")
	var names := {}
	var sources := {}
	for s in scripts:
		var src := FileAccess.get_file_as_string(s)
		sources[s] = src
		var m := class_re.search(src)
		if m:
			names[m.get_string(1)] = s
			_warn("%s declara class_name %s: otros scripts no podrán usar esa clase. Quita el class_name o deja el script fuera del paquete." % [s, m.get_string(1)])
	for s in scripts:
		var src: String = sources[s]
		for other in scripts:
			if other != s and (("\"" + other + "\"") in src):
				_warn("%s referencia a %s (también empacado) con preload/extends. Deja uno de los dos fuera del paquete." % [s, other])
		for n in names.keys():
			if names[n] != s and RegEx.create_from_string("\\b" + n + "\\b").search(src):
				_warn("%s usa la clase %s, que está dentro del paquete." % [s, n])

func write_key_script(key: String) -> void:
	var mask := F.random_bytes(32)
	var ob := F.obfuscate(key, mask)
	var src := "extends RefCounted\n## Generado por GPAK. No lo edites ni lo subas a repositorios públicos.\n\n"
	src += "const _A := %s\nconst _B := %s\n\n" % [_bytes_literal(ob), _bytes_literal(mask)]
	src += "static func get_key() -> String:\n"
	src += "\tvar a := PackedByteArray(_A)\n\tfor i in a.size():\n\t\ta[i] = a[i] ^ _B[i % _B.size()]\n"
	src += "\treturn a.get_string_from_utf8()\n"
	var f := FileAccess.open(KEY_SCRIPT, FileAccess.WRITE)
	f.store_string(src)
	f.close()

static func _bytes_literal(b: PackedByteArray) -> String:
	var parts := PackedStringArray()
	for v in b:
		parts.append(str(v))
	return "[" + ", ".join(parts) + "]"

## Añade a todos los presets de exportación:
##  - "*.gpak" a los archivos no-recurso incluidos
##  - los archivos empacados a la lista de excluidos (para no duplicarlos)
func apply_export_filters(presets_path: String = "res://export_presets.cfg") -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(presets_path)
	if err != OK:
		_log("No hay export_presets.cfg todavía: crea un preset en Proyecto > Exportar y vuelve a intentarlo.")
		return err
	var excl := packed_files.duplicate()
	var count := 0
	for s in cfg.get_sections():
		if not (s.begins_with("preset.") and s.count(".") == 1):
			continue
		cfg.set_value(s, "include_filter", _merge_filter(cfg.get_value(s, "include_filter", ""), ["*.gpak"]))
		cfg.set_value(s, "exclude_filter", _merge_filter(cfg.get_value(s, "exclude_filter", ""), excl))
		count += 1
	err = cfg.save(presets_path)
	_log("Filtros de exportación actualizados en %d preset(s)." % count)
	return err

static func _merge_filter(current: String, add) -> String:
	var items := []
	for part in current.split(",", false):
		var t := part.strip_edges()
		if t != "" and not items.has(t):
			items.append(t)
	for a in add:
		if not items.has(a):
			items.append(a)
	return ", ".join(PackedStringArray(items))

func _log(t: String) -> void:
	log_lines.append(t)
	print("GPAK: " + t)

func _warn(t: String) -> void:
	warnings.append(t)
	push_warning("GPAK: " + t)
