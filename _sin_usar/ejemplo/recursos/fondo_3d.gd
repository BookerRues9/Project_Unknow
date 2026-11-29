extends Node3D
## Fondo 3D de ejemplo: gira los objetos y mueve la cámara suavemente.
func _process(delta: float) -> void:
	$Anillo.rotate_y(delta * 0.6)
	$Anillo.rotate_x(delta * 0.25)
	$Cubos.rotate_y(-delta * 0.2)
	$Camara.position.y = 0.6 + sin(Time.get_ticks_msec() / 1500.0) * 0.2
