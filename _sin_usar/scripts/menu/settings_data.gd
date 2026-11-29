class_name Settings_Data
extends RefCounted

const SAVE_PATH = "user://settings.cfg"

# Estructura que maneja los nombres, los valores posibles y la selección actual de cada opción
static var datos_opciones: Dictionary = {
	"GRAFICOS": [
		{"nombre": "Pantalla Completa", "valores": ["NO", "SI"], "indice_actual": 1},
		{"nombre": "VSync", "valores": ["DESACTIVADO", "ACTIVADO"], "indice_actual": 1},
		{"nombre": "Escala de Ventana", "valores": ["x1", "x2", "x3", "x4"], "indice_actual": 1},
		{"nombre": "Iluminación Global", "valores": ["BAJA", "MEDIA", "ALTA"], "indice_actual": 2},
		{"nombre": "Filtro de Texturas", "valores": ["NEO", "RETRO"], "indice_actual": 1},
		{"nombre": "Sombras Dinámicas", "valores": ["DESACTIVADAS", "ACTIVADAS"], "indice_actual": 1}
	],
	"CONTROLES": [
		{"nombre": "Sensibilidad del Mouse", "valores": ["0.5", "0.75", "1.0", "1.25", "1.5", "2.0"], "indice_actual": 2},
		{"nombre": "Vibración de Mando", "valores": ["NO", "SI"], "indice_actual": 1},
		{"nombre": "Invertir Eje Y", "valores": ["NO", "SI"], "indice_actual": 0},
		{"nombre": "Disparo Rápido", "valores": ["HOLD", "TOGGLE"], "indice_actual": 1},
		{"nombre": "Zona Muerta Joystick", "valores": ["0.05", "0.10", "0.15", "0.20"], "indice_actual": 2}
	],
	"AUDIO": [
		{"nombre": "Volumen Master", "valores": ["0%", "20%", "40%", "60%", "80%", "100%"], "indice_actual": 4},
		{"nombre": "Volumen Música", "valores": ["0%", "20%", "40%", "60%", "80%", "100%"], "indice_actual": 3},
		{"nombre": "Volumen SFX", "valores": ["0%", "20%", "40%", "60%", "80%", "100%"], "indice_actual": 5},
		{"nombre": "Audio en Segundo Plano", "valores": ["NO", "SI"], "indice_actual": 0},
		{"nombre": "Modo de Sonido", "valores": ["MONO", "ESTÉREO"], "indice_actual": 1}
	],
	"JUGABILIDAD": [
		{"nombre": "Idioma", "valores": ["INGLÉS", "ESPAÑOL", "FRANCÉS"], "indice_actual": 1},
		{"nombre": "Tutoriales", "valores": ["OCULTOS", "VISIBLES"], "indice_actual": 1},
		{"nombre": "Temblor de Pantalla", "valores": ["0%", "50%", "100%"], "indice_actual": 2},
		{"nombre": "Contador de FPS", "valores": ["NO", "SÍ"], "indice_actual": 1},
		{"nombre": "Modo Desarrollador", "valores": ["INACTIVO", "ACTIVO"], "indice_actual": 1}
	]
}

static func get_pestanas() -> Array[String]:
	return ["GRAFICOS", "CONTROLES", "AUDIO", "JUGABILIDAD"]

# Genera los textos formateados automáticamente como: "Nombre: < Valor >"
static func get_opciones_formateadas(pestana: String) -> Array[String]:
	var resultado: Array[String] = []
	if datos_opciones.has(pestana):
		for opt in datos_opciones[pestana]:
			var valor_actual = opt["valores"][opt["indice_actual"]]
			resultado.append(opt["nombre"] + ": < " + valor_actual + " >")
	return resultado

# Cambia el valor hacia la izquierda (-1) o derecha (+1) usando las flechas o teclas A/D
static func cambiar_valor_opcion(pestana: String, indice_opcion: int, direccion: int) -> void:
	if datos_opciones.has(pestana):
		var lista = datos_opciones[pestana]
		if indice_opcion >= 0 and indice_opcion < lista.size():
			var opt = lista[indice_opcion]
			var total_valores = opt["valores"].size()
			opt["indice_actual"] = (opt["indice_actual"] + direccion + total_valores) % total_valores
			print("Cambiado [", opt["nombre"], "] a: ", opt["valores"][opt["indice_actual"]])

# Guardar ajustes en disco al salir del menú con la tecla X
static func guardar_ajustes() -> void:
	var config = ConfigFile.new()
	for pestana in datos_opciones.keys():
		var lista = datos_opciones[pestana]
		for i in range(lista.size()):
			config.set_value(pestana, lista[i]["nombre"], lista[i]["indice_actual"])
	config.save(SAVE_PATH)
	print("¡Ajustes guardados correctamente en disco!")

	# Devuelve la lista pura de opciones con su nombre y valor actual por separado
static func get_opciones_con_valores(pestana: String) -> Array:
	var resultado: Array = []
	if datos_opciones.has(pestana):
		for opt in datos_opciones[pestana]:
			var valor_actual = opt["valores"][opt["indice_actual"]]
			resultado.append({
				"nombre": opt["nombre"],
				"valor": "< " + valor_actual + " >"
			})
	return resultado
	
# Cargar ajustes desde disco (se ejecuta automáticamente al iniciar el juego)
static func cargar_ajustes() -> void:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		for pestana in datos_opciones.keys():
			if config.has_section(pestana):
				var lista = datos_opciones[pestana]
				for i in range(lista.size()):
					var nombre_opt = lista[i]["nombre"]
					# CORREGIDO: Se cambió has_key por has_section_key
					if config.has_section_key(pestana, nombre_opt):
						lista[i]["indice_actual"] = config.get_value(pestana, nombre_opt)
		print("¡Ajustes cargados exitosamente!")
