extends StaticBody3D
## JefeCaja — caja gigante que lanza cajas al jugador cada cierto tiempo.
## Al golpear, el jugador vuelve a su posición inicial (prototipo). El cielo
## se distorsiona mientras el jefe está activo.

const PROYECTIL := preload("res://escenas/minijuegos/arena_jefe/proyectil_caja.tscn")

@export var intervalo: float = 1.5      # segundos entre lanzamientos
@export var fuerza_lanzamiento: float = 10.0
@export var activo: bool = true
## Material de cielo con el parámetro "intensidad" (el WorldEnvironment de la arena).
@export var cielo: ShaderMaterial
@export var distorsion_cielo: float = 1.0

var _t: float = 0.0
var _pos_inicial_jugador: Vector3
var _tiene_pos: bool = false

func _ready() -> void:
	if cielo:
		cielo.set_shader_parameter("intensidad", distorsion_cielo if activo else 0.0)

func _process(delta: float) -> void:
	if not activo:
		return
	var jug := _jugador()
	if jug == null:
		return
	if not _tiene_pos:
		_pos_inicial_jugador = (jug as Node3D).global_position
		_tiene_pos = true

	_t += delta
	if _t >= intervalo:
		_t = 0.0
		_lanzar(jug as Node3D)

func _lanzar(jug: Node3D) -> void:
	var p := PROYECTIL.instantiate()
	get_tree().current_scene.add_child(p)
	# Sale desde el frente del jefe, a media altura
	p.global_position = global_position + Vector3(randf_range(-1.5, 1.5), 1.0, 2.2)
	if p.has_signal("golpe"):
		p.golpe.connect(_on_golpe)
	if p.has_method("lanzar_hacia"):
		# Apunta al torso del jugador (su posición + algo de altura)
		var objetivo: Vector3 = jug.global_position + Vector3(0, 0.6, 0)
		p.lanzar_hacia(objetivo, fuerza_lanzamiento)

func _on_golpe(jugador: Node) -> void:
	# Efecto agresivo: el código del juego se "desgarra".
	var Desgarro = load("res://scripts/entidades/desgarro.gd")
	if Desgarro and Desgarro.has_method("disparar"):
		Desgarro.disparar(get_tree().current_scene, 0.6)

	# Prototipo: al ser golpeado, vuelve al inicio.
	if jugador is Node3D and _tiene_pos:
		(jugador as Node3D).global_position = _pos_inicial_jugador
		if "velocity" in jugador:
			jugador.velocity = Vector3.ZERO

func _jugador() -> Node:
	for g in ["Jugador", "Player", "jugador", "player"]:
		var n := get_tree().get_first_node_in_group(g)
		if n:
			return n
	return null
