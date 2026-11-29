@tool
class_name GpakWriter
extends RefCounted
## Crea archivos .gpak.
##
##   var w := GpakWriter.new()
##   w.open("res://packs/base.gpak", "mi-clave")   # clave vacía = sin cifrar
##   w.add_file("res://assets/player.png")
##   w.add_bytes("res://data/config.json", texto.to_utf8_buffer())
##   w.close()

const F = preload("gpak_format.gd")

## Extensiones que ya vienen comprimidas: no vale la pena pasarlas por zstd.
const ALREADY_COMPRESSED := ["png", "jpg", "jpeg", "webp", "ogg", "mp3", "woff", "woff2", "glb", "zip"]

var compress := true

var _file: FileAccess
var _entries: Array = []
var _paths := {}
var _key := PackedByteArray()
var _salt := PackedByteArray()
var _encrypted := false
var _raw_total := 0
var _stored_total := 0

func open(out_path: String, passphrase: String = "") -> Error:
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	_file = FileAccess.open(out_path, FileAccess.WRITE)
	if _file == null:
		return FileAccess.get_open_error()
	_encrypted = passphrase != ""
	_salt = F.random_bytes(16)
	if _encrypted:
		_key = F.derive_key(passphrase, _salt)
	# Cabecera provisional; se reescribe en close()
	var zeros := PackedByteArray()
	zeros.resize(F.HEADER_SIZE)
	_file.store_buffer(zeros)
	return OK

func add_bytes(pack_path: String, data: PackedByteArray, try_compress: bool = true) -> Error:
	if _file == null:
		return ERR_UNCONFIGURED
	var p := F.normalize(pack_path)
	var stored := data
	var comp := F.COMP_NONE
	if compress and try_compress and data.size() > 64:
		var c := data.compress(FileAccess.COMPRESSION_ZSTD)
		# Solo usar la versión comprimida si ahorra al menos un 5 %
		if c.size() < int(data.size() * 0.95):
			stored = c
			comp = F.COMP_ZSTD
	var iv := PackedByteArray()
	if _encrypted:
		iv = F.random_bytes(16)
		stored = F.encrypt(stored, _key, iv)
	var entry := [p, _file.get_position(), stored.size(), data.size(), comp, iv]
	_file.store_buffer(stored)
	if _paths.has(p):
		_entries[_paths[p]] = entry # la última versión gana
	else:
		_paths[p] = _entries.size()
		_entries.append(entry)
	_raw_total += data.size()
	_stored_total += stored.size()
	return OK

func add_file(src_path: String, pack_path: String = "") -> Error:
	var data := FileAccess.get_file_as_bytes(src_path)
	if data.is_empty() and FileAccess.get_open_error() != OK:
		return FileAccess.get_open_error()
	var ext := src_path.get_extension().to_lower()
	return add_bytes(pack_path if pack_path != "" else src_path, data, not ALREADY_COMPRESSED.has(ext))

func close() -> Error:
	if _file == null:
		return ERR_UNCONFIGURED
	var index_offset := _file.get_position()
	var raw_index := var_to_bytes(_entries)
	var index := raw_index.compress(FileAccess.COMPRESSION_ZSTD)
	var index_iv := F.random_bytes(16)
	if _encrypted:
		index = F.encrypt(index, _key, index_iv)
	_file.store_buffer(index)

	_file.seek(0)
	_file.store_buffer(F.MAGIC.to_ascii_buffer())
	_file.store_32(F.VERSION)
	_file.store_32(F.FLAG_ENCRYPTED if _encrypted else 0)
	_file.store_32(_entries.size())
	_file.store_64(index_offset)
	_file.store_32(index.size())
	_file.store_32(raw_index.size())
	_file.store_buffer(_salt)
	_file.store_buffer(index_iv)
	_file.close()
	_file = null
	return OK

func get_file_count() -> int:
	return _entries.size()

func get_raw_size() -> int:
	return _raw_total

func get_stored_size() -> int:
	return _stored_total
