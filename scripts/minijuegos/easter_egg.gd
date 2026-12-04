extends Node3D
## EasterEgg — cinemática PLACEHOLDER para el final secreto (indicios de secuela).
## Todo oscuro, un foco ilumina una caja en el centro, la cámara del juego apunta
## a la caja, y sale un diálogo. Caja y textos son provisionales.
##
## Dispara con reproducir() (o déjalo en autoplay activando "auto").

signal terminada

## Reproducir solo al entrar a la escena.
@export var auto: bool = true
## Claves de Lang (o texto literal) que dice la caja de diálogo.
@export var dialogos: Array[String] = ["...", "aun queda algo por descubrir.", "[continuara]"]

@onready var _caja: Node3D = $Caja
@onready var _foco: SpotLight3D = $Foco

func _ready() -> void:
	if auto:
		reproducir()

func reproducir() -> void:
	# Apuntar la cámara del juego a la caja.
	var cam := get_tree().get_first_node_in_group("camara_juego") as Camera3D
	if cam:
		cam.set_process(false)          # dejar de seguir al jugador
		cam.set_physics_process(false)
		cam.look_at_from_position(_caja.global_position + Vector3(0, 1.5, 4), _caja.global_position + Vector3(0, 0.5, 0), Vector3.UP)

	await get_tree().create_timer(1.0).timeout

	# Mostrar el diálogo.
	var dlg := get_node_or_null("/root/Dialog")
	if dlg and not dialogos.is_empty():
		for clave in dialogos:
			dlg.message(clave)
	terminada.emit()
