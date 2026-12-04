extends Node3D
## Cinematica — anima la CÁMARA DEL JUEGO (CamaraJuego3D) con una animación hecha
## en el AnimationPlayer. No cambia de cámara: pausa el seguimiento de la cámara
## del juego y copia en ella el movimiento animado. Al terminar, la cámara vuelve
## a seguir al jugador normalmente.
##
## Nodos: "Camara" (Camera3D fantasma, solo para animar) y "AnimationPlayer".
## Tú animas el nodo "Camara" en la línea de tiempo; la del juego copia eso.
## Dispara con reproducir().

signal terminada

## Nombre de la animación del AnimationPlayer (NO debe estar en bucle).
@export var animacion: String = "alejar_girando"
@export var bloquear_jugador: bool = true

@export_group("Distorsión (opcional)")
@export_file("*.gdshader") var shader_distorsion: String = ""
## mareo/ojo_de_pez/aberracion = "fuerza"; glitch = "intensidad".
@export var param_distorsion: String = "fuerza"
@export var distorsion_max: float = 0.03

@onready var _fantasma: PuntoCamara3D = $Camara
@onready var _anim: AnimationPlayer = $AnimationPlayer

var _cam_juego: Camera3D
var _fx: ShaderMaterial
var _reproduciendo: bool = false

func reproducir() -> void:
	if _reproduciendo:
		return
	if not _anim.has_animation(animacion):
		push_warning("Cinematica: no existe la animación '%s'" % animacion)
		return
	_cam_juego = _buscar_camara_juego()
	if _cam_juego == null:
		push_warning("Cinematica: no encontré la cámara del juego (grupo 'camara_juego')")
		return
	_reproduciendo = true

	var jug := get_tree().get_first_node_in_group("Jugador")
	if bloquear_jugador and jug and jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(true)

	# Pausar el seguimiento de la cámara del juego (deja de seguir al jugador).
	_cam_juego.set_process(false)
	_cam_juego.set_physics_process(false)

	_activar_distorsion(true)
	_anim.play(animacion)
	await _anim.animation_finished
	_activar_distorsion(false)

	# Reanudar la cámara del juego.
	if is_instance_valid(_cam_juego):
		_cam_juego.set_process(true)
		_cam_juego.set_physics_process(true)
	if bloquear_jugador and jug and jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(false)
	_reproduciendo = false
	terminada.emit()

func _process(_delta: float) -> void:
	# Mientras corre: copiar el movimiento de la cámara fantasma a la del juego.
	if not _reproduciendo:
		return
	if is_instance_valid(_cam_juego) and is_instance_valid(_fantasma):
		_cam_juego.global_transform = _fantasma.global_transform
		_cam_juego.fov = _fantasma.fov
	# Distorsión en campana (máx a la mitad).
	if _fx and _anim.current_animation_length > 0.0:
		var p := _anim.current_animation_position / _anim.current_animation_length
		_fx.set_shader_parameter(param_distorsion, sin(p * PI) * distorsion_max)

func _buscar_camara_juego() -> Camera3D:
	var n := get_tree().get_first_node_in_group("camara_juego")
	return n as Camera3D

func _activar_distorsion(on: bool) -> void:
	if on:
		if shader_distorsion == "" or not ResourceLoader.exists(shader_distorsion):
			return
		if not is_instance_valid(ScreenFX.main):
			return
		_fx = ScreenFX.main.add(load(shader_distorsion))
		if _fx:
			_fx.set_shader_parameter(param_distorsion, 0.0)
	else:
		if _fx and is_instance_valid(ScreenFX.main):
			ScreenFX.main.remove(_fx)
		_fx = null


func _on_trigger_3_activado(jugador: Node) -> void:
	pass # Replace with function body.
