extends Node3D
## VistaLinterna — concepto: mantén V para entrar en PRIMERA PERSONA con una
## linterna. El jugador se bloquea y miras con el ratón. Suelta V para volver.
## Las FormaSecreta se revelan cuando las apuntas con la linterna.
##
## Ponlo en el mapa (como hijo de la escena, no del jugador). Encuentra al
## jugador por el grupo "Jugador".
##
## Requiere la acción de input "action_first_person" (tecla V).

@export var altura_ojos: float = 0.9      # altura de la cámara sobre el jugador
@export var sensibilidad: float = 0.003
@export var alcance_linterna: float = 12.0
@export var angulo_linterna: float = 28.0  # apertura del cono (grados)
@export var energia_linterna: float = 4.0
@export var color_linterna: Color = Color(1, 0.96, 0.85)
## Si true, V alterna (pulsar entra/sale). Si false, hay que MANTENER V.
@export var alternar: bool = false

var _activa: bool = false
var _jugador: Node3D
var _cam: Camera3D
var _linterna: SpotLight3D
var _cam_previa: Camera3D
var _giro := Vector2.ZERO
var _mouse_previo: int

func _input(event: InputEvent) -> void:
	if alternar:
		if event.is_action_pressed("action_first_person"):
			if _activa: _salir()
			else: _entrar()
	else:
		if event.is_action_pressed("action_first_person"):
			_entrar()
		elif event.is_action_released("action_first_person"):
			_salir()

	if _activa and event is InputEventMouseMotion:
		_giro.x -= event.relative.x * sensibilidad
		_giro.y = clampf(_giro.y - event.relative.y * sensibilidad, -1.4, 1.4)

func _entrar() -> void:
	if _activa:
		return
	_jugador = _buscar_jugador()
	if _jugador == null:
		return
	_activa = true
	# Bloquear al jugador
	if _jugador.has_method("bloquear_jugador"):
		_jugador.bloquear_jugador(true)

	# Cámara en primera persona a la altura de los ojos
	_cam = Camera3D.new()
	_cam.fov = 70
	_jugador.add_child(_cam)
	_cam.position = Vector3(0, altura_ojos, 0)
	_giro = Vector2(_jugador.global_rotation.y, 0.0)

	# Linterna como hija de la cámara (apunta a donde miras)
	_linterna = SpotLight3D.new()
	_linterna.light_energy = energia_linterna
	_linterna.light_color = color_linterna
	_linterna.spot_range = alcance_linterna
	_linterna.spot_angle = angulo_linterna
	_linterna.spot_attenuation = 0.5
	_linterna.add_to_group("linterna")   # las FormaSecreta la buscan por este grupo
	_cam.add_child(_linterna)

	# Guardar y cambiar la cámara activa del viewport
	var vp := _cam.get_viewport()
	_cam_previa = vp.get_camera_3d()
	_cam.make_current()

	# Capturar el ratón para mirar
	_mouse_previo = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _salir() -> void:
	if not _activa:
		return
	_activa = false
	Input.mouse_mode = _mouse_previo
	if is_instance_valid(_cam_previa):
		_cam_previa.make_current()
	if is_instance_valid(_cam):
		_cam.queue_free()
	if _jugador and _jugador.has_method("bloquear_jugador"):
		_jugador.bloquear_jugador(false)
	_cam = null
	_linterna = null

func _process(_delta: float) -> void:
	if _activa and is_instance_valid(_cam):
		_cam.rotation = Vector3(_giro.y, _giro.x, 0)

func _buscar_jugador() -> Node3D:
	for g in ["Jugador", "Player", "jugador", "player"]:
		var n := get_tree().get_first_node_in_group(g)
		if n is Node3D:
			return n
	return null
