extends Control
## Ejemplo: cómo conectar los menús diseñados en la pestaña "Menús".
## El diseño está en res://menus/*.json y los textos en res://lang/*.json.

const IDIOMAS := ["es", "en"] # mismo orden que las opciones del desplegable "idioma"

var principal: UIMenu
var opciones: UIMenu

func _ready() -> void:
	principal = UIMenu.open("res://menus/principal.json", self)
	principal.action.connect(_on_action)

	opciones = UIMenu.open("res://menus/opciones.json", self)
	opciones.action.connect(_on_action)
	opciones.visible = false

func _on_action(accion: String, _id: String, valor) -> void:
	match accion:
		"jugar":
			print("Aquí cargarías el nivel")
			# get_tree().change_scene_to_file("res://scenes/nivel_1.tscn")
		"opciones":
			_mostrar(opciones)
			opciones.get_element("idioma").select(max(IDIOMAS.find(UIStrings.language), 0))
		"creditos":
			print("Aquí abrirías los créditos")
		"salir":
			get_tree().quit()
		"calificar":
			OS.shell_open("https://play.google.com/store/apps/details?id=com.tuestudio.tujuego")
		"volumen":
			AudioServer.set_bus_volume_db(0, linear_to_db(valor))
		"pantalla_completa":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if valor else DisplayServer.WINDOW_MODE_WINDOWED)
		"vibracion":
			print("Vibración: ", valor)
		"idioma":
			UIStrings.set_language(IDIOMAS[valor]) # todos los menús abiertos se traducen solos
		"back":
			if opciones.visible:
				_mostrar(principal)

func _mostrar(menu: UIMenu) -> void:
	principal.visible = menu == principal
	opciones.visible = menu == opciones
	menu.focus_default()
