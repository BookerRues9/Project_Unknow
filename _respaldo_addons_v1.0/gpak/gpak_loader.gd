@tool
extends ResourceFormatLoader
## Hace que load()/preload() lean desde los paquetes montados.
## Se registra solo la primera vez que llamas a Gpak.mount().

const GpakMgr = preload("gpak.gd")

const IMAGE_EXT := ["png", "jpg", "jpeg", "webp", "bmp", "tga", "svg", "ktx"]
const FONT_EXT := ["ttf", "otf", "woff", "woff2", "pfb", "pfm"]
const TEXT_RES_EXT := ["tscn", "tres", "scn", "res"]
const ALL_EXT := ["png", "jpg", "jpeg", "webp", "bmp", "tga", "svg", "ktx", "ttf", "otf", "woff", "woff2", "pfb", "pfm",
	"tscn", "tres", "scn", "res", "ogg", "mp3", "wav", "json", "gd", "glb", "gltf"]


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(ALL_EXT)

func _recognize_path(path: String, _type: StringName) -> bool:
	return GpakMgr.has_file(path)

func _handles_type(_type: StringName) -> bool:
	return true

func _exists(path: String) -> bool:
	return GpakMgr.has_file(path)

func _get_resource_type(path: String) -> String:
	if not GpakMgr.has_file(path):
		return ""
	var ext := path.get_extension().to_lower()
	if ext in IMAGE_EXT: return "ImageTexture"
	if ext in FONT_EXT: return "FontFile"
	if ext == "ogg": return "AudioStreamOggVorbis"
	if ext == "mp3": return "AudioStreamMP3"
	if ext == "wav": return "AudioStreamWAV"
	if ext == "json": return "JSON"
	if ext == "gd": return "GDScript"
	if ext in ["tscn", "scn", "glb", "gltf"]: return "PackedScene"
	return "Resource"

func _load(path: String, _original_path: String, _sub_threads: bool, _cache_mode: int) -> Variant:
	var data: PackedByteArray = GpakMgr.read_bytes(path)
	if data.is_empty():
		return ERR_FILE_CANT_READ
	var ext := path.get_extension().to_lower()

	if ext in IMAGE_EXT:
		return _load_texture(data, ext, path)
	if ext in FONT_EXT:
		var font := FontFile.new()
		font.data = data
		return font
	match ext:
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(data)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = data
			return mp3
		"wav":
			if ClassDB.class_has_method("AudioStreamWAV", "load_from_buffer"):
				return _wav_helper().call("load", data)
			push_error("GPAK: .wav dentro de paquetes requiere Godot 4.4+. Convierte %s a .ogg" % path)
			return ERR_UNAVAILABLE
		"json":
			var json := JSON.new()
			if json.parse(data.get_string_from_utf8()) != OK:
				push_error("GPAK: JSON inválido en %s: %s" % [path, json.get_error_message()])
				return ERR_PARSE_ERROR
			return json
		"gd":
			var script := GDScript.new()
			script.source_code = data.get_string_from_utf8()
			script.take_over_path(path)
			var err := script.reload()
			if err != OK:
				push_error("GPAK: error compilando %s" % path)
				return err
			return script
		"glb", "gltf":
			return _load_gltf(data, path)
		_:
			if ext in TEXT_RES_EXT:
				return _load_via_temp(data, ext, path)
	return ERR_FILE_UNRECOGNIZED

static var _wav: GDScript
## AudioStreamWAV.load_from_buffer existe desde Godot 4.4; se compila al vuelo
## para que este archivo siga funcionando en 4.3.
static func _wav_helper() -> GDScript:
	if _wav == null:
		_wav = GDScript.new()
		_wav.source_code = "static func load(d):\n\treturn AudioStreamWAV.load_from_buffer(d)\n"
		_wav.reload()
	return _wav

func _load_texture(data: PackedByteArray, ext: String, path: String) -> Variant:
	var img := Image.new()
	var err := OK
	match ext:
		"png": err = img.load_png_from_buffer(data)
		"jpg", "jpeg": err = img.load_jpg_from_buffer(data)
		"webp": err = img.load_webp_from_buffer(data)
		"bmp": err = img.load_bmp_from_buffer(data)
		"tga": err = img.load_tga_from_buffer(data)
		"svg": err = img.load_svg_from_buffer(data)
		"ktx": err = img.load_ktx_from_buffer(data)
	if err != OK:
		push_error("GPAK: no se pudo decodificar la imagen %s" % path)
		return err
	if GpakMgr.texture_mipmaps:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _load_gltf(data: PackedByteArray, path: String) -> Variant:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_buffer(data, path.get_base_dir(), state)
	if err != OK:
		return err
	var root := doc.generate_scene(state)
	if root == null:
		return ERR_CANT_CREATE
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed

## Las escenas (.tscn) y recursos (.tres) usan el cargador nativo de Godot.
## Se escriben un instante a un archivo temporal y se borran enseguida.
func _load_via_temp(data: PackedByteArray, ext: String, path: String) -> Variant:
	var dir := "user://.gpak_tmp"
	DirAccess.make_dir_recursive_absolute(dir)
	var tmp := dir.path_join("%d_%d.%s" % [Time.get_ticks_usec(), randi(), ext])
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return ERR_CANT_CREATE
	f.store_buffer(data)
	f.close()
	var res := ResourceLoader.load(tmp, "", ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(tmp)
	if res == null:
		push_error("GPAK: no se pudo cargar %s" % path)
		return ERR_FILE_CORRUPT
	res.take_over_path(path)
	return res
