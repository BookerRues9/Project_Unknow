@tool
extends EditorPlugin
## FX Lab: shaders de pantalla / sprites y efectos de sonido por zonas.

const AUTOLOAD := "FXLab"
const Main = preload("editor/fx_main.gd")
const Logger_ = preload("editor/fx_logger.gd")

var _main: Control
var _logger

func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD, "res://addons/fx_lab/runtime/fx_lab_runtime.gd")
	_setting("fx_lab/audio/bus_mundo", "Mundo", TYPE_STRING)
	_setting("fx_lab/audio/auto_rutear_posicionales", true, TYPE_BOOL)
	_setting("fx_lab/panel/activo_en_pruebas", true, TYPE_BOOL)
	_setting("fx_lab/panel/tecla", KEY_F10, TYPE_INT)
	ProjectSettings.save()

func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD)

func _setting(n: String, v, t: int) -> void:
	if not ProjectSettings.has_setting(n):
		ProjectSettings.set_setting(n, v)
	ProjectSettings.set_initial_value(n, v)
	ProjectSettings.add_property_info({"name": n, "type": t})

func _enter_tree() -> void:
	_logger = Logger_.new()
	_main = Main.new()
	_main.logger = _logger
	_main.name = "FXLabMain"
	EditorInterface.get_editor_main_screen().add_child(_main)
	_make_visible(false)

func _exit_tree() -> void:
	if _main:
		_main.queue_free()
	if _logger:
		_logger.dispose()

func _has_main_screen() -> bool:
	return true

func _make_visible(v: bool) -> void:
	if _main:
		_main.visible = v

func _get_plugin_name() -> String:
	return "FX"

func _get_plugin_icon() -> Texture2D:
	var t = load("res://addons/fx_lab/icons/fx_tab.svg") if ResourceLoader.exists("res://addons/fx_lab/icons/fx_tab.svg") else null
	return t if t else EditorInterface.get_editor_theme().get_icon("Shader", "EditorIcons")
