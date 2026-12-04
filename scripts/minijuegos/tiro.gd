extends Node3D
## MinijuegoTiro — apunta con el ratón, click izquierdo dispara una caja. Atínale
## a los blancos: desaparecen y suman puntos. El tiempo se agota. Funciona dentro
## del SubViewport (convierte la posición del ratón) o suelto como alternativa.

signal terminado(puntuacion: int)

const PROYECTIL := preload("res://escenas/minijuegos/tiro/proyectil.tscn")
const BLANCO := preload("res://escenas/minijuegos/tiro/blanco.tscn")

@export var tiempo_limite: float = 30.0
@export var velocidad_proyectil: float = 30.0
@export var num_blancos: int = 4
## Zona donde aparecen los blancos (ancho, alto, fondo) alrededor de ZonaBlancos.
@export var zona_blancos: Vector3 = Vector3(8, 4, 2)

var _puntuacion: int = 0
var _tiempo: float = 0.0
var _activo: bool = false

@onready var _cam: Camera3D = $Camara
@onready var _spawn: Node3D = $PuntoDisparo
@onready var _zona: Node3D = $ZonaBlancos
@onready var _lbl_score: Label = $HUD/Puntuacion
@onready var _lbl_time: Label = $HUD/Tiempo

func _ready() -> void:
	_tiempo = tiempo_limite
	_activo = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in num_blancos:
		_spawn_blanco()
	_actualizar_hud()

func _process(delta: float) -> void:
	if not _activo:
		return
	_tiempo -= delta
	if _tiempo <= 0.0:
		_tiempo = 0.0
		_fin()
	_actualizar_hud()

func _input(event: InputEvent) -> void:
	if not _activo:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_disparar()

func _disparar() -> void:
	# Posición del ratón en el viewport de la cámara (sirve dentro del SubViewport).
	var mp := _cam.get_viewport().get_mouse_position()
	var dir := _cam.project_ray_normal(mp)

	var p := PROYECTIL.instantiate()
	add_child(p)
	p.global_position = _spawn.global_position
	p.velocidad_vec = dir * velocidad_proyectil
	if p.has_signal("impacto"):
		p.impacto.connect(_on_impacto)

func _on_impacto(_blanco: Node) -> void:
	_puntuacion += 1
	_actualizar_hud()
	_spawn_blanco()   # reponer uno nuevo

func _spawn_blanco() -> void:
	var b := BLANCO.instantiate()
	add_child(b)
	var c := _zona.global_position
	b.global_position = c + Vector3(
		randf_range(-zona_blancos.x, zona_blancos.x) * 0.5,
		randf_range(-zona_blancos.y, zona_blancos.y) * 0.5,
		randf_range(-zona_blancos.z, zona_blancos.z) * 0.5)

func _actualizar_hud() -> void:
	if _lbl_score:
		_lbl_score.text = "Puntos: %d" % _puntuacion
	if _lbl_time:
		_lbl_time.text = "Tiempo: %d" % ceil(_tiempo)

func _fin() -> void:
	_activo = false
	if _lbl_time:
		_lbl_time.text = "FIN"
	# Borra los blancos que queden.
	for b in get_tree().get_nodes_in_group("blanco"):
		b.queue_free()
	terminado.emit(_puntuacion)
