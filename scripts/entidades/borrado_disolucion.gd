##este script esta roto rotisimo
@tool
extends Node3D
## BorradoDisolucion — borra la malla (o CSG) padre con disolución: desde un
## lado o desde un punto, hasta que desaparece. Ponlo como HIJO del objeto.
##
## progreso: 0 = intacto, 1 = borrado del todo.
## Funciones: borrar(seg), limpiar(seg).

const SH := preload("res://assets/shaders/fx/borrado.gdshader")

enum Modo { DIRECCIONAL, RADIAL }

@export_range(0.0, 1.0) var progreso: float = 0.0:
	set(v):
		progreso = v
		_param("progreso", v)
## Direccional (desde un lado) o radial (desde el punto de este nodo).
@export var modo: Modo = Modo.DIRECCIONAL:
	set(v):
		modo = v
		_param("modo", int(v))
## Dirección desde la que empieza a borrarse. (0,-1,0) = de abajo hacia arriba.
@export var eje: Vector3 = Vector3(0, -1, 0):
	set(v):
		eje = v
		_param("eje", v)
## Tamaño del objeto en esa dirección (ajústalo para que cubra todo).
@export var extension: float = 2.0:
	set(v):
		extension = v
		_param("extension", v)
@export var ruido_fuerza: float = 0.35:
	set(v):
		ruido_fuerza = v
		_param("ruido_fuerza", v)
## Color base (si el objeto no tiene material propio del que tomarlo).
@export var color: Color = Color(0.6, 0.6, 0.65):
	set(v):
		color = v
		_aplicar()
@export var incluir_hijos: bool = true

var _mat: ShaderMaterial
var _objs: Array[GeometryInstance3D] = []
var _orig: Dictionary = {}   # material_override original por objeto
var _tw: Tween

func _ready() -> void:
	_aplicar()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_restaurar()

func _aplicar() -> void:
	# Solo en el juego: en el editor NO tocamos las mallas, para no escribir
	# material_override dentro de la escena (eso corrompía el .tscn al guardar).
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SH
	_objs = _buscar()

	# Intenta tomar el color/textura del propio objeto, para no perder su aspecto.
	var col := color
	var tex: Texture2D = null
	for o in _objs:
		var m = o.material_override
		if m == null and "material" in o:
			m = o.material
		if m is StandardMaterial3D:
			col = (m as StandardMaterial3D).albedo_color
			tex = (m as StandardMaterial3D).albedo_texture
			break

	_mat.set_shader_parameter("color", col)
	_mat.set_shader_parameter("textura", tex)
	_mat.set_shader_parameter("usar_textura", tex != null)
	_mat.set_shader_parameter("modo", int(modo))
	_mat.set_shader_parameter("eje", eje)
	_mat.set_shader_parameter("centro", Vector3.ZERO)
	_mat.set_shader_parameter("extension", extension)
	_mat.set_shader_parameter("ruido_fuerza", ruido_fuerza)
	_mat.set_shader_parameter("progreso", progreso)

	for o in _objs:
		if not _orig.has(o):
			_orig[o] = o.material_override
		o.material_override = _mat

func _restaurar() -> void:
	for o in _objs:
		if is_instance_valid(o) and o.material_override == _mat:
			o.material_override = _orig.get(o, null)
	_objs.clear()

func _param(nombre: String, v) -> void:
	if _mat:
		_mat.set_shader_parameter(nombre, v)

func _buscar() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var p := get_parent()
	if p == null:
		return out
	if _es_malla(p):
		out.append(p)
	if incluir_hijos:
		for n in p.find_children("*", "GeometryInstance3D", true, false):
			if _es_malla(n) and not is_ancestor_of(n):
				out.append(n)
	return out

func _es_malla(n: Node) -> bool:
	return n is MeshInstance3D or n is CSGShape3D

## Borra el objeto en 'seg' segundos (más seg = más lento).
func borrar(seg: float = 3.0) -> void:
	_hacia(1.0, seg)

## Lo "recuerda" de vuelta.
func limpiar(seg: float = 2.0) -> void:
	_hacia(0.0, seg)

func _hacia(objetivo: float, seg: float) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(v): progreso = v, progreso, objetivo, maxf(0.01, seg))
