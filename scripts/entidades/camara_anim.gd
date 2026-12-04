extends Node3D
## CamaraAnim — animación cinemática de cámara. Reproduce un movimiento scriptado
## (ej: alejarse dando vueltas suaves) y puede distorsionar la pantalla mientras.
## Toma el control de la cámara, hace la animación y la devuelve al terminar.
##
## Pon este nodo en el centro de lo que quieres encuadrar (el "objetivo").
## Dispara con reproducir() desde un trigger, evento o código.

signal terminada

enum Tipo { ALEJAR_ORBITANDO, ORBITAR, ACERCAR }

@export var tipo: Tipo = Tipo.ALEJAR_ORBITANDO
## Duración total de la animación (segundos).
@export var duracion: float = 6.0
## Distancia inicial y final de la cámara al objetivo.
@export var dist_inicial: float = 4.0
@export var dist_final: float = 12.0
## Altura de la cámara respecto al objetivo.
@export var altura: float = 2.0
## Cuántas vueltas da en toda la animación (poco = suave, no marea).
@export var vueltas: float = 0.5
## Punto al que mira la cámara (vacío = este nodo).
@export var mirar_a: NodePath

@export_group("Distorsión")
## Shader de pantalla que se aplica durante la animación (vacío = ninguno).
@export_file("*.gdshader") var shader_distorsion: String = "res://addons/fx_lab/shaders/pantalla/mareo.gdshader"
## Parámetro del shader que se anima. Según el shader:
## mareo/ojo_de_pez/aberracion/desenfoque_radial = "fuerza"; glitch = "intensidad".
@export var param_distorsion: String = "fuerza"
## Valor máximo de la distorsión. El shader "mareo" va de 0 a ~0.05, así que
## para ese usa valores pequeños; glitch admite hasta 1.
@export var distorsion_max: float = 0.03
## Si true, bloquea al jugador durante la animación.
@export var bloquear_jugador: bool = true

var _cam: Camera3D
var _cam_previa: Camera3D
var _fx: ShaderMaterial
var _reproduciendo: bool = false

## Reproduce la animación. Usa await para esperar a que termine.
func reproducir() -> void:
	if _reproduciendo:
		return
	_reproduciendo = true

	var jug := get_tree().get_first_node_in_group("Jugador")
	if bloquear_jugador and jug and jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(true)

	# Cámara temporal que hace la animación
	_cam = Camera3D.new()
	_cam.fov = 60
	_cam.far = 2000.0
	add_child(_cam)
	_cam.top_level = true
	_cam_previa = _cam.get_viewport().get_camera_3d()
	_cam.make_current()

	# Distorsión de pantalla (si hay ScreenFX y shader)
	_activar_distorsion(true)

	var centro := global_position
	var objetivo_mirar := centro
	var m := get_node_or_null(mirar_a) as Node3D
	if m:
		objetivo_mirar = m.global_position

	var t := 0.0
	while t < duracion:
		t += get_process_delta_time()
		var p := clampf(t / duracion, 0.0, 1.0)
		var e := _suave(p)                      # curva suave (ease in-out)

		var dist := lerpf(dist_inicial, dist_final, e) if tipo != Tipo.ORBITAR else dist_inicial
		if tipo == Tipo.ACERCAR:
			dist = lerpf(dist_final, dist_inicial, e)
		var ang := e * vueltas * TAU
		var pos := centro + Vector3(sin(ang) * dist, altura, cos(ang) * dist)
		_cam.global_position = pos
		_cam.look_at(objetivo_mirar, Vector3.UP)

		# La distorsión sube y baja en forma de campana (máx a la mitad)
		if _fx:
			var curva := sin(p * PI) * distorsion_max
			_fx.set_shader_parameter(param_distorsion, curva)
		await get_tree().process_frame

	_terminar(jug)

func _terminar(jug) -> void:
	_activar_distorsion(false)
	if is_instance_valid(_cam_previa):
		_cam_previa.make_current()
	if is_instance_valid(_cam):
		_cam.queue_free()
	if bloquear_jugador and jug and jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(false)
	_reproduciendo = false
	terminada.emit()

func _activar_distorsion(on: bool) -> void:
	if on:
		if shader_distorsion == "" or not ResourceLoader.exists(shader_distorsion):
			return
		var screenfx = _screenfx()
		if screenfx == null:
			return
		_fx = screenfx.add(load(shader_distorsion))
		if _fx:
			_fx.set_shader_parameter(param_distorsion, 0.0)
	else:
		if _fx:
			var screenfx = _screenfx()
			if screenfx:
				screenfx.remove(_fx)
			_fx = null

## El ScreenFX activo de la escena (lo crea tu nodo ScreenFX en el nivel).
func _screenfx():
	return ScreenFX.main if is_instance_valid(ScreenFX.main) else null

## Curva suave ease in-out (evita marear).
func _suave(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _on_trigger_3_activado(jugador: Node) -> void:
	reproducir()
	await terminada
