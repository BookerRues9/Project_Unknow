extends Node

# Variables globales para que cualquier script las lea
var fps: int = 0
var gpu_name: String = ""
var system: String = ""
var osver: String = ""
var modelo: String = ""
var renderizador: String = "Unknow"
var metodo_actual: String = "" # Declarada correctamente aquí

func _ready() -> void:
	get_device_info()

# Opcional: Si quieres que los FPS se actualicen constantemente
func _process(_delta: float) -> void:
	fps = Engine.get_frames_per_second()

func get_device_info() -> void:
	fps = Engine.get_frames_per_second()
	gpu_name = RenderingServer.get_video_adapter_name()
	system = OS.get_name() # Ej: "Windows", "Android", "iOS", "Linux", "macOS"
	osver = OS.get_version()
	
	# Obtenemos el método de renderizado real configurado en el proyecto de Godot
	metodo_actual = ProjectSettings.get_setting("rendering/renderer/rendering_method")
	
	# Lógica para definir la variable global 'renderizador' según tus reglas
	if system == "Windows":
		if metodo_actual == "gl_compatibility":
			renderizador = "OpenGL"
		elif metodo_actual == "forward_plus":
			renderizador = "DirectX 12"
		elif metodo_actual == "mobile":
			renderizador = "Vulkan"
		else:
			renderizador = "Desconocido"
			
	elif system == "Android" or system == "Linux":
		if metodo_actual == "mobile" or metodo_actual == "forward_plus":
			renderizador = "Vulkan"
		elif metodo_actual == "gl_compatibility":
			renderizador = "OpenGL / OpenGL ES"
		else:
			renderizador = "Desconocido"
			
	elif system == "iOS" or system == "macOS":
		if metodo_actual == "mobile" or metodo_actual == "forward_plus":
			renderizador = "Metal"
		elif metodo_actual == "gl_compatibility":
			renderizador = "OpenGL"
		else:
			renderizador = "Desconocido"
	else:
		# Sistemas genéricos o por defecto
		if metodo_actual == "gl_compatibility":
			renderizador = "OpenGL"
		else:
			renderizador = "Vulkan"

	# Convertimos la ruta virtual "user://" a la ruta absoluta real del sistema
	var ruta_virtual = "user://"
	var ruta_real_sistema = ProjectSettings.globalize_path(ruta_virtual)
