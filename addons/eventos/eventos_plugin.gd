@tool
extends EditorPlugin
## Eventos: lógica de juego estilo GameMaker sin escribir código.

const PanelEventos = preload("editor/panel.gd")
const AUTOLOAD := "Juego"
const AUTOLOAD_RUTA := "res://addons/eventos/runtime/juego.gd"

var _panel: Control
var _boton: Button

func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		add_autoload_singleton(AUTOLOAD, AUTOLOAD_RUTA)

func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		remove_autoload_singleton(AUTOLOAD)

func _enter_tree() -> void:
	_panel = PanelEventos.new()
	_panel.name = "Eventos"
	_panel.plugin = self
	_boton = add_control_to_bottom_panel(_panel, "Eventos")
	EditorInterface.get_selection().selection_changed.connect(_al_seleccionar)

func _exit_tree() -> void:
	if EditorInterface.get_selection().selection_changed.is_connected(_al_seleccionar):
		EditorInterface.get_selection().selection_changed.disconnect(_al_seleccionar)
	if _panel:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
		_panel = null

func _al_seleccionar() -> void:
	if _panel and _panel.seleccion_cambiada():
		make_bottom_panel_item_visible(_panel)
