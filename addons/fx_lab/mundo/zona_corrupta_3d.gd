@tool
@icon("res://addons/fx_lab/icons/zona_corrupta.svg")
class_name ZonaCorrupta3D
extends Node3D
## Zona "corrupta": un bloque de cuadritos que parpadean y se mueven en enjambre.
## Si es sólida, bloquea el paso. Llama a romper() para que se deshaga y deje pasar
## (desde Eventos: acción «Romper / aparecer zona corrupta», o «Llamar función» → romper).

signal rota
signal aparecida

const SH_ZONA := preload("res://addons/fx_lab/mundo/corrupcion.gdshader")
const SH_ENJAMBRE := preload("res://addons/fx_lab/mundo/enjambre.gdshader")
const SH_CUBO := preload("res://addons/fx_lab/mundo/cubo_enjambre.gdshader")

@export_group("Forma")
## Tamaño del bloque (ancho, alto, fondo). El nodo está en el centro de la base.
@export var tamano := Vector3(3, 2.5, 0.5):
	set(v): tamano = v.max(Vector3(0.05, 0.05, 0.05)); _actualizar()
## Bloquea el paso (crea una colisión).
@export var solida := true:
	set(v): solida = v; _actualizar()
## Capa de colisión del bloqueo.
@export_flags_3d_physics var capa_colision := 1:
	set(v): capa_colision = v; _actualizar()

@export_group("Aspecto")
## Se ve el muro de cuadritos.
@export var mostrar_muro := true:
	set(v): mostrar_muro = v; _actualizar()
## Cuánto del muro está cubierto.
@export_range(0.0, 1.0) var cantidad := 0.7:
	set(v): cantidad = v; _aplicar_params()
## Colores, formas y animación. Despliégalo para editarlo, o carga uno de
## addons/fx_lab/mundo/estilos/ (glitch, matrix, fuego, estática…).
## Para reutilizar el tuyo: clic en la flecha → Guardar como .tres.
@export var estilo: EstiloCorrupcion:
	set(v):
		if estilo and estilo.changed.is_connected(_estilo_cambio):
			estilo.changed.disconnect(_estilo_cambio)
		estilo = v
		if estilo and not estilo.changed.is_connected(_estilo_cambio):
			estilo.changed.connect(_estilo_cambio)
		_actualizar()

@export_group("Al romper")
## Segundos que tarda en deshacerse.
@export var duracion_romper := 1.2
## Al romperse se borra el nodo.
@export var borrar_al_romper := true
## Si se rompió, no vuelve a aparecer al regresar al nivel (necesita el autoload Juego de Eventos).
@export var recordar := true
## Sonido al romperse (opcional).
@export var sonido_romper: AudioStream

var _muro: MeshInstance3D
var _mat: ShaderMaterial
var _part: GPUParticles3D
var _pmat: ShaderMaterial
var _dmat: ShaderMaterial
var _forma_cubos := -1
var _cuerpo: StaticBody3D
var _forma: CollisionShape3D
var _rota := false
var _tw: Tween

func _ready() -> void:
	if not Engine.is_editor_hint() and recordar:
		var j := get_node_or_null("/root/Juego")
		if j and j.has_method("hecho") and j.hecho(_clave()):
			queue_free()
			return
	_actualizar()

func _clave() -> String:
	var raiz: Node = self
	while raiz.get_parent() and not raiz.get_parent() is Viewport:
		raiz = raiz.get_parent()
	return "%s:%s:rota" % [raiz.scene_file_path.get_file().get_basename(), str(raiz.get_path_to(self))]

func _estilo_cambio() -> void:
	_actualizar()

func _e() -> EstiloCorrupcion:
	if estilo == null:
		estilo = EstiloCorrupcion.new()
	return estilo

func _actualizar() -> void:
	if not is_inside_tree():
		return
	var e := _e()
	# Muro
	if mostrar_muro:
		if _muro == null:
			_muro = MeshInstance3D.new()
			_muro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mat = ShaderMaterial.new()
			_mat.shader = SH_ZONA
			add_child(_muro, false, Node.INTERNAL_MODE_FRONT)
		var bm := BoxMesh.new()
		bm.size = tamano
		_muro.mesh = bm
		_muro.material_override = _mat
		_muro.position = Vector3(0, tamano.y * 0.5, 0)
	elif _muro:
		_muro.queue_free()
		_muro = null
		_mat = null
	# Cubos sueltos
	if e.cubos > 0:
		if _part == null:
			_part = GPUParticles3D.new()
			_pmat = ShaderMaterial.new()
			_pmat.shader = SH_ENJAMBRE
			_part.process_material = _pmat
			_part.local_coords = true
			_part.explosiveness = 1.0
			_part.lifetime = 600.0
			_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_dmat = ShaderMaterial.new()
			_dmat.shader = SH_CUBO
			add_child(_part, false, Node.INTERNAL_MODE_FRONT)
		if _part.amount != e.cubos:
			_part.amount = e.cubos
		if _forma_cubos != e.forma_cubos or _part.draw_pass_1 == null:
			_forma_cubos = e.forma_cubos
			var malla := e.malla_cubo()
			(malla as PrimitiveMesh).material = _dmat
			_part.draw_pass_1 = malla
		_part.visibility_aabb = AABB(-(tamano * 0.5) - Vector3(4, 4, 4), tamano + Vector3(8, 8, 8))
		_part.position = Vector3(0, tamano.y * 0.5, 0)
		_part.emitting = true
	elif _part:
		_part.queue_free()
		_part = null
		_pmat = null
	# Colisión
	if solida and not _rota:
		if _cuerpo == null:
			_cuerpo = StaticBody3D.new()
			_forma = CollisionShape3D.new()
			_forma.shape = BoxShape3D.new()
			_cuerpo.add_child(_forma)
			add_child(_cuerpo, false, Node.INTERNAL_MODE_FRONT)
		(_forma.shape as BoxShape3D).size = tamano
		_forma.position = Vector3(0, tamano.y * 0.5, 0)
		_cuerpo.collision_layer = capa_colision
		_cuerpo.collision_mask = 0
	elif _cuerpo:
		_cuerpo.queue_free()
		_cuerpo = null
	_aplicar_params()

func _aplicar_params() -> void:
	if not is_inside_tree():
		return
	var e := _e()
	if _mat:
		e.aplicar_superficie(_mat)
		_mat.set_shader_parameter("cantidad", cantidad)
		_mat.set_shader_parameter("centro", global_position + Vector3(0, tamano.y * 0.5, 0))
		_mat.set_shader_parameter("altura_degradado", maxf(e.altura_degradado, 0.1))
	if _pmat:
		e.aplicar_cubos(_pmat, _dmat)
		_pmat.set_shader_parameter("caja", tamano + Vector3(0.4, 0.4, 0.6))

func _progreso(v: float) -> void:
	if _mat:
		_mat.set_shader_parameter("progreso", v)
	if _pmat:
		_pmat.set_shader_parameter("dispersion", v)

## Se deshace en cuadritos y deja pasar. Puedes esperar con: await zona.romper()
func romper(seg: float = -1.0) -> void:
	if _rota:
		return
	_rota = true
	if seg < 0.0:
		seg = duracion_romper
	if _cuerpo:
		_cuerpo.queue_free()
		_cuerpo = null
	if recordar and not Engine.is_editor_hint():
		var j := get_node_or_null("/root/Juego")
		if j and j.has_method("marcar"):
			j.marcar(_clave())
	if sonido_romper:
		var p := AudioStreamPlayer3D.new()
		p.stream = sonido_romper
		add_child(p)
		p.play()
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(_progreso, 0.0, 1.0, maxf(0.01, seg))
	await _tw.finished
	rota.emit()
	if borrar_al_romper and not Engine.is_editor_hint():
		if sonido_romper:
			await get_tree().create_timer(0.5).timeout
		queue_free()

## Aparece (al revés que romper) y vuelve a bloquear.
func aparecer(seg: float = -1.0) -> void:
	_rota = false
	visible = true
	if seg < 0.0:
		seg = duracion_romper
	_actualizar()
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(_progreso, 1.0, 0.0, maxf(0.01, seg))
	await _tw.finished
	aparecida.emit()
