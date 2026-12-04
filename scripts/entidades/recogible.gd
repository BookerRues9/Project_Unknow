extends Node3D
## Recogible — objeto que flota y rota, y DESAPARECE cuando el jugador se acerca.
## Usa el modelo save.glb. Emite "recogido" para que la lógica del juego lo cuente.
##
## Nodos: "Pivote" (Node3D con el modelo) y "AreaRecoger" (Area3D).

signal recogido(id: String, punto: Node)

## Identificador único para distinguir varios recogibles (ej. "save_1", "llave").
@export var id: String = ""
@export var velocidad_rotacion: float = 60.0   # grados/seg
@export var flote_altura: float = 0.2
@export var flote_velocidad: float = 2.0
## Sonido opcional al recoger.
@export var sonido_recoger: AudioStream
@export var grupo_jugador: String = "Jugador"

var _t: float = 0.0
var _base_y: float = 0.0
var _recogido: bool = false

@onready var _pivote: Node3D = $Pivote

func _ready() -> void:
	_base_y = _pivote.position.y
	var area := $AreaRecoger as Area3D
	area.body_entered.connect(_on_entrar)

func _process(delta: float) -> void:
	if _recogido:
		return
	_t += delta
	_pivote.rotate_y(deg_to_rad(velocidad_rotacion) * delta)
	_pivote.position.y = _base_y + sin(_t * flote_velocidad) * flote_altura

func _on_entrar(body: Node) -> void:
	if _recogido or not _es_jugador(body):
		return
	_recogido = true
	recogido.emit(id, self)

	# Sonido (si pusiste uno), aunque el nodo ya vaya a desaparecer.
	if sonido_recoger:
		var p := AudioStreamPlayer.new()
		p.stream = sonido_recoger
		get_tree().current_scene.add_child(p)
		p.finished.connect(p.queue_free)
		p.play()

	# Pequeño efecto de recogida: sube y se desvanece, luego se borra.
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_pivote, "position:y", _base_y + 0.6, 0.25)
	tw.tween_property(_pivote, "scale", Vector3.ZERO, 0.25)
	await tw.finished
	queue_free()

func _es_jugador(n: Node) -> bool:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		if n.is_in_group(g):
			return true
	return false
