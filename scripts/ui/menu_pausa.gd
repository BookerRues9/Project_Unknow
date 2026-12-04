extends Node
## MenuPausa — menú de pausa global (autoload "MenuPausa").
##
## Se abre con "action_pause" (Esc). Se renderiza DENTRO del SubViewport del
## juego (640x480), así se ve a la resolución del juego, no sobre la ventana.
## Muestra el menú diseñado con menu_designer (menus/pausa.json) y, en pausa,
## arriba a la derecha: Godot Build, nombre, versión y hora de compilación.

signal reanudado
signal abierto

const MENU_PAUSA := "res://menus/pausa.json"
const ESCENA_MENU := "res://escenas/menu/menu.tscn"
const GRUPO_PERSISTENTE := "ui_persistente"   # GameManager no borra esto al cambiar de escena

var abierto_ya: bool = false

var _capa: CanvasLayer        # se mete DENTRO del viewport del juego
var _menu: Control
var _version: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Capa que se renderiza dentro del viewport del juego
	_capa = CanvasLayer.new()
	_capa.layer = 120
	_capa.add_to_group(GRUPO_PERSISTENTE)

	# Menú diseñado con el addon (oculto hasta abrir)
	var UIMenu := load("res://addons/menu_designer/runtime/ui_menu.gd")
	_menu = UIMenu.new()
	_menu.set("menu_file", MENU_PAUSA)
	_menu.set("back_action", false)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	if _menu.has_signal("action"):
		_menu.connect("action", _on_accion)
	_capa.add_child(_menu)
	_menu.visible = false

	# Bloque de versión (solo visible en pausa)
	_version = _etiqueta_outline(_texto_version())
	_version.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version.position += Vector2(-8, 6)
	_version.visible = false
	_capa.add_child(_version)

## Asegura que la capa viva dentro del viewport del juego (o la ventana si no existe).
func _asegurar_capa() -> void:
	var destino: Node = get_tree().root
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("viewport_juego") is Viewport:
		destino = gm.viewport_juego
	if _capa.get_parent() == destino:
		return
	if _capa.get_parent() != null:
		_capa.get_parent().remove_child(_capa)
	destino.add_child(_capa)

# ================================================================= versión

func _texto_version() -> String:
	var nombre := str(ProjectSettings.get_setting("application/config/name", "Juego"))
	var ver := str(ProjectSettings.get_setting("application/config/version", ""))
	var lineas := ["Godot Build %s" % Engine.get_version_info().string, nombre]
	if ver != "":
		lineas.append("v%s" % ver)
	lineas.append("Build: %s" % _fecha_build())
	return "\n".join(lineas)

func _fecha_build() -> String:
	var ruta := OS.get_executable_path()
	if OS.has_feature("editor"):
		ruta = ProjectSettings.globalize_path("res://project.godot")
	var mt := FileAccess.get_modified_time(ruta)
	if mt == 0:
		return "—"
	var d := Time.get_datetime_dict_from_unix_time(mt)
	return "%04d-%02d-%02d %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]

func _etiqueta_outline(texto: String) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ================================================================= abrir / cerrar

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("action_pause"):
		if abierto_ya:
			_reanudar()
		else:
			abrir()
		get_viewport().set_input_as_handled()

func abrir() -> void:
	_asegurar_capa()
	abierto_ya = true
	get_tree().paused = true
	_menu.visible = true
	_version.visible = true
	if _menu.has_method("load_menu"):
		_menu.load_menu(MENU_PAUSA)
	abierto.emit()

func _reanudar() -> void:
	abierto_ya = false
	get_tree().paused = false
	_menu.visible = false
	_version.visible = false
	reanudado.emit()

# ================================================================= acciones del menú

func _on_accion(action_name: String, _element_id: String, _value) -> void:
	match action_name:
		"continuar":
			_reanudar()
		"salir":
			_salir_al_menu()

func _salir_al_menu() -> void:
	_reanudar()
	if ESCENA_MENU != "" and ResourceLoader.exists(ESCENA_MENU):
		var st := get_node_or_null("/root/SceneTransition")
		if st and st.has_method("change_scene"):
			st.change_scene(ESCENA_MENU)
		else:
			get_tree().change_scene_to_file(ESCENA_MENU)
	else:
		get_tree().quit()
