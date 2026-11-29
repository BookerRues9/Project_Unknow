@tool
@icon("res://addons/fx_lab/icons/zona.svg")
class_name ZonaFX2D
extends Area2D
## Zona que cambia el sonido (eco, bajo el agua...) y/o agrega un efecto de
## pantalla mientras el jugador está dentro.
##
## Agrégala, ajusta su CollisionShape2D al espacio (cueva, lago, sala) y elige
## un preset. Por defecto detecta al cuerpo que lleva la cámara activa o a los
## del grupo "player"/"jugador" (o al que lleva la Camera2D).

@export var preset_sonido: AudioFXPreset
## Bus al que se aplica (vacío = el bus del mundo, "Mundo" por defecto).
@export var bus := ""
@export var efecto_pantalla: ShaderMaterial
@export var prioridad := 0
@export_range(0.0, 3.0, 0.05) var transicion := 0.35
## Grupo del jugador. Vacío = automático.
@export var grupo_jugador := ""

signal jugador_entro(body: Node)
signal jugador_salio(body: Node)

var _dentro := {}

func _ready() -> void:
	if Engine.is_editor_hint():
		if get_child_count() == 0:
			var cs := CollisionShape2D.new()
			cs.name = "Forma"
			var box := RectangleShape2D.new()
			box.size = Vector2(256, 256)
			cs.shape = box
			add_child(cs)
			cs.owner = get_tree().edited_scene_root if get_tree().edited_scene_root else self
		return
	monitoring = true
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	area_entered.connect(_on_enter)
	area_exited.connect(_on_exit)

func _es_jugador(n: Node) -> bool:
	if grupo_jugador != "":
		return n.is_in_group(grupo_jugador)
	if n.is_in_group("player") or n.is_in_group("jugador") or n.is_in_group("Player"):
		return true
	var cam := get_viewport().get_camera_2d()
	return cam != null and (n == cam or n.is_ancestor_of(cam))

func _on_enter(n: Node) -> void:
	if not _es_jugador(n) or _dentro.has(n):
		return
	_dentro[n] = true
	if _dentro.size() == 1:
		if preset_sonido:
			AudioFX.push_zone(_bus(), get_instance_id(), preset_sonido, prioridad, transicion)
		if efecto_pantalla:
			ScreenFX.get_or_create(get_tree()).push_temp(efecto_pantalla)
	jugador_entro.emit(n)

func _on_exit(n: Node) -> void:
	if not _dentro.has(n):
		return
	_dentro.erase(n)
	if _dentro.is_empty():
		_desactivar()
	jugador_salio.emit(n)

func _exit_tree() -> void:
	if not Engine.is_editor_hint() and not _dentro.is_empty():
		_dentro.clear()
		_desactivar()

func _desactivar() -> void:
	if preset_sonido:
		AudioFX.pop_zone(_bus(), get_instance_id(), transicion)
	if efecto_pantalla and ScreenFX.main and is_instance_valid(ScreenFX.main):
		ScreenFX.main.pop_temp(efecto_pantalla)

func _bus() -> String:
	return bus if bus != "" else AudioFX.world_bus()
