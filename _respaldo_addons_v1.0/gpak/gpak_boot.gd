extends Node
## Autoload "GpakBoot": monta los paquetes al iniciar el juego, antes de la
## escena principal. Se configura en Proyecto > Configuración > gpak/boot.
##
## Rutas admitidas:  res://packs/*.gpak   {exe}/packs/*.gpak   user://mods
## {exe} = carpeta del ejecutable (solo PC; en móvil/consola usa res://).

const S_PACKS := "gpak/boot/packs"
const S_MODS := "gpak/boot/mod_dirs"
const S_ENABLE_MODS := "gpak/boot/enable_mods"
const S_IN_EDITOR := "gpak/boot/run_in_editor"

signal packs_mounted(paths: PackedStringArray)

func _init() -> void:
	# Montar en _init (no en _ready) para que esté listo antes de cualquier load().
	if OS.has_feature("editor") and not ProjectSettings.get_setting(S_IN_EDITOR, false):
		return
	for pattern in ProjectSettings.get_setting(S_PACKS, ["res://packs/*.gpak", "{exe}/packs/*.gpak"]):
		for f in _expand(pattern):
			Gpak.mount(f, "", 0)
	if ProjectSettings.get_setting(S_ENABLE_MODS, true):
		for dir in ProjectSettings.get_setting(S_MODS, ["{exe}/mods", "user://mods"]):
			Gpak.mount_dir(_resolve(dir), 100)

func _ready() -> void:
	packs_mounted.emit(Gpak.get_mounted())

static func _resolve(p: String) -> String:
	return p.replace("{exe}", OS.get_executable_path().get_base_dir())

static func _expand(pattern: String) -> PackedStringArray:
	var p := _resolve(pattern)
	var out := PackedStringArray()
	if not "*" in p:
		if FileAccess.file_exists(p):
			out.append(p)
		return out
	var dir := p.get_base_dir()
	var mask := p.get_file()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	var files := Array(d.get_files())
	files.sort()
	for f in files:
		if f.matchn(mask):
			out.append(dir.path_join(f))
	return out
