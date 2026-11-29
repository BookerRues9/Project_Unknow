@tool
class_name Gpak
extends RefCounted
## Sistema de archivos virtual para paquetes .gpak (estilo VPK de Valve).
##
## Una vez montado un paquete, load("res://...") y preload() funcionan igual
## que siempre: si el archivo está en un paquete, se lee de ahí.
##
##   Gpak.mount("res://packs/base.gpak")                 # usa la clave del proyecto
##   Gpak.mount("user://mods/mimod.gpak", "", 100)         # mod sin cifrar, prioridad alta
##   var tex: Texture2D = load("res://assets/player.png")  # sale del paquete
##   var txt := Gpak.read_text("res://data/items.json")    # leer datos crudos
##
## Prioridad: si dos paquetes tienen el mismo archivo, gana el de mayor
## prioridad; a igual prioridad, el último montado. Así funcionan mods y parches.

const F = preload("gpak_format.gd")
const KEY_SCRIPT := "res://addons/gpak/gpak_key.gd"

## Clave usada cuando mount() no recibe una. Si existe gpak_key.gd (lo genera
## el constructor) se toma de ahí automáticamente.
static var default_key := ""

## Si es true, las texturas cargadas desde paquetes generan mipmaps (útil en 3D).
static var texture_mipmaps := false

static var _packs: Array = []
static var _index := {} # ruta -> GpakPack
static var _loader: ResourceFormatLoader
static var _counter := 0
static var _key_loaded := false

static func _ensure_key() -> void:
	if _key_loaded:
		return
	_key_loaded = true
	if default_key == "" and ResourceLoader.exists(KEY_SCRIPT):
		var s = load(KEY_SCRIPT)
		if s and s.has_method("get_key"):
			default_key = s.get_key()

## Monta un paquete. key: "" usa default_key (para paquetes cifrados).
static func mount(pack_path: String, key: String = "", priority: int = 0) -> Error:
	_ensure_key()
	var ext := pack_path.get_extension().to_lower()
	if ext == "pck" or ext == "zip":
		return mount_native(pack_path)
	for p in _packs:
		if p.path == pack_path:
			return ERR_ALREADY_IN_USE
	var pack := preload("gpak_pack.gd").new()
	var err: Error = pack.open(pack_path, key if key != "" else default_key)
	if err != OK:
		push_error("GPAK: no se pudo montar %s (%s)" % [pack_path, error_string(err)])
		return err
	pack.priority = priority
	_counter += 1
	pack.mount_order = _counter
	_packs.append(pack)
	_rebuild_index()
	_install_loader()
	print_verbose("GPAK: montado %s (%d archivos)" % [pack_path, pack.entries.size()])
	return OK

## Monta un .pck/.zip nativo de Godot (útil para mods que traen scripts).
static func mount_native(pack_path: String) -> Error:
	if ProjectSettings.load_resource_pack(pack_path, true):
		return OK
	push_error("GPAK: no se pudo montar el paquete nativo %s" % pack_path)
	return ERR_CANT_OPEN

static func unmount(pack_path: String) -> void:
	for i in range(_packs.size() - 1, -1, -1):
		if _packs[i].path == pack_path:
			_packs[i].close()
			_packs.remove_at(i)
	_rebuild_index()

static func unmount_all() -> void:
	for p in _packs:
		p.close()
	_packs.clear()
	_index.clear()

## Monta todos los .gpak / .pck de una carpeta (mods). Devuelve cuántos montó.
static func mount_dir(dir_path: String, priority: int = 100, key: String = "") -> int:
	var d := DirAccess.open(dir_path)
	if d == null:
		return 0
	var files := Array(d.get_files())
	files.sort() # orden alfabético = orden de carga predecible
	var n := 0
	for f in files:
		var ext: String = f.get_extension().to_lower()
		if ext in ["gpak", "pck"]:
			if mount(dir_path.path_join(f), key, priority) == OK:
				n += 1
	return n

static func get_mounted() -> PackedStringArray:
	var out := PackedStringArray()
	for p in _packs:
		out.append(p.path)
	return out

static func has_file(path: String) -> bool:
	return _index.has(F.normalize(path)) if not _index.is_empty() else false

## Existe en un paquete o en el sistema de archivos normal.
static func file_exists(path: String) -> bool:
	return has_file(path) or FileAccess.file_exists(path) or ResourceLoader.exists(path)

## Lee bytes de un paquete; si no está montado, del disco/pck normal.
static func read_bytes(path: String) -> PackedByteArray:
	var p := F.normalize(path) if not path.begins_with("user://") else path
	var pack = _index.get(p)
	if pack:
		return pack.read(p)
	return FileAccess.get_file_as_bytes(path)

static func read_text(path: String) -> String:
	return read_bytes(path).get_string_from_utf8()

static func read_json(path: String) -> Variant:
	var t := read_text(path)
	if t == "":
		return null
	return JSON.parse_string(t)

## Lista archivos montados que empiezan por un prefijo (p. ej. "res://lang/").
static func list_files(prefix: String = "res://") -> PackedStringArray:
	var out := PackedStringArray()
	for k in _index.keys():
		if k.begins_with(prefix):
			out.append(k)
	out.sort()
	return out

## Lista archivos de una carpeta combinando paquetes y disco (sin repetir).
static func list_dir(dir_path: String, extension: String = "") -> PackedStringArray:
	var seen := {}
	var d := DirAccess.open(dir_path)
	if d:
		for f in d.get_files():
			if extension == "" or f.get_extension().to_lower() == extension:
				seen[f] = true
	var prefix := F.normalize(dir_path)
	if not prefix.ends_with("/"):
		prefix += "/"
	for k in list_files(prefix):
		var rest: String = k.substr(prefix.length())
		if not "/" in rest and (extension == "" or rest.get_extension().to_lower() == extension):
			seen[rest] = true
	var out := PackedStringArray(seen.keys())
	out.sort()
	return out

static func _rebuild_index() -> void:
	_index.clear()
	var sorted := _packs.duplicate()
	sorted.sort_custom(func(a, b):
		if a.priority != b.priority:
			return a.priority < b.priority
		return a.mount_order < b.mount_order)
	for pack in sorted: # los de mayor prioridad sobrescriben
		for k in pack.entries.keys():
			_index[k] = pack

static func _install_loader() -> void:
	if _loader == null:
		_loader = load("res://addons/gpak/gpak_loader.gd").new()
		ResourceLoader.add_resource_format_loader(_loader, true)
