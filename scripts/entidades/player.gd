extends CharacterBody3D
## Jugador — sprite en mundo 3D estilo Petscop.
##
## Compatible con el addon "camaras" (CamaraJuego3D lo sigue por el grupo
## "Jugador") y con "eventos" (usa bloquear_jugador / ocupado).
## La cámara NO va aquí: la pone cada nivel con un CamaraJuego3D.
##
## Nodos esperados en la escena: "Colision" (CollisionShape3D) y "Sprite" (AnimatedSprite3D).

@export var velocidad: float = 4.0
## Fuerza con la que empuja cajas (RigidBody3D).
@export var fuerza_empuje: float = 3.0
## Si true, el sprite gira alrededor del eje Y para mirar siempre a la cámara
## (billboard vertical). Si false, queda fijo en el mundo (tu elección).
@export var mirar_a_camara: bool = false
## Fotogramas por segundo de la animación de caminado.
@export var fps_animacion: float = 8.0

const BASE := "res://assets/sprites/player/"
const DIRS := {
	"down": "spr_player_move_down",
	"up": "spr_player_move_up",
	"left": "spr_player_move_left",
	"right": "spr_player_move_right",
}
const N_FRAMES := 4

var can_move: bool = true
var _dir_actual: String = "down"   # última dirección mirada (para el quieto)

@onready var _sprite: AnimatedSprite3D = $Sprite

func _ready() -> void:
	add_to_group("Jugador")   # el grupo que esperan camaras/eventos

	# --- Construye las animaciones desde las carpetas de sprites ---
	_sprite.sprite_frames = _construir_frames()
	# Aspecto estilo pixel-art en 3D
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD   # bordes nítidos + buena profundidad
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if mirar_a_camara else BaseMaterial3D.BILLBOARD_DISABLED
	_sprite.animation = _dir_actual
	_sprite.frame = 0

func _construir_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim in DIRS:
		var carpeta: String = DIRS[anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, fps_animacion)
		sf.set_animation_loop(anim, true)
		for i in N_FRAMES:
			var ruta := "%s%s/%s_%d.png" % [BASE, carpeta, carpeta, i]
			if ResourceLoader.exists(ruta):
				sf.add_frame(anim, load(ruta))
	return sf

func _physics_process(delta: float) -> void:
	# Gravedad (por si el suelo no es perfectamente plano)
	if not is_on_floor():
		velocity += get_gravity() * delta

	# ¿Puede moverse? Bloqueado por evento/cámara o por diálogo abierto.
	var bloqueado := not can_move
	var dlg := get_node_or_null("/root/Dialog")
	if dlg and dlg.activo:
		bloqueado = true

	var dir := Vector2.ZERO
	if not bloqueado:
		if InputMap.has_action("move_left"):
			dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		else:
			dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	velocity.x = dir.x * velocidad
	velocity.z = dir.y * velocidad
	move_and_slide()
	_empujar_cuerpos()

	_actualizar_animacion(dir)

## Empuja las cajas (RigidBody3D) con las que choca al caminar.
func _empujar_cuerpos() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var cuerpo := c.get_collider()
		if cuerpo is RigidBody3D:
			var empuje := -c.get_normal()
			empuje.y = 0.0
			(cuerpo as RigidBody3D).apply_central_impulse(empuje * fuerza_empuje)

func _actualizar_animacion(dir: Vector2) -> void:
	if dir.length() < 0.1:
		# Quieto: primer frame de la última dirección
		_sprite.animation = _dir_actual
		_sprite.frame = 0
		_sprite.stop()
		return

	# Elige dirección según el eje dominante del movimiento
	if abs(dir.x) > abs(dir.y):
		_dir_actual = "left" if dir.x < 0 else "right"
	else:
		_dir_actual = "up" if dir.y < 0 else "down"

	if _sprite.animation != _dir_actual:
		_sprite.animation = _dir_actual
	if not _sprite.is_playing():
		_sprite.play()

# ================================================================= interfaz

## Lo llama el sistema de eventos/cámara para congelar al jugador.
func bloquear_jugador(bloqueado: bool) -> void:
	can_move = not bloqueado
	if bloqueado:
		velocity.x = 0.0
		velocity.z = 0.0

## True si el jugador está ocupado (bloqueado o en diálogo). Lo consulta
## ZonaCamara3D antes de disparar interacciones.
func ocupado() -> bool:
	var dlg := get_node_or_null("/root/Dialog")
	return (not can_move) or (dlg != null and dlg.activo)
