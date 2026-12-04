extends Node3D
## Desvanecedor — desvanece TODO el escenario (o el nodo objetivo) con una
## animación. Llama a desvanecer(seg) para que desaparezca, aparecer(seg) para
## lo contrario. SOLO actúa en el juego (no @tool): no toca la escena en el editor.
##
## Uso: pon este nodo en el nivel, arrastra el escenario a "objetivo" y llama:
##   $Desvanecedor.desvanecer(3.0)

signal desvanecido
signal aparecido

const SHADER := "res://assets/shaders/fx/desvanecer.gdshader"

## Nodo cuyo contenido (mallas/CSG) se desvanece. Vacío = el padre de este nodo.
@export var objetivo: NodePath
## Color del borde encendido al desvanecer.
@export var color_borde: Color = Color(0.9, 0.85, 0.7)
@export var brillo_borde: float = 1.5
@export var ruido_borde: float = 0.4
## Colores planos (sin que la luz los afecte) — va bien con estilo PSX.
@export var sin_luz: bool = false

var _mats: Array[ShaderMaterial] = []   # un material por objeto
var _objs: Array[GeometryInstance3D] = []
var _orig: Array = []                   # material_override original por objeto
var _tw: Tween
var _preparado: bool = false

func _preparar() -> void:
	if _preparado:
		return
	_preparado = true
	var raiz: Node = get_node_or_null(objetivo)
	if raiz == null:
		raiz = get_parent()
	if raiz == null:
		return
	var sh := load(SHADER)
	var lista: Array = []
	if raiz is GeometryInstance3D:
		lista.append(raiz)
	lista.append_array(raiz.find_children("*", "GeometryInstance3D", true, false))
	for o in lista:
		if not (o is MeshInstance3D or o is CSGShape3D):
			continue
		var mat := ShaderMaterial.new()
		mat.shader = sh
		# Intentar conservar color/textura del objeto.
		var col := Color(0.7, 0.7, 0.75)
		var tex: Texture2D = null
		var fuente = o.material_override
		if fuente == null and "material" in o:
			fuente = o.material
		if fuente is StandardMaterial3D:
			col = (fuente as StandardMaterial3D).albedo_color
			tex = (fuente as StandardMaterial3D).albedo_texture
		mat.set_shader_parameter("color", col)
		mat.set_shader_parameter("textura", tex)
		mat.set_shader_parameter("usar_textura", tex != null)
		mat.set_shader_parameter("ruido_borde", ruido_borde)
		mat.set_shader_parameter("color_borde", color_borde)
		mat.set_shader_parameter("brillo_borde", brillo_borde)
		mat.set_shader_parameter("sin_luz", sin_luz)
		mat.set_shader_parameter("desvanecer", 0.0)
		_objs.append(o)
		_mats.append(mat)
		_orig.append(o.material_override)

func _aplicar_materiales() -> void:
	for i in _objs.size():
		if is_instance_valid(_objs[i]):
			_objs[i].material_override = _mats[i]

func _quitar_materiales() -> void:
	for i in _objs.size():
		if is_instance_valid(_objs[i]):
			_objs[i].material_override = _orig[i]

## Para conectar DIRECTO a la señal "activado" de un Trigger3D (recibe el
## jugador y lo ignora). Usa la duración de abajo.
@export var duracion: float = 3.0
func desvanecer_por_trigger(_jugador = null) -> void:
	desvanecer(duracion)

## Desvanece el escenario en 'seg' segundos. Emite "desvanecido" al terminar.
func desvanecer(seg: float = 3.0) -> void:
	_preparar()
	_aplicar_materiales()
	_animar(1.0, seg, func(): desvanecido.emit())

## Lo hace reaparecer en 'seg' segundos.
func aparecer(seg: float = 3.0) -> void:
	_preparar()
	_aplicar_materiales()
	_animar(0.0, seg, func():
		_quitar_materiales()   # al reaparecer del todo, devolvemos los materiales originales
		aparecido.emit())

func _animar(objetivo_val: float, seg: float, al_terminar: Callable) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(_set_desvanecer, _valor_actual(), objetivo_val, maxf(0.01, seg))
	_tw.finished.connect(al_terminar)

func _set_desvanecer(v: float) -> void:
	for m in _mats:
		m.set_shader_parameter("desvanecer", v)

func _valor_actual() -> float:
	if _mats.size() > 0:
		return float(_mats[0].get_shader_parameter("desvanecer"))
	return 0.0
