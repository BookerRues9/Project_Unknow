@tool
@icon("res://addons/fx_lab/icons/zona_corrupta.svg")
class_name CorrupcionMalla3D
extends Node3D
## Pon este nodo como HIJO de una pared, suelo o modelo: le aplica la corrupción
## encima (Material Overlay) a todas sus mallas. Si activas «Desde este punto»,
## la corrupción sale de donde está este nodo con el radio que elijas.
## Funciones: extender(radio, seg), borrar(seg) (se borra el objeto), limpiar(seg).

signal borrado

const SH := preload("res://addons/fx_lab/mundo/corrupcion.gdshader")

## Colores, formas y animación (igual que en ZonaCorrupta3D).
@export var estilo: EstiloCorrupcion:
	set(v):
		if estilo and estilo.changed.is_connected(_aplicar):
			estilo.changed.disconnect(_aplicar)
		estilo = v
		if estilo and not estilo.changed.is_connected(_aplicar):
			estilo.changed.connect(_aplicar)
		_aplicar()
## Cuánto de la superficie está corrupto.
@export_range(0.0, 1.0) var cantidad := 0.35:
	set(v): cantidad = v; _aplicar()
## La corrupción sale desde la posición de este nodo.
@export var desde_este_punto := false:
	set(v): desde_este_punto = v; _aplicar()
@export_range(0.0, 100.0, 0.1) var radio := 2.0:
	set(v): radio = v; _aplicar()
@export_range(0.0, 10.0, 0.1) var suavidad := 1.0:
	set(v): suavidad = v; _aplicar()
## También a las mallas de los hijos del padre (modelos con varias piezas).
@export var incluir_hijos := true:
	set(v): incluir_hijos = v; _quitar(); _aplicar()

var _mat: ShaderMaterial
var _mallas: Array[GeometryInstance3D] = []
var _tw: Tween

func _ready() -> void:
	set_notify_transform(true)
	_aplicar()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _mat:
		_mat.set_shader_parameter("centro", global_position)
	elif what == NOTIFICATION_EXIT_TREE:
		_quitar()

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

## Acepta mallas normales y nodos CSG (CSGBox3D, CSGCombiner3D, etc.).
func _es_malla(n: Node) -> bool:
	return n is MeshInstance3D or n is CSGShape3D

func _quitar() -> void:
	for m in _mallas:
		if is_instance_valid(m) and m.material_overlay == _mat:
			m.material_overlay = null
	_mallas.clear()

func _aplicar() -> void:
	if not is_inside_tree():
		return
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SH
	if estilo == null:
		estilo = EstiloCorrupcion.new()
		return
	estilo.aplicar_superficie(_mat)
	_mat.set_shader_parameter("cantidad", cantidad)
	_mat.set_shader_parameter("usar_centro", desde_este_punto)
	_mat.set_shader_parameter("centro", global_position)
	_mat.set_shader_parameter("radio", radio)
	_mat.set_shader_parameter("suavidad", suavidad)
	for m in _buscar():
		if m.material_overlay == null or m.material_overlay == _mat:
			m.material_overlay = _mat
			if not m in _mallas:
				_mallas.append(m)

func _nuevo_tween() -> Tween:
	if _tw:
		_tw.kill()
	_tw = create_tween().set_trans(Tween.TRANS_SINE)
	return _tw

## La corrupción se extiende (o encoge) hasta ese radio. await para esperar.
func extender(radio_final: float, seg: float = 2.0) -> void:
	desde_este_punto = true
	await _nuevo_tween().tween_property(self, "radio", radio_final, maxf(0.01, seg)).finished

## Cambia la cantidad poco a poco.
func cambiar_cantidad(valor: float, seg: float = 1.0) -> void:
	await _nuevo_tween().tween_property(self, "cantidad", valor, maxf(0.01, seg)).finished

## Todo se vuelve agujeros y el objeto desaparece (y deja de chocar).
func borrar(seg: float = 1.2) -> void:
	var tw := _nuevo_tween()
	tw.set_parallel()
	tw.tween_property(self, "cantidad", 1.0, seg)
	if desde_este_punto:
		tw.tween_property(self, "radio", radio + 20.0, seg)
	tw.tween_method(func(v): _mat.set_shader_parameter("vacio", v), estilo.agujeros, 1.0, seg)
	await tw.finished
	var p := get_parent()
	if p is Node3D:
		p.visible = false
	if p is CollisionObject3D:
		p.process_mode = Node.PROCESS_MODE_DISABLED
	borrado.emit()

## La corrupción desaparece poco a poco.
func limpiar(seg: float = 1.2) -> void:
	await cambiar_cantidad(0.0, seg)

## Para Eventos («Romper zona corrupta»): borra el objeto.
func romper(seg: float = 1.2) -> void:
	await borrar(seg)

## Vuelve a aparecer el objeto (al revés que borrar).
func aparecer(seg: float = 1.2) -> void:
	var p := get_parent()
	if p is Node3D:
		p.visible = true
	if p is CollisionObject3D:
		p.process_mode = Node.PROCESS_MODE_INHERIT
	var tw := _nuevo_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("vacio", v), 1.0, estilo.agujeros, seg)
	await tw.finished
