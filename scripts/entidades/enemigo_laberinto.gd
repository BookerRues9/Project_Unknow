@tool
extends CharacterBody3D
## EnemigoLaberinto — vive en una zona, persigue al jugador solo mientras está
## dentro de esa zona, y vuelve a su sitio cuando el jugador sale. Al atrapar al
## jugador: pantalla NEGRA de golpe, lo manda a su posición inicial (o cambia de
## escena en el nivel final) y luego hace fade out para quitar el negro.
##
## Es @tool solo para ver el sprite en el editor; la IA corre al ejecutar.
## Para navegar el laberinto, hornea un NavigationRegion3D sobre el piso.
## Nodos: "Sprite" (Sprite3D), "Colision" (CollisionShape3D), "Agente" (NavigationAgent3D).

@export_group("Apariencia")
@export var sprite_enemigo: Texture2D:
	set(v):
		sprite_enemigo = v
		_apariencia()
@export var pixel_size: float = 0.02:
	set(v):
		pixel_size = v
		_apariencia()
@export var mirar_a_camara: bool = false:
	set(v):
		mirar_a_camara = v
		_apariencia()

@export_group("Comportamiento")
@export var velocidad: float = 2.5
## Distancia a la que atrapa al jugador.
@export var radio_atrapar: float = 0.8
## Area3D que delimita su territorio. Solo persigue si el jugador está dentro.
## Puedes usar aquí tu ZonaOscura. Vacío = persigue en cualquier lado.
@export var zona: NodePath
## Si no hay zona definida, vaga dentro de este radio alrededor de su inicio.
@export var radio_vagar: float = 4.0
@export var grupo_jugador: String = "Jugador"

@export_group("Al atrapar")
## A dónde mandar al jugador (un Marker3D/Node3D). Vacío = a su posición inicial.
@export var salida: NodePath
## Si pones una escena, CAMBIA a ella en vez de teletransportar (nivel final).
@export_file("*.tscn") var escena_final: String = ""
## Segundos en ponerse negro. 0 = de golpe (lo que pediste).
@export var fade_negro: float = 0.0
## Segundos del fade out para quitar el negro.
@export var fade_out: float = 0.8

var _atrapando: bool = false
var _home: Vector3
var _pos_inicial_jugador: Vector3
var _tiene_pos_inicial: bool = false
var _destino_vagar: Vector3
var _tiene_destino_vagar: bool = false
var _timer_vagar: float = 0.0
var _zona_valida: bool = false
var _zona_centro: Vector3
var _zona_medios: Vector3

@onready var _agente: NavigationAgent3D = $Agente

func _ready() -> void:
	_apariencia()
	if Engine.is_editor_hint():
		return
	_home = global_position
	_agente.path_desired_distance = 0.4
	_agente.target_desired_distance = 0.4
	_cachear_zona()

func _apariencia() -> void:
	var s := get_node_or_null("Sprite") as Sprite3D
	if s == null:
		return
	if sprite_enemigo:
		s.texture = sprite_enemigo
	s.pixel_size = pixel_size
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if mirar_a_camara else BaseMaterial3D.BILLBOARD_DISABLED

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _atrapando:
		return
	# Red de seguridad: si se cayó del mapa, vuelve a su sitio.
	if global_position.y < _home.y - 15.0:
		global_position = _home
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity += get_gravity() * delta

	var jug := _jugador()
	if jug == null:
		move_and_slide()
		return

	# Guarda la posición inicial del jugador la primera vez que lo ve.
	if not _tiene_pos_inicial:
		_pos_inicial_jugador = (jug as Node3D).global_position
		_tiene_pos_inicial = true

	# ¿El jugador está dentro de la zona del enemigo?
	if _jugador_en_zona(jug):
		var dist := global_position.distance_to((jug as Node3D).global_position)
		if dist <= radio_atrapar:
			_atrapar(jug)
			return
		_mover_hacia((jug as Node3D).global_position)   # perseguir
	else:
		_vagar(delta)   # el jugador no está en la zona: vaga aleatoriamente

func _mover_hacia(objetivo: Vector3) -> void:
	# Si ya está prácticamente ahí, se queda quieto.
	if global_position.distance_to(objetivo) < 0.3:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	_agente.target_position = objetivo
	var destino := _agente.get_next_path_position()
	# Sin navmesh útil -> ir directo (respaldo)
	if _agente.is_navigation_finished() or global_position.distance_to(destino) < 0.05:
		destino = objetivo
	var dir := destino - global_position
	dir.y = 0.0
	dir = dir.normalized()
	velocity.x = dir.x * velocidad
	velocity.z = dir.z * velocidad
	move_and_slide()

## Deambula hacia puntos aleatorios dentro de su zona (o radio alrededor del inicio).
func _vagar(delta: float) -> void:
	_timer_vagar -= delta
	if not _tiene_destino_vagar or _timer_vagar <= 0.0 or global_position.distance_to(_destino_vagar) < 0.5:
		_destino_vagar = _punto_aleatorio()
		_tiene_destino_vagar = true
		_timer_vagar = randf_range(2.0, 4.0)
	_mover_hacia(_destino_vagar)

func _punto_aleatorio() -> Vector3:
	if _zona_valida:
		var x := _zona_centro.x + randf_range(-_zona_medios.x, _zona_medios.x)
		var z := _zona_centro.z + randf_range(-_zona_medios.z, _zona_medios.z)
		return Vector3(x, global_position.y, z)
	var ang := randf() * TAU
	var r := randf() * radio_vagar
	return _home + Vector3(cos(ang) * r, 0.0, sin(ang) * r)

func _cachear_zona() -> void:
	_zona_valida = false
	if zona.is_empty():
		return
	var area := get_node_or_null(zona) as Area3D
	if area == null:
		return
	for c in area.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var box := (c as CollisionShape3D).shape as BoxShape3D
			var g := area.global_transform * (c as CollisionShape3D).transform
			_zona_centro = g.origin
			_zona_medios = box.size * 0.5
			_zona_valida = true
			return

func _jugador_en_zona(jug: Node) -> bool:
	if zona.is_empty():
		return true   # sin zona definida: siempre activo
	var area := get_node_or_null(zona) as Area3D
	if area == null:
		return true
	return area.overlaps_body(jug)

func _atrapar(jug: Node) -> void:
	if _atrapando:
		return
	_atrapando = true
	if jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(true)

	var st := get_node_or_null("/root/SceneTransition")

	# NIVEL FINAL: negro de golpe -> cambia de escena -> fade out (lo hace change_scene).
	if escena_final != "" and st and st.has_method("change_scene"):
		await st.change_scene(escena_final, 0, 0.0)   # 0.0 = negro instantáneo
		_atrapando = false
		return

	# MAPA DE PRUEBAS: negro de golpe -> a la posición inicial -> fade out.
	if st and st.has_method("oscurecer"):
		await st.oscurecer(fade_negro)   # fade_negro = 0 -> instantáneo

	var destino := _pos_inicial_jugador
	var marca := get_node_or_null(salida) as Node3D
	if marca:
		destino = marca.global_position
	if jug is Node3D and _tiene_pos_inicial:
		(jug as Node3D).global_position = destino
		if "velocity" in jug:
			jug.velocity = Vector3.ZERO

	if st and st.has_method("aclarar"):
		await st.aclarar(fade_out)

	if jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(false)
	_atrapando = false

func _jugador() -> Node:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		var n := get_tree().get_nodes_in_group(g)
		if n.size() > 0:
			return n[0]
	return null
