@tool
class_name CamaraFondoMenu3D
extends Camera3D
## Cámara para los mapas de fondo del menú (estilo Half-Life 2).
## Ponla en tu escena de fondo. Modos:
##  - Quieta: se queda en su sitio con un balanceo suave (como si respirara).
##  - Orbitar: gira despacio alrededor del objetivo.
##  - Recorrido: pasa por sus hijos Marker3D (o los de «puntos»), uno tras otro, y vuelve a empezar.
##  - Ir y volver: va del primer punto al último y regresa.
## Los Marker3D usan su posición Y su rotación: colócalos mirando a donde quieres.

enum Modo { QUIETA, ORBITAR, RECORRIDO, IR_Y_VOLVER }

@export var modo: Modo = Modo.QUIETA
## Segundos que tarda en ir de un punto a otro (o en dar una vuelta al orbitar).
@export_range(0.5, 300.0, 0.5) var duracion := 12.0
## Segundos que se queda quieta en cada punto (Recorrido / Ir y volver).
@export_range(0.0, 60.0, 0.5) var pausa := 2.0
## Balanceo suave (0 = nada).
@export_range(0.0, 1.0, 0.01) var balanceo := 0.15
@export_range(0.0, 5.0, 0.05) var velocidad_balanceo := 0.4
## Nodo con Marker3D dentro para el recorrido (vacío = los hijos de esta cámara).
@export var puntos: NodePath
## Mira siempre a este nodo (opcional). En Orbitar es el centro.
@export var mirar_a: NodePath
## Orbitar: radio y altura respecto al objetivo (0 = los calcula de donde está la cámara).
@export var radio_orbita := 0.0
@export var altura_orbita := 0.0
## Moverse también en el editor (para ver cómo queda).
@export var previsualizar_en_editor := false

var _t := 0.0
var _inicio: Transform3D
var _iniciada := false

func _ready() -> void:
	_inicio = transform
	_iniciada = true
	if not Engine.is_editor_hint():
		make_current()

func _lista() -> Array[Node3D]:
	var p := get_node_or_null(puntos) if not puntos.is_empty() else self
	var out: Array[Node3D] = []
	if p:
		for c in p.get_children():
			if c is Marker3D:
				out.append(c)
	return out

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not previsualizar_en_editor:
		if _iniciada and _t != 0.0:
			_t = 0.0
			transform = _inicio
		return
	_t += delta
	var xf := _inicio
	var objetivo := get_node_or_null(mirar_a) as Node3D
	match modo:
		Modo.ORBITAR:
			# todo en el espacio del padre de la cámara
			var centro := _a_local(objetivo.global_position) if objetivo else _inicio.origin - _inicio.basis.z * 5.0
			var desde := _inicio.origin - centro
			var r := radio_orbita if radio_orbita > 0.0 else maxf(Vector2(desde.x, desde.z).length(), 0.5)
			var h := altura_orbita if altura_orbita != 0.0 else desde.y
			var a := atan2(desde.z, desde.x) + TAU * _t / duracion
			var pos := centro + Vector3(cos(a) * r, h, sin(a) * r)
			xf = Transform3D(Basis.looking_at(centro - pos, Vector3.UP), pos)
		Modo.RECORRIDO, Modo.IR_Y_VOLVER:
			var l := _lista()
			if l.size() >= 2:
				var tramos := l.size() if modo == Modo.RECORRIDO else (l.size() - 1) * 2
				var por_tramo := duracion + pausa
				var k := fmod(_t, por_tramo * tramos)
				var i := int(k / por_tramo)
				var f := clampf((fmod(k, por_tramo) - pausa) / duracion, 0.0, 1.0)
				var a_i: int
				var b_i: int
				if modo == Modo.RECORRIDO:
					a_i = i
					b_i = (i + 1) % l.size()
				else:
					var n := l.size() - 1
					a_i = i if i < n else 2 * n - i
					b_i = a_i + 1 if i < n else a_i - 1
				var ta := _local(l[a_i])
				var tb := _local(l[b_i])
				xf = ta.interpolate_with(tb, smoothstep(0.0, 1.0, f))
			elif l.size() == 1:
				xf = _local(l[0])
	if objetivo and modo != Modo.ORBITAR:
		xf = Transform3D(Basis.looking_at(_a_local(objetivo.global_position) - xf.origin, Vector3.UP), xf.origin)
	if balanceo > 0.0:
		var s := _t * velocidad_balanceo
		var giro := Vector3(sin(s * 1.3) * 0.6, sin(s * 0.9), sin(s * 0.7) * 0.3) * deg_to_rad(balanceo * 6.0)
		xf.basis = xf.basis * Basis.from_euler(giro)
		xf.origin += Vector3(sin(s * 0.8), sin(s * 1.1) * 0.5, 0) * balanceo * 0.15
	transform = xf

## Transformación del marcador en el espacio del padre de la cámara.
## (Si el marcador es hijo de la cámara, se usa donde estaba al empezar.)
func _local(m: Node3D) -> Transform3D:
	if m.get_parent() == self:
		return _inicio * m.transform
	var padre := get_parent() as Node3D
	return padre.global_transform.affine_inverse() * m.global_transform if padre else m.global_transform

func _a_local(p: Vector3) -> Vector3:
	var padre := get_parent() as Node3D
	return padre.global_transform.affine_inverse() * p if padre else p
