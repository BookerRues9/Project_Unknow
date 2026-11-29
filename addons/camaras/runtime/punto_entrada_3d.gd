@tool
@icon("res://addons/camaras/icons/zona.svg")
class_name PuntoEntrada3D
extends Marker3D
## Donde aparece el jugador al llegar desde un trigger/puerta de otra escena.
## En el trigger de la otra escena pon en «Entrada» el nombre de este nodo
## (o el de «nombre_entrada» si lo rellenas).

## Nombre de la entrada (vacío = el nombre del nodo).
@export var nombre_entrada := ""
## Girar al jugador hacia donde mira este punto (la flecha azul -Z).
@export var girar_jugador := false

func _ready() -> void:
	if Engine.is_editor_hint():
		gizmo_extents = 0.5
		return
	ZonaCamara3D.marcar_carga()
	if ZonaCamara3D.entrada_pendiente != "" and ZonaCamara3D.entrada_pendiente == _nombre():
		ZonaCamara3D.entrada_pendiente = ""
		_colocar.call_deferred()

func _nombre() -> String:
	return nombre_entrada if nombre_entrada != "" else str(name)

func _colocar() -> void:
	for g in ["Jugador", "Player", "jugador", "player"]:
		for j in get_tree().get_nodes_in_group(g):
			if j is Node3D and j.get_viewport() == get_viewport():
				j.global_position = global_position
				if "velocity" in j:
					j.velocity = Vector3.ZERO
				if girar_jugador:
					j.global_rotation.y = global_rotation.y
				return
