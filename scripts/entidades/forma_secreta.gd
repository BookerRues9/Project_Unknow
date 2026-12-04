@tool
extends Node3D
## FormaSecreta — una forma en la pared que SOLO se ve cuando la apuntas con la
## linterna (el nodo del grupo "linterna", creado por VistaLinterna).
##
## Ponla sobre una pared. Por defecto es un sprite/imagen; puedes cambiar la
## textura o meter tu propia malla como hija.
## Es @tool para verla en el editor (ahí sale visible para colocarla).

@export var textura: Texture2D:
	set(v):
		textura = v
		_aplicar()
@export var pixel_size: float = 0.01:
	set(v):
		pixel_size = v
		_aplicar()
@export var color: Color = Color(1, 1, 1):
	set(v):
		color = v
		_aplicar()
## Qué tan centrada debe estar en el haz para empezar a verse (grados).
@export var tolerancia_angulo: float = 20.0
## Velocidad de aparición/desaparición.
@export var velocidad_fade: float = 6.0
## Distancia máxima a la que puede revelarse.
@export var alcance: float = 14.0

var _sprite: Sprite3D
var _alpha: float = 0.0

func _ready() -> void:
	_sprite = get_node_or_null("Sprite") as Sprite3D
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.name = "Sprite"
		add_child(_sprite)
		if Engine.is_editor_hint():
			_sprite.owner = get_tree().edited_scene_root
	_aplicar()
	# En el juego arranca invisible; en el editor se ve para colocarla.
	_alpha = 1.0 if Engine.is_editor_hint() else 0.0
	_set_alpha(_alpha)

func _aplicar() -> void:
	var s := get_node_or_null("Sprite") as Sprite3D
	if s == null:
		return
	if textura:
		s.texture = textura
	s.pixel_size = pixel_size
	s.modulate = color
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var objetivo := 1.0 if _apuntada() else 0.0
	_alpha = move_toward(_alpha, objetivo, velocidad_fade * delta)
	_set_alpha(_alpha)

## True si la linterna la está apuntando (dentro del cono y a la vista).
func _apuntada() -> bool:
	var linterna := get_tree().get_first_node_in_group("linterna") as Node3D
	if linterna == null:
		return false
	var hacia := global_position - linterna.global_position
	var dist := hacia.length()
	if dist > alcance or dist < 0.01:
		return false
	# Ángulo entre la dirección de la linterna (-Z) y la dirección a la forma.
	var dir_linterna := -linterna.global_transform.basis.z
	var ang := rad_to_deg(dir_linterna.angle_to(hacia.normalized()))
	return ang <= tolerancia_angulo

func _set_alpha(a: float) -> void:
	if _sprite:
		var c := _sprite.modulate
		c.a = a
		_sprite.modulate = c
		_sprite.visible = a > 0.01
