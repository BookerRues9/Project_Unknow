@tool
extends EditorPlugin
## Agrega la pestaña "Menús" junto a 2D / 3D / Script / AssetLib.

const Editor = preload("editor/menu_editor.gd")
const S_STRINGS := "menu_designer/strings_dir"

var _main: Control

func _enter_tree() -> void:
	if not ProjectSettings.has_setting(S_STRINGS):
		ProjectSettings.set_setting(S_STRINGS, "res://lang")
	ProjectSettings.set_initial_value(S_STRINGS, "res://lang")
	ProjectSettings.add_property_info({"name": S_STRINGS, "type": TYPE_STRING, "hint": PROPERTY_HINT_DIR})
	_main = Editor.new()
	_main.name = "MenuDesigner"
	EditorInterface.get_editor_main_screen().add_child(_main)
	_make_visible(false)

func _exit_tree() -> void:
	if _main:
		_main.queue_free()

func _has_main_screen() -> bool:
	return true

func _make_visible(visible: bool) -> void:
	if _main:
		_main.visible = visible

func _get_plugin_name() -> String:
	return "Menús"

func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("ControlLayout", "EditorIcons")

## Doble clic en un .json de menú en el panel Sistema de archivos lo abre aquí.
func _handles(object: Object) -> bool:
	if object is JSON and object.resource_path.ends_with(".json"):
		var d = object.data
		return typeof(d) == TYPE_DICTIONARY and d.has("elements") and d.has("reference")
	return false

func _edit(object: Object) -> void:
	if object is JSON and object.resource_path != "":
		EditorInterface.set_main_screen_editor("Menús")
		_main.open_menu(object.resource_path)
