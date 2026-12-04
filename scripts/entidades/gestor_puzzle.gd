extends Node
## GestorPuzzle — vigila todas las PlacaPresion que le asignes y, cuando TODAS
## están activas a la vez, emite "resuelto". Conéctalo a una puerta (abrir) o
## a lo que quieras desbloquear.

signal resuelto
signal progreso(activas: int, total: int)
signal roto   # se emite si estaba resuelto y una caja se quita

## Arrastra aquí las placas que forman este puzzle. Vacío = usa TODAS las de la escena.
@export var placas: Array[NodePath] = []

var _placas: Array = []
var _resuelto: bool = false

func _ready() -> void:
	await get_tree().process_frame   # esperar a que las placas existan
	if placas.is_empty():
		_placas = get_tree().get_nodes_in_group("placa_presion")
	else:
		for np in placas:
			var n := get_node_or_null(np)
			if n:
				_placas.append(n)
	for p in _placas:
		if p.has_signal("cambiada"):
			p.cambiada.connect(func(_a): _revisar())
	_revisar()

func _revisar() -> void:
	var activas := 0
	for p in _placas:
		if p.get("activa"):
			activas += 1
	progreso.emit(activas, _placas.size())
	var completo := _placas.size() > 0 and activas == _placas.size()
	if completo and not _resuelto:
		print("prueba completa y resuelta xd")
		_resuelto = true
		resuelto.emit()
	elif not completo and _resuelto:
		_resuelto = false
		roto.emit()
