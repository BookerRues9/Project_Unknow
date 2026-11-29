@tool
extends EditorPlugin
## Taller 3D: modelos low-poly (PS1/PS2) por piezas y animación fácil.

const Taller = preload("editor/taller.gd")
var _main: Control

func _enter_tree() -> void:
	_main = Taller.new()
	_main.name = "Taller3D"
	EditorInterface.get_editor_main_screen().add_child(_main)
	_make_visible(false)

func _exit_tree() -> void:
	if _main:
		_main.queue_free()

func _has_main_screen() -> bool:
	return true

func _make_visible(v: bool) -> void:
	if _main:
		_main.visible = v

func _get_plugin_name() -> String:
	return "Modelos"

func _get_plugin_icon() -> Texture2D:
	var t = load("res://addons/taller3d/icons/modelo.svg") if ResourceLoader.exists("res://addons/taller3d/icons/modelo.svg") else null
	return t if t else EditorInterface.get_editor_theme().get_icon("MeshInstance3D", "EditorIcons")

## Doble clic en un .tres de modelo lo abre en el Taller.
func _handles(object: Object) -> bool:
	return object is ModeloLP

func _edit(object: Object) -> void:
	if object is ModeloLP and object.resource_path != "":
		EditorInterface.set_main_screen_editor("Modelos")
		_main.abrir(object.resource_path)
