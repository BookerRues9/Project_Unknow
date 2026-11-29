extends Node

var debug_mode: bool = true
var os_type: String = OS.get_name()
signal debug_toggled(is_active: bool)
var ruta_actual_juego: String = ""

# --- VARIABLES DEL ENVOLTORIO ---
var viewport_juego: SubViewport = null
var capa_ui: CanvasLayer = null

func _ready() -> void:
	print("Sistema detectado: " + os_type)

func _input(event: InputEvent) -> void:
	# Tecla F3 para Debug
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		debug_mode = not debug_mode
		emit_signal("debug_toggled", debug_mode)
		print("Modo debug global: ", "ACTIVADO" if debug_mode else "DESACTIVADO")
		
	# Tecla F4 para Pantalla Completa (Solo en Windows/Escritorio)
	if os_type == "Windows":
		if event is InputEventKey and event.pressed and event.keycode == KEY_F4:
			var modo_actual = DisplayServer.window_get_mode()
			if modo_actual == DisplayServer.WINDOW_MODE_FULLSCREEN or modo_actual == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

# --- FUNCIÓN PARA CAMBIAR NIVELES ---
func cambiar_escena_en_viewport(ruta_escena: String) -> void:
	if viewport_juego == null:
		push_error("GameManager no tiene un viewport asignado.")
		return
		
	# 1. Borramos los niveles/nodos viejos del viewport, pero respetamos la UI
	#    persistente (diálogos, HUD) marcada en el grupo "ui_persistente".
	for hijo in viewport_juego.get_children():
		if hijo.is_in_group("ui_persistente"):
			continue
		hijo.queue_free()
		
	# 2. Cargamos la escena nueva y la metemos al viewport
	var nueva_escena_recurso = load(ruta_escena)
	if nueva_escena_recurso:
		var instancia_nueva = nueva_escena_recurso.instantiate()
		viewport_juego.add_child(instancia_nueva)
		
		# Guardamos la ruta exacta que acabamos de cargar
		ruta_actual_juego = ruta_escena

# --- MÉTODOS NUEVOS: OBTENER DATOS DE LA ESCENA Y VIEWPORT ---
func obtener_ruta_escena_actual() -> String:
	if ruta_actual_juego != "":
		return ruta_actual_juego
	return "Ninguna escena o Viewport no asignado"

func obtener_tamano_juego() -> Vector2:
	# Devuelve el tamaño interno (ej. 640x480). Si aún no hay viewport, devuelve el tamaño base del proyecto.
	if viewport_juego != null:
		return Vector2(viewport_juego.size)
	return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))

func obtener_centro_juego() -> Vector2:
	# Divide el tamaño a la mitad para darte las coordenadas exactas del centro
	return obtener_tamano_juego() / 2.0

# --- MÉTODO NUEVO: OBTENER LA INSTANCIA DEL NIVEL ---
func obtener_escena_actual() -> Node:
	# Devuelve el nodo raíz del mapa/nivel que está cargado ahora mismo
	if viewport_juego and viewport_juego.get_child_count() > 0:
		return viewport_juego.get_child(0)
	return null

# Opcional: Un buscador específico dentro del juego para no buscar en la UI
func buscar_nodo_en_juego(nombre_grupo: String) -> Node:
	var escena = obtener_escena_actual()
	if escena:
		# Busca recursivamente un nodo en ese grupo, pero SOLO dentro del juego
		var nodos = escena.get_tree().get_nodes_in_group(nombre_grupo)
		for nodo in nodos:
			if escena.is_ancestor_of(nodo) or nodo == escena:
				return nodo
	return null
