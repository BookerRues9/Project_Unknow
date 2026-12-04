extends AnimatableBody3D
## Puerta — se eleva para dejar pasar. Actívala con un trigger (o código).
## AnimatableBody3D: mantiene su colisión mientras se mueve (el jugador no la
## atraviesa hasta que sube).
##
## Métodos:
##   abrir()  / cerrar()  / alternar()
##   abrir_por_trigger()  -> conéctalo DIRECTO a la señal "activado" del trigger.

signal abierta
signal cerrada

## Cuánto sube la puerta (metros).
@export var altura: float = 2.5
## Segundos que tarda en subir/bajar.
@export var velocidad: float = 1.2
## Si true, empieza abierta.
@export var empieza_abierta: bool = false
## Si true, al abrirse se queda abierta (no se puede volver a cerrar por trigger).
@export var una_vez: bool = false

var _cerrada_y: float = 0.0
var _abierta: bool = false
var _usada: bool = false
var _tw: Tween

func _ready() -> void:
	_cerrada_y = position.y
	if empieza_abierta:
		position.y = _cerrada_y + altura
		_abierta = true

## Para conectar a la señal "activado" de un Trigger3D (recibe el jugador, lo ignora).
func abrir_por_trigger(_jugador = null) -> void:
	abrir()

func abrir() -> void:
	if _abierta or (una_vez and _usada):
		return
	_usada = true
	_abierta = true
	_mover(_cerrada_y + altura, func(): abierta.emit())

func cerrar() -> void:
	if not _abierta or una_vez:
		return
	_abierta = false
	_mover(_cerrada_y, func(): cerrada.emit())

func alternar() -> void:
	if _abierta:
		cerrar()
	else:
		abrir()

func _mover(objetivo_y: float, al_terminar: Callable) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tw.tween_property(self, "position:y", objetivo_y, maxf(0.05, velocidad))
	_tw.finished.connect(al_terminar)
