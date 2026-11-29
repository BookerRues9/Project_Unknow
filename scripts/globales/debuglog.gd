extends CanvasLayer
## DebugUi — antes era un overlay en pantalla, ahora imprime a la consola.
##
## Sigue siendo el autoload "DebugUi" (la escena DebugUI.tscn). Ya no dibuja nada:
## se mantiene como CanvasLayer solo para no tener que tocar el autoload.
##
## Pública:
##   DebugUi.imprimir_info()            -> vuelca el bloque de debug a la consola
##   DebugUi.agregar_log_pantalla(msg)  -> imprime un log a la consola (lo usará logger.gd)

# Si lo pones en true, reimprime el bloque de info cada 'intervalo_periodico'
# segundos mientras el debug esté activo. Útil para ver el FPS cambiar en consola.
@export var imprimir_periodico: bool = false
@export var intervalo_periodico: float = 2.0

var _temporizador: float = 0.0

func _ready() -> void:
	# Imprimimos el bloque cuando el debug se activa (F3), no cada frame.
	if GameManager.has_signal("debug_toggled"):
		GameManager.debug_toggled.connect(_on_debug_toggled)

	# Si el juego arranca ya con el debug activado, lo volcamos una vez.
	if GameManager.debug_mode:
		imprimir_info()

func _on_debug_toggled(activo: bool) -> void:
	if activo:
		imprimir_info()

func _process(delta: float) -> void:
	# Solo hace algo si activaste el modo periódico Y el debug está prendido.
	if not imprimir_periodico or not GameManager.debug_mode:
		return
	_temporizador -= delta
	if _temporizador <= 0.0:
		_temporizador = intervalo_periodico
		imprimir_info()

# --- VUELCA LA INFO DE DEBUG A LA CONSOLA ---
func imprimir_info() -> void:
	var escena_actual := "Desconocida"
	var current_scene := get_tree().current_scene
	if current_scene:
		escena_actual = current_scene.scene_file_path

	print("========== DEBUG MODE ==========")
	print("FPS:    %d" % Deviceglobals.fps)
	print("Scene:  %s" % current_scene)
	print("GPU:    %s" % Deviceglobals.gpu_name)
	print("OS:     %s (%s)" % [Deviceglobals.system, Deviceglobals.osver])
	print("Render: %s" % Deviceglobals.renderizador)
	print("================================")

# --- IMPRIME UN LOG A LA CONSOLA (lo llamará logger.gd) ---
func agregar_log_pantalla(mensaje: String) -> void:
	print("[LOG] %s" % mensaje)
