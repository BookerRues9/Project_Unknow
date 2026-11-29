@tool
@icon("res://addons/camaras/icons/director.svg")
class_name CamaraJuego3D
extends Camera3D
## La cámara del nivel (estilo Petscop). Ponla donde quieras respecto al jugador:
## al empezar guarda ese encuadre y lo mantiene al seguirlo.
## Si en el nivel hay PuntoCamara3D, cambia sola de plano según dónde esté el
## jugador (sin triggers). Las ZonaCamara3D y Eventos pueden forzar un plano.
##
## Desde código:  $CamaraJuego3D.forzar($PuntoCamara3D)   $CamaraJuego3D.liberar()

signal cambio_de_plano(punto: Node)

enum Modo { SEGUIR, FIJA, MIRAR }

## A quién sigue / mira. Vacío = el jugador (grupo Jugador / Player).
@export var objetivo: NodePath
## Qué hace cuando ningún PuntoCamara3D está activo.
@export var modo_normal: Modo = Modo.SEGUIR
## Usar los PuntoCamara3D del nivel automáticamente.
@export var usar_puntos := true

@export_group("Seguir")
@export var seguir_x := true
@export var seguir_y := false
@export var seguir_z := true
## El jugador puede moverse esto sin que la cámara se mueva.
@export var zona_muerta := Vector3(1.0, 0.5, 0.5)
@export var usar_limites := false
@export var limite_min := Vector3(-20, -20, -20)
@export var limite_max := Vector3(20, 20, 20)
## Altura del punto del jugador al que mira (modo Mirar).
@export var altura_mira := 1.0

@export_group("Bordes de la pantalla")
## Si el jugador se acerca al borde de la pantalla, la cámara se desplaza para no perderlo
## (en modo Fija, Seguir y en los puntos que lo tengan activado).
@export var seguir_bordes := true
## Qué tan cerca del borde (0.2 = 20 % de la pantalla).
@export var margen_bordes := Vector2(0.2, 0.2)
## Al llegar arriba/abajo de la pantalla: 0 = adelante/atrás (cámara inclinada), 1 = arriba/abajo, 2 = no se mueve.
@export_enum("Adelante / atrás", "Arriba / abajo", "No") var bordes_vertical := 0
## Altura del punto del jugador que no debe salirse (más o menos su pecho).
@export var altura_jugador := 0.8

@export_group("Movimiento")
## Qué tan rápido alcanza su posición (0 = rígida).
@export_range(0.0, 30.0, 0.1) var suavidad := 6.0
## Segundos de transición entre planos (0 = corte seco, como Petscop).
@export_range(0.0, 10.0, 0.05) var transicion := 0.0
## Para no saltar de plano en el borde entre dos puntos (metros).
@export_range(0.0, 5.0, 0.05) var margen_cambio := 0.4
## Escribe en la Salida cada cambio de plano.
@export var depurar := false

var punto_actual: Node = null
var _forzado: Node = null
var _forzado_seg := -1.0
var _base: Transform3D
var _base_fov := 75.0
var _foco_base := Vector3.ZERO
var _s := Vector3.ZERO          # punto que se sigue (con zona muerta)
var _suave: Transform3D
var _suave_fov := 75.0
var _desde: Transform3D
var _desde_fov := 75.0
var _t := 1.0
var _dur := 0.0
var _iniciada := false
var _desp := Vector3.ZERO      # desplazamiento por los bordes

func _ready() -> void:
	add_to_group("camara_juego")
	if Engine.is_editor_hint():
		return
	make_current()
	_base = global_transform
	_base_fov = fov
	# el encuadre se guarda con la posición del jugador en el editor
	var j := _objetivo_nodo()
	_foco_base = j.global_position if j else _base.origin - _base.basis.z * 5.0
	_iniciar.call_deferred()

func _iniciar() -> void:
	# esperamos un frame por si el jugador aparece en un PuntoEntrada3D
	await get_tree().process_frame
	var j := _objetivo_nodo()
	var p := j.global_position if j else _foco_base
	_s = _foco_base
	punto_actual = _elegir(p)
	var ejes := _ejes(punto_actual)
	var f: Vector3 = punto_actual.foco() if punto_actual else _foco_base
	_s = Vector3(p.x if ejes[0] else f.x, p.y if ejes[1] else f.y, p.z if ejes[2] else f.z)
	var obj := _calcular(punto_actual, p)
	_desp = Vector3.ZERO
	obj = _bordes(punto_actual, obj, p)
	_suave = obj
	_suave_fov = punto_actual.fov if punto_actual else _base_fov
	global_transform = _suave
	fov = _suave_fov
	_iniciada = true

func _objetivo_nodo() -> Node3D:
	if not objetivo.is_empty():
		return get_node_or_null(objetivo) as Node3D
	for g in ["Jugador", "Player", "jugador", "player"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and n.get_viewport() == get_viewport():
				return n
	return null

# ================================================================ API
## Usa este punto aunque el jugador esté en otro sitio (hasta liberar()).
func forzar(punto: Node, seg: float = -1.0) -> void:
	_forzado = punto
	_forzado_seg = seg

## Vuelve a elegir el plano automáticamente.
func liberar(seg: float = -1.0) -> void:
	_forzado = null
	_forzado_seg = seg

## Para Eventos / Juego.camara_volver().
func return_to_follow() -> void:
	liberar()

# ================================================================ Cada frame
func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _iniciada:
		return
	var j := _objetivo_nodo()
	var p := j.global_position if j else _foco_base
	var nuevo := _elegir(p)
	if nuevo != punto_actual:
		_cambiar_a(nuevo, p)
	var obj := _bordes(punto_actual, _calcular(punto_actual, p), p)
	var fov_obj: float = punto_actual.fov if punto_actual else _base_fov
	var suav: float = punto_actual.suavidad if punto_actual else suavidad
	if suav > 0.0:
		var k := 1.0 - exp(-suav * delta)
		var q := _suave.basis.get_rotation_quaternion().slerp(obj.basis.get_rotation_quaternion(), k)
		_suave = Transform3D(Basis(q), _suave.origin.lerp(obj.origin, k))
		_suave_fov = lerpf(_suave_fov, fov_obj, k)
	else:
		_suave = obj
		_suave_fov = fov_obj
	if _t < 1.0:
		_t = minf(1.0, _t + delta / maxf(_dur, 0.001))
		var e := smoothstep(0.0, 1.0, _t)
		global_transform = _desde.interpolate_with(_suave, e)
		fov = lerpf(_desde_fov, _suave_fov, e)
	else:
		global_transform = _suave
		fov = _suave_fov

func _elegir(p: Vector3) -> Node:
	if is_instance_valid(_forzado):
		return _forzado
	if not usar_puntos:
		return null
	var mejor_zona: Node = null
	var mejor: Node = null
	var mejor_d := INF
	var d_actual := INF
	for n in get_tree().get_nodes_in_group("puntos_camara"):
		if not n.has_method("es_punto_camara") or n.get_viewport() != get_viewport() or not n.is_visible_in_tree():
			continue
		match int(n.activacion):
			1: # zona
				if n.contiene(p) and (mejor_zona == null or n.prioridad > mejor_zona.prioridad):
					mejor_zona = n
			0: # el más cercano
				var d: float = p.distance_to(n.foco())
				if n.alcance > 0.0 and d > n.alcance:
					continue
				if n == punto_actual:
					d_actual = d
				if mejor == null or n.prioridad > mejor.prioridad or (n.prioridad == mejor.prioridad and d < mejor_d):
					mejor = n
					mejor_d = d
	if mejor_zona:
		return mejor_zona
	# histéresis: no cambiar si el actual sigue casi igual de cerca
	if mejor and punto_actual and mejor != punto_actual and d_actual < INF and int(punto_actual.activacion) == 0 \
			and punto_actual.prioridad == mejor.prioridad and mejor_d > d_actual - margen_cambio:
		return punto_actual
	return mejor

func _cambiar_a(nuevo: Node, p: Vector3) -> void:
	var seg := transicion
	if nuevo and nuevo.transicion >= 0.0:
		seg = nuevo.transicion
	if _forzado_seg >= 0.0:
		seg = _forzado_seg
		_forzado_seg = -1.0
	punto_actual = nuevo
	_desp = Vector3.ZERO
	# el punto que se sigue empieza centrado en el jugador (o en el foco en los ejes que no sigue)
	var f: Vector3 = nuevo.foco() if nuevo else _foco_base
	var ejes := _ejes(nuevo)
	_s = Vector3(p.x if ejes[0] else f.x, p.y if ejes[1] else f.y, p.z if ejes[2] else f.z)
	if nuevo == null and modo_normal == Modo.SEGUIR:
		_s = _seguir_s(p, _foco_base, ejes, zona_muerta, _s)
	var obj := _bordes(nuevo, _calcular(nuevo, p), p)
	if seg <= 0.0:
		_suave = obj
		_suave_fov = nuevo.fov if nuevo else _base_fov
		_t = 1.0
	else:
		_desde = global_transform
		_desde_fov = fov
		_suave = obj
		_suave_fov = nuevo.fov if nuevo else _base_fov
		_dur = seg
		_t = 0.0
	if depurar:
		print("[Cámara] plano: ", nuevo.name if nuevo else "(normal)")
	cambio_de_plano.emit(nuevo)

func _ejes(src: Node) -> Array:
	if src:
		return [src.seguir_x, src.seguir_y, src.seguir_z]
	return [seguir_x, seguir_y, seguir_z]

static func _seguir_s(p: Vector3, f: Vector3, ejes: Array, dz: Vector3, s: Vector3) -> Vector3:
	for a in 3:
		if not ejes[a]:
			s[a] = f[a]
			continue
		var d := p[a] - s[a]
		if absf(d) > dz[a]:
			s[a] = p[a] - signf(d) * dz[a]
	return s

func _mirar(desde: Vector3, base: Basis, p: Vector3, alt: float, fuerza: float) -> Basis:
	var hacia := p + Vector3.UP * alt
	if desde.distance_to(hacia) < 0.01:
		return base
	var b := Basis.looking_at(hacia - desde, Vector3.UP)
	return Basis(base.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), fuerza))

## Dónde debería estar la cámara para este plano (sin suavizar).
func _calcular(src: Node, p: Vector3) -> Transform3D:
	if src == null:
		match modo_normal:
			Modo.FIJA:
				return _base
			Modo.MIRAR:
				return Transform3D(_mirar(_base.origin, _base.basis, p, altura_mira, 1.0), _base.origin)
		_s = _seguir_s(p, _foco_base, [seguir_x, seguir_y, seguir_z], zona_muerta, _s)
		var pos := _base.origin + (_s - _foco_base)
		if usar_limites:
			pos = pos.clamp(limite_min, limite_max)
		return Transform3D(_base.basis, pos)
	var b: Transform3D = src.global_transform
	b = Transform3D(b.basis.orthonormalized(), b.origin)
	match int(src.modo):
		0: # fija
			return b
		1: # mirar
			return Transform3D(_mirar(b.origin, b.basis, p, src.altura_mira, src.fuerza_mirar), b.origin)
		2: # seguir
			var f: Vector3 = src.foco()
			_s = _seguir_s(p, f, [src.seguir_x, src.seguir_y, src.seguir_z], src.zona_muerta, _s)
			var pos2: Vector3 = b.origin + (_s - f)
			if src.usar_limites:
				pos2 = pos2.clamp(src.limite_min, src.limite_max)
			return Transform3D(b.basis, pos2)
		3: # riel
			var camino := src.get_node_or_null(src.riel) as Path3D
			if camino and camino.curve and camino.curve.point_count > 1:
				var cerca := camino.curve.get_closest_point(camino.to_local(p))
				var pos3 := camino.to_global(cerca)
				var base := _mirar(pos3, b.basis, p, src.altura_mira, src.fuerza_mirar) if src.riel_mira else b.basis
				return Transform3D(base, pos3)
			return b
	return b

## Si el jugador se sale del margen de la pantalla, desplaza la cámara lo justo.
func _bordes(src: Node, obj: Transform3D, p: Vector3) -> Transform3D:
	var activo: bool = src.seguir_bordes if src else seguir_bordes
	if not activo:
		return obj
	if src and int(src.modo) in [1, 3]:
		return obj  # Mirar y Riel ya siguen al jugador
	if src == null and modo_normal == Modo.MIRAR:
		return obj
	var margen: Vector2 = src.margen_bordes if src else margen_bordes
	var vert: int = src.bordes_vertical if src else bordes_vertical
	var xf := Transform3D(obj.basis, obj.origin + _desp)
	var local := xf.affine_inverse() * (p + Vector3.UP * altura_jugador)
	var d := -local.z
	if d < 0.05:
		return xf
	var tam := get_viewport().get_visible_rect().size
	var aspecto := tam.x / maxf(tam.y, 1.0)
	var fov_v: float = src.fov if src else _base_fov
	var tv := tan(deg_to_rad(fov_v) * 0.5)
	var th := tv * aspecto
	if keep_aspect == Camera3D.KEEP_WIDTH:
		th = tv
		tv = th / aspecto
	var nx := local.x / d / th
	var ny := local.y / d / tv
	var lx := 1.0 - 2.0 * clampf(margen.x, 0.0, 0.45)
	var ly := 1.0 - 2.0 * clampf(margen.y, 0.0, 0.45)
	var ex := nx - clampf(nx, -lx, lx)
	var ey := ny - clampf(ny, -ly, ly)
	if ex != 0.0:
		var derecha := Vector3(obj.basis.x.x, 0, obj.basis.x.z).normalized()
		_desp += derecha * ex * d * th
	if ey != 0.0 and vert != 2:
		var adelante := -obj.basis.z
		var incl := clampf(-adelante.y, 0.0, 1.0)  # seno de la inclinación hacia abajo
		if vert == 0:
			var plano := Vector3(adelante.x, 0, adelante.z).normalized()
			_desp += plano * ey * d * tv / maxf(incl, 0.3)
		else:
			_desp += Vector3.UP * ey * d * tv / maxf(sqrt(1.0 - incl * incl), 0.3)
	var pos := obj.origin + _desp
	var lim: bool = src.usar_limites if src else usar_limites
	if lim:
		var mn: Vector3 = src.limite_min if src else limite_min
		var mx: Vector3 = src.limite_max if src else limite_max
		pos = pos.clamp(mn, mx)
		_desp = pos - obj.origin
	return Transform3D(obj.basis, pos)
