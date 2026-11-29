extends Control

@onready var pantalla_juego = $Centrador/ContenedorJuego/PantallaJuego
@onready var capa_ui = $CapaUI

func _ready():
	# Le pasamos las referencias globales al GameManager
	GameManager.viewport_juego = pantalla_juego
	GameManager.capa_ui = capa_ui
	
	# Iniciamos el juego
	GameManager.cambiar_escena_en_viewport("res://escenas/main/intro/intro.tscn")
