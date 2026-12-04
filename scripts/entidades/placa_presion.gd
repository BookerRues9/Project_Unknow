extends Area3D
## PlacaPresion — zona en el suelo que se "activa" cuando hay una caja encima.
## El GestorPuzzle vigila todas las placas y desbloquea algo cuando están todas.

signal cambiada(activa: bool)

@export var id: String = ""
## Si quieres que solo cuente una caja concreta (por su id). Vacío = cualquiera.
@export var id_caja_requerida: String = ""

var activa: bool = false
var _cajas_dentro: Array = []

func _ready() -> void:
	add_to_group("placa_presion")
	body_entered.connect(_on_entrar)
	body_exited.connect(_on_salir)

func _on_entrar(body: Node) -> void:
	if not _es_caja_valida(body):
		return
	if body not in _cajas_dentro:
		_cajas_dentro.append(body)
	_evaluar()

func _on_salir(body: Node) -> void:
	_cajas_dentro.erase(body)
	_evaluar()

func _es_caja_valida(body: Node) -> bool:
	if not body.is_in_group("caja_empujable"):
		return false
	if id_caja_requerida != "":
		return body.get("id") == id_caja_requerida
	return true

func _evaluar() -> void:
	var nueva := _cajas_dentro.size() > 0
	if nueva != activa:
		activa = nueva
		cambiada.emit(activa)
