extends CharacterBody3D
## CajaEmpujable — se agarra con Z y se mueve RÍGIDA con el jugador (sin física).
## Mantén Z cerca de la caja y muévete: la caja te sigue en línea recta,
## empujando o jalando. Suelta Z para dejarla. Choca con las paredes (capa 1).
##
## Dale un "id" si usas varias.

@export var id: String = ""
## Distancia a la que puedes agarrarla.
@export var dist_agarre: float = 1.6
@export var grupo_jugador: String = "Jugador"

var _agarrada: bool = false
var _jug: Node3D = null
var _ult_pos_jug: Vector3 = Vector3.ZERO

func _ready() -> void:
	add_to_group("caja_empujable")

func _physics_process(_delta: float) -> void:
	var jug := _buscar_jugador()
	var z := Input.is_action_pressed("action_z")
	var cerca := jug != null and global_position.distance_to(jug.global_position) <= dist_agarre

	if z and cerca and not _agarrada:
		_agarrar(jug)
	elif _agarrada and (not z or jug == null \
			or global_position.distance_to(jug.global_position) > dist_agarre + 1.0):
		_soltar()

	if _agarrada and is_instance_valid(_jug):
		# Mueve la caja el MISMO desplazamiento que hizo el jugador este frame.
		var mov := _jug.global_position - _ult_pos_jug
		mov.y = 0.0
		if mov.length() > 0.0001:
			var choque := move_and_collide(mov)
			# Si choca con una pared, empuja al jugador de vuelta para que no se separen.
			if choque and is_instance_valid(_jug):
				_jug.global_position -= choque.get_remainder()
		_ult_pos_jug = _jug.global_position

func _agarrar(jug: Node3D) -> void:
	_agarrada = true
	_jug = jug
	_ult_pos_jug = jug.global_position
	# El jugador deja de chocar con esta caja mientras la arrastra (no se pelean).
	if jug.has_method("add_collision_exception_with"):
		jug.add_collision_exception_with(self)

func _soltar() -> void:
	if is_instance_valid(_jug) and _jug.has_method("remove_collision_exception_with"):
		_jug.remove_collision_exception_with(self)
	_agarrada = false
	_jug = null

func _buscar_jugador() -> Node3D:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		var n := get_tree().get_first_node_in_group(g)
		if n is Node3D:
			return n
	return null
