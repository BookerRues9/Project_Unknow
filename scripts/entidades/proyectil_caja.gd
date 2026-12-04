extends RigidBody3D
## ProyectilCaja — caja que el jefe lanza. Al tocar al jugador emite "golpe" y
## se destruye. Se autodestruye tras unos segundos si no golpea nada.

signal golpe(jugador: Node)

@export var vida_segundos: float = 6.0

func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	gravity_scale = 0.0          # vuela recto, no cae al suelo
	body_entered.connect(_on_choque)
	await get_tree().create_timer(vida_segundos).timeout
	if is_instance_valid(self):
		queue_free()

func _on_choque(body: Node) -> void:
	for g in ["Jugador", "Player", "jugador", "player"]:
		if body.is_in_group(g):
			golpe.emit(body)
			queue_free()
			return

## Lánzala en línea recta hacia 'destino' (ya a la altura del jugador).
func lanzar_hacia(destino: Vector3, velocidad: float) -> void:
	var dir := (destino - global_position).normalized()
	linear_velocity = dir * velocidad
	# Girito lento para que se vea viva, sin desviar la trayectoria.
	angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), 0)
