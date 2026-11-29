@tool
extends RefCounted
## Formato GPAK: constantes y utilidades de cifrado/compresión compartidas
## por el escritor (GpakWriter) y el lector (GpakPack).
##
## Estructura del archivo .gpak:
##   [CABECERA 64 bytes]
##     0  magic        "GPAK"
##     4  version      u32
##     8  flags        u32   (bit 0 = cifrado)
##     12 entry_count  u32
##     16 index_offset u64
##     24 index_size   u32   (bytes guardados del índice)
##     28 index_raw    u32   (bytes del índice sin comprimir)
##     32 salt         16 bytes
##     48 index_iv     16 bytes
##   [DATOS]  bloque por archivo (comprimido y/o cifrado)
##   [ÍNDICE] var_to_bytes(Array) comprimido con zstd y cifrado si aplica

const MAGIC := "GPAK"
const VERSION := 1
const HEADER_SIZE := 64

const FLAG_ENCRYPTED := 1

const COMP_NONE := 0
const COMP_ZSTD := 1

# Campos de cada entrada del índice
const E_PATH := 0
const E_OFFSET := 1
const E_STORED := 2
const E_RAW := 3
const E_COMP := 4
const E_IV := 5

const KDF_ROUNDS := 4096

## Deriva una clave AES-256 de una contraseña y una sal.
static func derive_key(passphrase: String, salt: PackedByteArray) -> PackedByteArray:
	var data := passphrase.to_utf8_buffer() + salt
	var ctx := HashingContext.new()
	for i in KDF_ROUNDS:
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(data)
		ctx.update(salt)
		data = ctx.finish()
	return data

static func random_bytes(n: int) -> PackedByteArray:
	return Crypto.new().generate_random_bytes(n)

static func _pad(data: PackedByteArray) -> PackedByteArray:
	var n := 16 - (data.size() % 16)
	var out := data.duplicate()
	var start := out.size()
	out.resize(start + n)
	for i in n:
		out[start + i] = n
	return out

static func _unpad(data: PackedByteArray) -> PackedByteArray:
	if data.is_empty():
		return data
	var n: int = data[data.size() - 1]
	if n < 1 or n > 16 or n > data.size():
		return PackedByteArray()
	return data.slice(0, data.size() - n)

static func encrypt(data: PackedByteArray, key: PackedByteArray, iv: PackedByteArray) -> PackedByteArray:
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, key, iv)
	var out := aes.update(_pad(data))
	aes.finish()
	return out

static func decrypt(data: PackedByteArray, key: PackedByteArray, iv: PackedByteArray) -> PackedByteArray:
	if data.size() == 0 or data.size() % 16 != 0:
		return PackedByteArray()
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, key, iv)
	var out := aes.update(data)
	aes.finish()
	return _unpad(out)

## Normaliza rutas para que siempre sean "res://carpeta/archivo.ext".
static func normalize(path: String) -> String:
	var p := path.replace("\\", "/").strip_edges()
	if not p.begins_with("res://"):
		while p.begins_with("/"):
			p = p.substr(1)
		p = "res://" + p
	return p.simplify_path()

## Ofusca una clave para guardarla en código (no es seguridad real, solo evita
## que aparezca en texto plano dentro del ejecutable).
static func obfuscate(text: String, mask: PackedByteArray) -> PackedByteArray:
	var b := text.to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ mask[i % mask.size()]
	return b

static func deobfuscate(b: PackedByteArray, mask: PackedByteArray) -> String:
	var out := b.duplicate()
	for i in out.size():
		out[i] = out[i] ^ mask[i % mask.size()]
	return out.get_string_from_utf8()
