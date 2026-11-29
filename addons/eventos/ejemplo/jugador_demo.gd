extends CharacterBody3D
## Jugador sencillo SOLO para la escena de ejemplo (en tu juego usas el tuyo).

@export var speed := 4.0
var can_move := true

func _ready() -> void:
	add_to_group("Jugador")

func bloquear_jugador(bloqueado: bool) -> void:
	can_move = not bloqueado

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	var dir := Vector2.ZERO
	if can_move:
		if InputMap.has_action("move_left"):
			dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		else:
			dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity.x = dir.x * speed
	velocity.z = dir.y * speed
	move_and_slide()
	if dir.length() > 0.1:
		$Cuerpo.rotation.y = lerp_angle($Cuerpo.rotation.y, atan2(-dir.x, -dir.y), 12.0 * delta)
