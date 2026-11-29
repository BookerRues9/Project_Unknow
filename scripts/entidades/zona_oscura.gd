@tool
extends Area3D
## ZonaOscura — al entrar el jugador, oscurece el ambiente (baja la luz del
## WorldEnvironment) y lo restaura al salir. Ideal para cuartos/salas oscuras.
##
## Nota: oscurece el ambiente GLOBAL mientras estás dentro. Perfecto para una
## sala en la que entras con cámara fija. Si la cámara ve la sala oscura y el
## exterior iluminado A LA VEZ, ambos se oscurecen (para eso harían falta luces).
##
## Nodo esperado: "Forma" (CollisionShape3D) con la caja de la zona.

## Energía ambiental dentro de la zona (más bajo = más oscuro). 0 = casi negro.
@export var oscuridad: float = 0.1
## Segundos que tarda la transición al entrar/salir.
@export var velocidad: float = 1.5
## También atenúa el brillo del cielo de fondo.
@export var oscurecer_cielo: bool = true
@export var grupo_jugador: String = "Jugador"

var _env: Environment
var _amb_orig: float = -1.0
var _cielo_orig: float = -1.0
var _tw: Tween
var _vista: MeshInstance3D   # caja visible solo en el editor

func _ready() -> void:
	if Engine.is_editor_hint():
		_actualizar_vista()
		return
	body_entered.connect(_on_entrar)
	body_exited.connect(_on_salir)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_actualizar_vista()

func _actualizar_vista() -> void:
	var forma := get_node_or_null("Forma") as CollisionShape3D
	if forma == null or not (forma.shape is BoxShape3D):
		if is_instance_valid(_vista):
			_vista.visible = false
		return
	if not is_instance_valid(_vista):
		_vista = MeshInstance3D.new()
		_vista.mesh = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.1, 0.1, 0.25, 0.25)   # azul oscuro translúcido
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vista.material_override = mat
		add_child(_vista)   # sin owner: no se guarda en la escena
	var box := forma.shape as BoxShape3D
	(_vista.mesh as BoxMesh).size = box.size
	_vista.transform = forma.transform
	_vista.visible = true

func _env_actual() -> Environment:
	if _env:
		return _env
	var raiz: Node = owner if owner else get_tree().current_scene
	if raiz:
		for n in raiz.find_children("*", "WorldEnvironment", true, false):
			if n.environment:
				_env = n.environment
				return _env
	return null

func _on_entrar(body: Node) -> void:
	if not _es_jugador(body):
		return
	var env := _env_actual()
	if env == null:
		return
	if _amb_orig < 0.0:   # guarda los valores normales la primera vez
		_amb_orig = env.ambient_light_energy
		_cielo_orig = env.background_energy_multiplier
	_animar(env, oscuridad, oscuridad if oscurecer_cielo else _cielo_orig)

func _on_salir(body: Node) -> void:
	if not _es_jugador(body):
		return
	var env := _env_actual()
	if env == null or _amb_orig < 0.0:
		return
	_animar(env, _amb_orig, _cielo_orig)

func _animar(env: Environment, amb_obj: float, cielo_obj: float) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(env, "ambient_light_energy", amb_obj, velocidad)
	if oscurecer_cielo:
		_tw.tween_property(env, "background_energy_multiplier", cielo_obj, velocidad)

func _es_jugador(n: Node) -> bool:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		if n.is_in_group(g):
			return true
	return false
