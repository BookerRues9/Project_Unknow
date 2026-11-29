extends Node3D
## PuntoGuardado — objeto de guardado. El modelo levita y rota.
## Al acercarse el jugador y presionar Z, abre el menú de guardado.
##
## El menú aún no existe: por ahora emite la señal "guardar_solicitado" y,
## si existe un autoload "SaveMenu" con método abrir(), lo llama. Si no,
## muestra un diálogo de prueba.
##
## Nodos esperados: "Pivote" (Node3D con el modelo dentro) y
## "AreaInteraccion" (Area3D).

@export var velocidad_rotacion: float = 45.0   # grados por segundo
@export var flote_altura: float = 0.2          # qué tanto sube y baja
@export var flote_velocidad: float = 2.0       # qué tan rápido levita
@export var grupo_jugador: String = "Jugador"

## Se emite al presionar Z cerca. Conéctala a tu menú de guardado cuando lo tengas.
signal guardar_solicitado(punto: Node)

var _cerca: bool = false
var _t: float = 0.0
var _base_y: float = 0.0

@onready var _pivote: Node3D = $Pivote

func _ready() -> void:
	_base_y = _pivote.position.y
	var area := $AreaInteraccion as Area3D
	area.body_entered.connect(_on_entrar)
	area.body_exited.connect(_on_salir)

func _process(delta: float) -> void:
	_t += delta
	# Rota y levita al mismo tiempo
	_pivote.rotate_y(deg_to_rad(velocidad_rotacion) * delta)
	_pivote.position.y = _base_y + sin(_t * flote_velocidad) * flote_altura

func _unhandled_input(event: InputEvent) -> void:
	if not _cerca:
		return
	var dlg := get_node_or_null("/root/Dialog")
	if dlg and dlg.activo:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z:
		_abrir_guardado()
		get_viewport().set_input_as_handled()

func _abrir_guardado() -> void:
	guardar_solicitado.emit(self)

	# Si ya existe el menú de guardado como autoload "SaveMenu", lo abre.
	var menu := get_node_or_null("/root/SaveMenu")
	if menu and menu.has_method("abrir"):
		menu.abrir()
		return

	# Placeholder mientras no hay menú, para poder probar:
	var dlg := get_node_or_null("/root/Dialog")
	if dlg:
		dlg.message("guardado_placeholder")
	else:
		print("[PuntoGuardado] Z presionada: abrir menú de guardado (pendiente).")

# --- detección ---

func _es_jugador(n: Node) -> bool:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		if n.is_in_group(g):
			return true
	return false

func _on_entrar(body: Node) -> void:
	if _es_jugador(body):
		_cerca = true

func _on_salir(body: Node) -> void:
	if _es_jugador(body):
		_cerca = false
