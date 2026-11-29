extends Node
## Dialog — sistema de diálogos estilo Undertale.
##
## Se renderiza DENTRO del SubViewport del juego (GameManager.viewport_juego),
## así aparece a 640x480 y escala junto con el juego, no sobre la ventana.
##
## Autoload sugerido: nombre "Dialog" (requiere los autoloads "Lang" y "GameManager").
##
## USO BÁSICO (desde un NPC, trigger, etc.):
##   Dialog.message("welcome_text")
##   Dialog.message("welcome_text2")
## La clave se pasa a Lang para obtener el texto. Si la clave no existe,
## se muestra la clave tal cual (útil mientras escribes los diálogos).
##
## CONTROLES:
##   Z -> avanzar (si está escribiendo, primero completa la línea)
##   X -> completar la línea actual (mostrar todo el texto ya)
##   C -> saltar TODO el diálogo y cerrar
##
## BLOQUEAR AL JUGADOR:
##   El jugador (cuando exista) revisa  Dialog.activo  y no se mueve si es true.
##   También puedes conectar  Dialog.dialogo_iniciado / Dialog.dialogo_terminado.
##
## OPCIONES por mensaje (todas opcionales):
##   Dialog.message("clave", {
##       "velocidad": 30,            # caracteres por segundo
##       "color": Color.YELLOW,      # o "#ffee00"
##       "tamano": 16,               # tamaño de fuente
##       "fuente": "res://assets/fuentes/otra.tres",
##       "sonido": "res://assets/audio/UI/otro_blip.wav",
##       "args": {"nombre": "Dani"}, # para textos con {nombre}
##   })

signal dialogo_iniciado
signal dialogo_terminado

# --- CONFIGURACIÓN POR DEFECTO (ajústala a tu gusto) ---
const RUTA_SPRITE_CAJA := "res://assets/sprites/ui/caja_dialogo.png"  # opcional; si no existe, usa un panel dibujado
const PATCH_MARGEN := 16        # margen del nine-patch (evita que el sprite se estire feo)
const RUTA_SONIDO := "res://assets/audio/UI/Blip1.wav"
const RUTA_FUENTE := "res://assets/fuentes/depixel.tres"
const VELOCIDAD := 30.0         # caracteres por segundo por defecto
const COLOR_DEF := Color(1, 1, 1)
const TAMANO_DEF := 16

# Margen de la caja respecto a los bordes del viewport del juego (640x480)
const MARGEN := 20
const ALTO_CAJA := 120
const PAD := 16                 # relleno interno del texto
const GRUPO_PERSISTENTE := "ui_persistente"  # GameManager no borra esto al cambiar de escena

# --- ESTADO ---
var activo: bool = false        # <-- EL JUGADOR REVISA ESTO para bloquear movimiento

var _capa: CanvasLayer          # se mete DENTRO del viewport del juego
var _caja: Control
var _fondo: Control
var _label: RichTextLabel
var _flecha: Label
var _audio: AudioStreamPlayer

var _cola: Array = []
var _actual: Dictionary = {}
var _total: int = 0
var _mostrados: float = 0.0
var _ultimo_sonado: int = 0
var _escribiendo: bool = false
var _parpadeo: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # funciona aunque el juego esté en pausa

	# --- Capa que se renderiza dentro del viewport del juego ---
	_capa = CanvasLayer.new()
	_capa.layer = 100
	_capa.add_to_group(GRUPO_PERSISTENTE)   # para que GameManager no la borre

	# --- Caja anclada abajo, centrada, con margen (nunca se sale) ---
	_caja = Control.new()
	_caja.anchor_left = 0.0
	_caja.anchor_right = 1.0
	_caja.anchor_top = 1.0
	_caja.anchor_bottom = 1.0
	_caja.offset_left = MARGEN
	_caja.offset_right = -MARGEN
	_caja.offset_top = -(ALTO_CAJA + MARGEN)
	_caja.offset_bottom = -MARGEN
	_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_caja)

	# --- Fondo: sprite nine-patch si existe, si no un panel dibujado ---
	if ResourceLoader.exists(RUTA_SPRITE_CAJA):
		var np := NinePatchRect.new()
		np.texture = load(RUTA_SPRITE_CAJA)
		np.patch_margin_left = PATCH_MARGEN
		np.patch_margin_top = PATCH_MARGEN
		np.patch_margin_right = PATCH_MARGEN
		np.patch_margin_bottom = PATCH_MARGEN
		_fondo = np
	else:
		var panel := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.92)
		sb.border_color = Color(1, 1, 1)
		sb.set_border_width_all(4)
		panel.add_theme_stylebox_override("panel", sb)
		_fondo = panel
	_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caja.add_child(_fondo)

	# --- Texto con efecto máquina de escribir ---
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true       # permite [color], [b], etc. dentro del texto
	_label.scroll_active = false
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = PAD
	_label.offset_top = PAD
	_label.offset_right = -PAD
	_label.offset_bottom = -PAD
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(RUTA_FUENTE):
		_label.add_theme_font_override("normal_font", load(RUTA_FUENTE))
	_label.add_theme_font_size_override("normal_font_size", TAMANO_DEF)
	_label.add_theme_color_override("default_color", COLOR_DEF)
	_caja.add_child(_label)

	# --- Flecha: indica que la caja existe y que hay que presionar Z ---
	_flecha = Label.new()
	_flecha.text = "▼"
	_flecha.add_theme_color_override("font_color", Color(1, 1, 1))
	_flecha.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_flecha.offset_left = -28
	_flecha.offset_top = -26
	_flecha.offset_right = -8
	_flecha.offset_bottom = -4
	_flecha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caja.add_child(_flecha)

	# --- Sonido de escritura (va en el autoload, el audio es global) ---
	_audio = AudioStreamPlayer.new()
	if ResourceLoader.exists(RUTA_SONIDO):
		_audio.stream = load(RUTA_SONIDO)
	add_child(_audio)

	_caja.visible = false
	activo = false

# ================================================================= API pública

## Encola un mensaje. 'clave' se traduce con Lang. Arranca solo si no hay diálogo.
func message(clave: String, opciones: Dictionary = {}) -> void:
	var entrada := opciones.duplicate()
	entrada["texto"] = _traducir(clave, opciones.get("args", {}))
	_cola.append(entrada)
	if not activo:
		_iniciar()

## Cierra el diálogo de inmediato (equivale a presionar C).
func cerrar() -> void:
	_saltar_todo()

# ================================================================= interno

## Asegura que la caja viva DENTRO del viewport del juego (o, si aún no existe,
## sobre la ventana como respaldo). Se llama al empezar cada diálogo.
func _asegurar_capa() -> void:
	var destino: Node = get_tree().root
	if GameManager.viewport_juego != null:
		destino = GameManager.viewport_juego
	if _capa.get_parent() == destino:
		return
	if _capa.get_parent() != null:
		_capa.get_parent().remove_child(_capa)
	destino.add_child(_capa)

func _traducir(clave: String, args: Dictionary) -> String:
	var l := get_node_or_null("/root/Lang")
	if l:
		return l.t(clave, args)
	return clave   # si aún no agregaste el autoload Lang, muestra la clave

func _iniciar() -> void:
	_asegurar_capa()
	activo = true
	_caja.visible = true
	dialogo_iniciado.emit()
	_siguiente()

func _siguiente() -> void:
	if _cola.is_empty():
		_cerrar()
		return
	_actual = _cola.pop_front()

	# Aplica estilo de este mensaje (o el por defecto)
	var tam: int = int(_actual.get("tamano", TAMANO_DEF))
	_label.add_theme_font_size_override("normal_font_size", tam)
	_label.add_theme_color_override("default_color", _a_color(_actual.get("color", COLOR_DEF)))
	if _actual.has("fuente") and ResourceLoader.exists(_actual["fuente"]):
		_label.add_theme_font_override("normal_font", load(_actual["fuente"]))
	if _actual.has("sonido") and ResourceLoader.exists(_actual["sonido"]):
		_audio.stream = load(_actual["sonido"])

	_label.text = str(_actual.get("texto", ""))
	_total = _label.get_total_character_count()
	_label.visible_characters = 0
	_mostrados = 0.0
	_ultimo_sonado = 0
	_escribiendo = true
	_flecha.visible = false

func _process(delta: float) -> void:
	if not activo:
		return

	# Efecto máquina de escribir
	if _escribiendo:
		var vel: float = float(_actual.get("velocidad", VELOCIDAD))
		_mostrados += vel * delta
		var vc := int(_mostrados)
		if vc >= _total:
			_completar()
		else:
			_label.visible_characters = vc
			_sonar_hasta(vc)

	# Parpadeo de la flecha cuando la línea ya está completa
	if _flecha.visible:
		_parpadeo += delta
		_flecha.modulate.a = 1.0 if fmod(_parpadeo, 0.8) < 0.4 else 0.2

func _sonar_hasta(vc: int) -> void:
	if _audio.stream == null:
		return
	var texto_plano := _label.get_parsed_text()
	while _ultimo_sonado < vc and _ultimo_sonado < texto_plano.length():
		var ch := texto_plano[_ultimo_sonado]
		_ultimo_sonado += 1
		if ch != " " and ch != "\n" and ch != "\t":
			_audio.play()
			break   # un sonido por frame basta; evita saturar el audio

func _completar() -> void:
	_label.visible_characters = -1   # muestra todo
	_escribiendo = false
	_ultimo_sonado = _total
	_flecha.visible = true
	_parpadeo = 0.0

func _cerrar() -> void:
	_caja.visible = false
	activo = false
	_actual = {}
	_cola.clear()
	dialogo_terminado.emit()

func _saltar_todo() -> void:
	_cola.clear()
	_cerrar()

func _a_color(v) -> Color:
	if v is Color:
		return v
	if v is String:
		return Color.html(v)
	return COLOR_DEF

# ================================================================= input

func _input(event: InputEvent) -> void:
	if not activo:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Z:
				if _escribiendo:
					_completar()
				else:
					_siguiente()
				get_viewport().set_input_as_handled()
			KEY_X:
				if _escribiendo:
					_completar()
				get_viewport().set_input_as_handled()
			KEY_C:
				_saltar_todo()
				get_viewport().set_input_as_handled()
