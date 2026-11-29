extends Node
## Fallback — recursos de reemplazo estilo motor Source.
##
## Si un modelo no existe, devuelve error.glb (como el ERROR de Source).
## Si una malla no tiene material/textura, le pone el material por defecto.
##
## Autoload sugerido: nombre "Fallback".
## Interfaz pública pensada para ser estable (blindable en C++ a futuro):
##   Fallback.cargar_modelo(ruta) -> Node3D
##   Fallback.instanciar_modelo_error() -> Node3D
##   Fallback.obtener_material_default() -> StandardMaterial3D
##   Fallback.aplicar_material_faltante(raiz) -> int

const RUTA_MATERIAL_DEFAULT := "res://assets/materiales/dev/default_material.tres"
const RUTA_MODELO_ERROR := "res://assets/modelos/error.glb"

var _material_default: StandardMaterial3D = null
var _escena_error: PackedScene = null

func _ready() -> void:
	# Cargamos una sola vez y cacheamos. Si algo falla, avisamos pero no rompemos el juego.
	_material_default = _cargar_seguro(RUTA_MATERIAL_DEFAULT) as StandardMaterial3D
	if _material_default == null:
		push_error("Fallback: no se pudo cargar el material por defecto en " + RUTA_MATERIAL_DEFAULT)

	_escena_error = _cargar_seguro(RUTA_MODELO_ERROR) as PackedScene
	if _escena_error == null:
		push_error("Fallback: no se pudo cargar el modelo de error en " + RUTA_MODELO_ERROR)

# --- CARGA SEGURA ---
func _cargar_seguro(ruta: String) -> Resource:
	if not ResourceLoader.exists(ruta):
		return null
	return load(ruta)

# --- MATERIAL POR DEFECTO ---
func obtener_material_default() -> StandardMaterial3D:
	return _material_default

# --- MODELO DE ERROR ---
func instanciar_modelo_error() -> Node3D:
	if _escena_error != null:
		return _escena_error.instantiate() as Node3D
	# Si ni el modelo de error existe, devolvemos un nodo vacío para no crashear.
	push_error("Fallback: modelo de error no disponible, devuelvo Node3D vacío.")
	return Node3D.new()

## Carga el modelo de 'ruta'. Si no existe o falla, devuelve el modelo de error.
## Siempre devuelve un Node3D listo para add_child (nunca null).
func cargar_modelo(ruta: String) -> Node3D:
	if ruta.is_empty() or not ResourceLoader.exists(ruta):
		push_warning("Fallback: modelo no encontrado '" + ruta + "', usando modelo de error.")
		return instanciar_modelo_error()

	var recurso := load(ruta)
	if recurso is PackedScene:
		var inst := (recurso as PackedScene).instantiate()
		if inst is Node3D:
			return inst
		inst.queue_free()
	elif recurso is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = recurso
		return mi

	push_warning("Fallback: '" + ruta + "' no es un modelo 3D válido, usando modelo de error.")
	return instanciar_modelo_error()

## Recorre 'raiz' y sus hijos. A cada superficie de MeshInstance3D que no
## tenga material asignado le pone el material por defecto.
## Devuelve cuántas superficies arregló.
func aplicar_material_faltante(raiz: Node) -> int:
	if _material_default == null or raiz == null:
		return 0

	var arregladas := 0
	for mi in _buscar_mesh_instances(raiz):
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			# Material activo = override del MeshInstance3D o el de la malla.
			if mi.get_active_material(i) == null:
				mi.set_surface_override_material(i, _material_default)
				arregladas += 1
	return arregladas

# --- UTIL: recolectar MeshInstance3D recursivamente ---
func _buscar_mesh_instances(nodo: Node) -> Array[MeshInstance3D]:
	var lista: Array[MeshInstance3D] = []
	if nodo is MeshInstance3D:
		lista.append(nodo)
	for hijo in nodo.get_children():
		lista.append_array(_buscar_mesh_instances(hijo))
	return lista
