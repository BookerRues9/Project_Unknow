@tool
class_name GpakPack
extends RefCounted
## Un archivo .gpak abierto para lectura. Normalmente no lo usas directamente:
## usa Gpak.mount(), que maneja varios paquetes y prioridades.

const F = preload("gpak_format.gd")

var path := ""
var priority := 0
var mount_order := 0
var encrypted := false
var entries := {} # ruta -> Array (ver F.E_*)

var _file: FileAccess
var _key := PackedByteArray()
var _mutex := Mutex.new()

func open(pack_path: String, passphrase: String = "") -> Error:
	path = pack_path
	_file = FileAccess.open(pack_path, FileAccess.READ)
	if _file == null:
		return FileAccess.get_open_error()
	if _file.get_length() < F.HEADER_SIZE:
		return ERR_FILE_CORRUPT
	var magic := _file.get_buffer(4).get_string_from_ascii()
	if magic != F.MAGIC:
		return ERR_FILE_UNRECOGNIZED
	var version := _file.get_32()
	if version > F.VERSION:
		push_error("GPAK: %s usa una versión más nueva del formato (%d)" % [pack_path, version])
		return ERR_FILE_UNRECOGNIZED
	var flags := _file.get_32()
	var count := _file.get_32()
	var index_offset := _file.get_64()
	var index_size := _file.get_32()
	var index_raw := _file.get_32()
	var salt := _file.get_buffer(16)
	var index_iv := _file.get_buffer(16)

	encrypted = (flags & F.FLAG_ENCRYPTED) != 0
	if encrypted:
		if passphrase == "":
			push_error("GPAK: %s está cifrado y no se dio clave" % pack_path)
			return ERR_UNAUTHORIZED
		_key = F.derive_key(passphrase, salt)

	_file.seek(index_offset)
	var index := _file.get_buffer(index_size)
	if encrypted:
		index = F.decrypt(index, _key, index_iv)
		if index.is_empty():
			push_error("GPAK: clave incorrecta para %s" % pack_path)
			return ERR_UNAUTHORIZED
	index = index.decompress(index_raw, FileAccess.COMPRESSION_ZSTD)
	if index.size() != index_raw:
		push_error("GPAK: índice dañado o clave incorrecta en %s" % pack_path)
		return ERR_FILE_CORRUPT
	var list = bytes_to_var(index)
	if typeof(list) != TYPE_ARRAY or list.size() != count:
		return ERR_FILE_CORRUPT
	for e in list:
		entries[e[F.E_PATH]] = e
	return OK

func close() -> void:
	_mutex.lock()
	if _file:
		_file.close()
	_file = null
	_mutex.unlock()

func has_file(p: String) -> bool:
	return entries.has(p)

func get_size(p: String) -> int:
	return entries[p][F.E_RAW] if entries.has(p) else -1

func read(p: String) -> PackedByteArray:
	var e = entries.get(p)
	if e == null or _file == null:
		return PackedByteArray()
	_mutex.lock()
	_file.seek(e[F.E_OFFSET])
	var data := _file.get_buffer(e[F.E_STORED])
	_mutex.unlock()
	if encrypted:
		data = F.decrypt(data, _key, e[F.E_IV])
	if e[F.E_COMP] == F.COMP_ZSTD:
		data = data.decompress(e[F.E_RAW], FileAccess.COMPRESSION_ZSTD)
	if data.size() != e[F.E_RAW]:
		push_error("GPAK: datos dañados en %s (%s)" % [p, path])
		return PackedByteArray()
	return data

func list_files() -> PackedStringArray:
	return PackedStringArray(entries.keys())
