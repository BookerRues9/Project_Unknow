@tool
@icon("res://addons/camaras/icons/punto.svg")
class_name PuntoCamara3D
extends Camera3D
## Un "plano" de cámara (estilo Petscop / Resident Evil).
## Colócalo donde quieras que esté la cámara y usa el botón "Vista previa" de
## Godot (arriba del visor 3D) para ver lo que se verá.
## La CamaraJuego3D del nivel elige sola qué punto usar según dónde está el jugador:
##   - "El más cercano": se usa el punto cuyo FOCO (la crucecita) esté más cerca del jugador.
##     Así no hace falta poner ni un trigger: el mapa se reparte solo.
##   - "Dentro de su zona": se usa mientras el jugador esté dentro de la caja naranja.
##   - "Solo con trigger o evento": solo cuando una ZonaCamara3D / Eventos lo pide.

enum Modo { FIJA, MIRAR, SEGUIR, RIEL }
enum Activacion { MAS_CERCANO, ZONA, MANUAL }

## Fija: no se mueve. Mirar: se queda en su sitio pero gira para mirar al jugador.
## Seguir: sigue al jugador manteniendo este encuadre. Riel: se desliza por un Path3D.
@export var modo: Modo = Modo.FIJA:
	set(v): modo = v; _gizmo()
## Cuándo se usa este punto.
@export var activacion: Activacion = Activacion.MAS_CERCANO:
	set(v): activacion = v; _gizmo()
## Si varios puntos valen a la vez, gana el de mayor prioridad.
@export var prioridad := 0

@export_group("Foco")
## Distancia al punto que mira (la crucecita). Con «El más cercano» se compara la
## distancia del jugador a este foco. En «Seguir», el jugador queda donde está el foco.
@export_range(0.1, 100.0, 0.1) var distancia_foco := 5.0:
	set(v): distancia_foco = v; _gizmo()
## Con «El más cercano»: si el jugador está más lejos que esto del foco, no cuenta (0 = sin límite).
@export_range(0.0, 200.0, 0.1) var alcance := 0.0:
	set(v): alcance = v; _gizmo()

@export_group("Zona (activación «Dentro de su zona»)")
## Tamaño de la caja. Se dibuja en naranja en el editor.
@export var tamano_zona := Vector3(6, 3, 6):
	set(v): tamano_zona = v; _gizmo()
## Centro de la caja respecto al FOCO.
@export var centro_zona := Vector3.ZERO:
	set(v): centro_zona = v; _gizmo()

@export_group("Seguir")
## Ejes en los que sigue al jugador (p. ej. solo X para un pasillo de lado).
@export var seguir_x := true
@export var seguir_y := false
@export var seguir_z := true
## El jugador puede moverse esto sin que la cámara se mueva.
@export var zona_muerta := Vector3(0.5, 0.5, 0.5)
## Límites de la cámara (para que no se salga de la habitación).
@export var usar_limites := false
@export var limite_min := Vector3(-10, -10, -10)
@export var limite_max := Vector3(10, 10, 10)

@export_group("Bordes de la pantalla")
## Si el jugador se acerca al borde de la pantalla, la cámara se desplaza para no perderlo.
@export var seguir_bordes := false
## Qué tan cerca del borde (0.2 = 20 % de la pantalla).
@export var margen_bordes := Vector2(0.2, 0.2)
## Al llegar arriba/abajo de la pantalla la cámara se mueve: 0 = adelante/atrás (cámara inclinada), 1 = arriba/abajo, 2 = no se mueve.
@export_enum("Adelante / atrás", "Arriba / abajo", "No") var bordes_vertical := 0

@export_group("Mirar / Riel")
## Path3D por el que se desliza la cámara (modo Riel).
@export var riel: NodePath
## En modo Riel, además de deslizarse gira para mirar al jugador.
@export var riel_mira := true
## Altura del punto del jugador al que mira.
@export var altura_mira := 1.0
## Qué tanto gira para mirar (0 = nada, 1 = completamente).
@export_range(0.0, 1.0) var fuerza_mirar := 1.0

@export_group("Movimiento")
## Qué tan rápido alcanza su posición (0 = rígida, al instante).
@export_range(0.0, 30.0, 0.1) var suavidad := 6.0
## Segundos de transición al cambiar a este punto (-1 = la de la CamaraJuego3D, 0 = corte).
@export_range(-1.0, 10.0, 0.05) var transicion := -1.0

var _vis: MeshInstance3D

func _ready() -> void:
	add_to_group("puntos_camara")
	set_process(Engine.is_editor_hint())
	if Engine.is_editor_hint():
		_gizmo()
	else:
		current = false

func es_punto_camara() -> bool:
	return true

## Punto en el mundo al que mira (la crucecita).
func foco() -> Vector3:
	return global_position - global_transform.basis.z * distancia_foco

func contiene(p: Vector3) -> bool:
	var c := foco() + centro_zona
	var m := tamano_zona * 0.5
	return absf(p.x - c.x) <= m.x and absf(p.y - c.y) <= m.y and absf(p.z - c.z) <= m.z

# ------------------------------------------------------------ dibujo en el editor
func _gizmo() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _vis == null:
		_vis = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		_vis.material_override = m
		_vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_vis, false, Node.INTERNAL_MODE_BACK)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var f := Vector3(0, 0, -distancia_foco)
	var col := Color("#fc7f7f")
	_linea(im, Vector3.ZERO, f, Color(col, 0.6))
	for e in [Vector3(0.3, 0, 0), Vector3(0, 0.3, 0), Vector3(0, 0, 0.3)]:
		_linea(im, f - e, f + e, col)
	if activacion == Activacion.ZONA:
		# la caja está alineada con el mundo: la dibujamos deshaciendo la rotación
		var inv := global_transform.basis.inverse()
		var c := f + inv * centro_zona
		var h := tamano_zona * 0.5
		var esq := []
		for i in 8:
			esq.append(c + inv * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
		for par in [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
			_linea(im, esq[par[0]], esq[par[1]], Color("#ffb070"))
	elif activacion == Activacion.MAS_CERCANO and alcance > 0.0:
		var inv2 := global_transform.basis.inverse()
		for k in 24:
			var a1 := TAU * k / 24.0
			var a2 := TAU * (k + 1) / 24.0
			_linea(im, f + inv2 * Vector3(cos(a1), 0, sin(a1)) * alcance, f + inv2 * Vector3(cos(a2), 0, sin(a2)) * alcance, Color(col, 0.5))
	im.surface_end()
	_vis.mesh = im

func _linea(im: ImmediateMesh, a: Vector3, b: Vector3, c: Color) -> void:
	im.surface_set_color(c)
	im.surface_add_vertex(a)
	im.surface_set_color(c)
	im.surface_add_vertex(b)

func _process(_d: float) -> void:
	# en el editor, la caja de zona sigue alineada al mundo aunque gires el punto
	if Engine.is_editor_hint() and activacion == Activacion.ZONA and _vis:
		var b := global_transform.basis
		if not b.is_equal_approx(_ultima_base):
			_ultima_base = b
			_gizmo()

var _ultima_base := Basis()
