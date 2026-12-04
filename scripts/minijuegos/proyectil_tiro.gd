extends Area3D
## ProyectilTiro — caja que vuela recta hacia donde apuntaste. Al tocar un
## "blanco" lo destruye y avisa al minijuego. Se autodestruye tras unos segundos.

signal impacto(blanco: Node)

var velocidad_vec: Vector3 = Vector3.ZERO

func _ready() -> void:
	body_entered.connect(_on_body)
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(self):
		queue_free()

func _physics_process(delta: float) -> void:
	global_position += velocidad_vec * delta

func _on_body(b: Node) -> void:
	if b.is_in_group("blanco"):
		impacto.emit(b)
		b.queue_free()
		queue_free()
