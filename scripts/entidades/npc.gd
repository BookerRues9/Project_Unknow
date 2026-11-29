@tool
extends StaticBody3D
## NPC — personaje con sprite propio que habla al acercarse y presionar Z.
##
## Cada NPC se configura en el Inspector: su sprite, sus diálogos y el
## indicador que aparece sobre su cabeza (sprite, modelo 3D o ambos).
##
## Es @tool: el sprite se ve en el editor. La lógica de juego (detección,
## señales, input) solo corre al ejecutar.
## Nodos esperados: "Sprite" (Sprite3D), "AreaInteraccion" (Area3D), "Indicador" (Node3D).

enum TipoIndicador { NINGUNO, SPRITE, MODELO, AMBOS }

@export_group("Apariencia")
## Sprite del cuerpo del NPC (distinto para cada uno).
@export var sprite_npc: Texture2D:
	set(v):
		sprite_npc = v
		_aplicar_apariencia()
@export var pixel_size: float = 0.02:
	set(v):
		pixel_size = v
		_aplicar_apariencia()
## Si true, el sprite gira para mirar a la cámara (billboard vertical).
@export var mirar_a_camara: bool = false:
	set(v):
		mirar_a_camara = v
		_aplicar_apariencia()

@export_group("Diálogo")
## Claves de Lang que se dirán en orden al presionar Z.
@export var dialogos: Array[String] = []

@export_group("Indicador sobre la cabeza")
@export var tipo_indicador: TipoIndicador = TipoIndicador.SPRITE
## Sprite que flota sobre la cabeza (ej: un "!" o un globo).
@export var indicador_sprite: Texture2D
## Modelo 3D que flota sobre la cabeza (un .glb/.tscn).
@export var indicador_modelo: PackedScene
## Altura del indicador respecto al NPC.
@export var altura_indicador: float = 1.6

@export_group("Detección")
@export var grupo_jugador: String = "Jugador"

var _cerca: bool = false
var _t: float = 0.0
var _ind_sprite: Sprite3D
var _ind_modelo: Node3D

func _ready() -> void:
	_aplicar_apariencia()

	# A partir de aquí: SOLO en el juego, no en el editor.
	if Engine.is_editor_hint():
		return

	var indicador := get_node_or_null("Indicador") as Node3D
	if indicador:
		indicador.position.y = altura_indicador
		_construir_indicador(indicador)
		indicador.visible = false

	var area := get_node_or_null("AreaInteraccion") as Area3D
	if area:
		area.body_entered.connect(_on_entrar)
		area.body_exited.connect(_on_salir)

## Aplica el sprite y sus ajustes. Funciona también en el editor (@tool).
func _aplicar_apariencia() -> void:
	var s := get_node_or_null("Sprite") as Sprite3D
	if s == null:
		return
	if sprite_npc:
		s.texture = sprite_npc
	s.pixel_size = pixel_size
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if mirar_a_camara else BaseMaterial3D.BILLBOARD_DISABLED

func _construir_indicador(indicador: Node3D) -> void:
	var usar_sprite := tipo_indicador == TipoIndicador.SPRITE or tipo_indicador == TipoIndicador.AMBOS
	var usar_modelo := tipo_indicador == TipoIndicador.MODELO or tipo_indicador == TipoIndicador.AMBOS

	if usar_sprite and indicador_sprite:
		_ind_sprite = Sprite3D.new()
		_ind_sprite.texture = indicador_sprite
		_ind_sprite.pixel_size = pixel_size
		_ind_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED   # el indicador siempre mira a cámara
		_ind_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_ind_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_ind_sprite.shaded = false
		indicador.add_child(_ind_sprite)

	if usar_modelo and indicador_modelo:
		_ind_modelo = indicador_modelo.instantiate()
		if usar_sprite and indicador_sprite:
			_ind_modelo.position.x = 0.5   # corre el modelo al lado si también hay sprite
		indicador.add_child(_ind_modelo)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var indicador := get_node_or_null("Indicador") as Node3D
	if indicador and indicador.visible:
		_t += delta
		indicador.position.y = altura_indicador + sin(_t * 3.0) * 0.1

func _unhandled_input(event: InputEvent) -> void:
	if not _cerca:
		return
	# Si ya hay un diálogo abierto, Dialog maneja la Z (no iniciamos otro).
	var dlg := get_node_or_null("/root/Dialog")
	if dlg and dlg.activo:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z:
		_hablar()
		get_viewport().set_input_as_handled()

func _hablar() -> void:
	var dlg := get_node_or_null("/root/Dialog")
	if dlg == null or dialogos.is_empty():
		return
	for clave in dialogos:
		dlg.message(clave)

# --- detección ---

func _es_jugador(n: Node) -> bool:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		if n.is_in_group(g):
			return true
	return false

func _on_entrar(body: Node) -> void:
	if _es_jugador(body):
		_cerca = true
		var indicador := get_node_or_null("Indicador") as Node3D
		if indicador:
			indicador.visible = true

func _on_salir(body: Node) -> void:
	if _es_jugador(body):
		_cerca = false
		var indicador := get_node_or_null("Indicador") as Node3D
		if indicador:
			indicador.visible = false
