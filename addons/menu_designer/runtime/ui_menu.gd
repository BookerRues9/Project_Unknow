@tool
@icon("res://addons/menu_designer/runtime/ui_menu_icon.svg")
class_name UIMenu
extends Control
## Muestra un menú diseñado con el Editor de Menús (archivo .json).
##
## Desde código:
##   var menu := UIMenu.open("res://menus/principal.json", self)
##   menu.action.connect(_on_menu_action)
##
## Como nodo en una escena: Agregar nodo hijo → UIMenu, elige "Menu File" en el
## Inspector y conecta la señal "action" desde la pestaña Nodo.
##
## El menú se adapta a cualquier resolución, respeta la zona segura (notch),
## oculta lo que no es de la plataforma actual, reproduce sonidos y anima los
## elementos según lo que configuraste en el editor.

## Se emite cuando el jugador usa un elemento que tiene "acción".
## valor: null en botones, bool en interruptores, float en barras,
## int en listas desplegables, String en campos de texto.
signal action(action_name: String, element_id: String, value: Variant)
## Terminó la animación de entrada.
signal intro_finished
## Terminó hide_animated(); el menú ya está oculto.
signal closed
## Se cambió de menú con go_to() / go_back() (o un botón "Ir a menú").
## menu es el menú que quedó activo.
signal menu_changed(menu: UIMenu)
## Se cambió de pestaña. tabs_id: id del elemento Pestañas; page: página activa.
signal tab_changed(tabs_id: String, page: String)

const TYPES := ["panel", "label", "button", "image", "slider", "toggle", "dropdown", "input", "scene", "tabs", "list", "selector"]
const INTERACTIVE := ["button", "slider", "toggle", "dropdown", "input", "tabs", "selector"]
const TEX_STATES := ["tex_normal", "tex_hover", "tex_pressed", "tex_disabled", "tex_focus"]

@export_file("*.json") var menu_file := "":
	set(v):
		menu_file = v
		if is_inside_tree():
			if v != "":
				load_menu(v)
			else:
				set_data({})

## Enfoca un elemento al abrir el menú (para mando/teclado). En pantallas
## táctiles no se enfoca nada para no mostrar el recuadro de foco.
@export var auto_focus := true
## Emitir action("back") al pulsar ui_cancel (Esc / botón B).
@export var back_action := true
## Reproducir las animaciones de entrada al abrir el menú.
@export var play_intro := true
## Reproducir los sonidos configurados en el menú.
@export var sounds_enabled := true

var data := {}
var nodes := {}   # id -> Control
var rects := {}   # id -> Rect2 en coordenadas locales
var layout_scale := 1.0
var layout_area := Rect2()

## Modo editor: sin interacción y con vista previa de plataforma.
var editor_mode := false
var preview_tags := PackedStringArray()
## Zona segura simulada en el editor (vacía = pantalla completa).
var preview_safe_area := Rect2()

# --- animación
var _time := 0.0
var _anim_preview := false  # vista previa de animaciones en el editor
var _state := {}            # id -> {hover, hs, press, ph, t, dur, kind, wanted}
var _padre_lista := {}      # id de fila -> id de la lista que la contiene
var _scroll := {}           # id de lista -> desplazamiento (px)
var _contenido := {}        # id de lista -> alto total de las filas (px)
var _fila_activa := {}      # id de lista -> id de la fila resaltada
var _tw_scroll := {}
var _tw_resalte := {}
var _base := {}             # id -> {rot, alpha}
var _sprites := []          # animaciones de sprites activas
var _phase_done := Callable() # se llama cuando ningún elemento está animándose
var _bg: ColorRect
var _bg_tween: Tween
var _bg_move := {}
# --- navegación entre menús
var menu_path := ""
var _nav_root: UIMenu = null  # menú que lleva la pila (null = este)
var _stack: Array[UIMenu] = []
var _submenus := {}           # ruta -> UIMenu
var _entered_with := Vector2.ZERO
var _busy := false
# --- sonido
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _streams := {}
var _quiet := false
var _last_slider_sound := 0.0
# --- pestañas
var _pages := {}       # id del elemento Pestañas -> página activa
var _page_group := {}  # página -> id del elemento Pestañas que la controla
## Página a mostrar por grupo al construir (la usa el editor).
var page_override := {}
var _icon_cache := {}

static func open(path: String, parent: Node) -> UIMenu:
	var m := UIMenu.new()
	m.name = path.get_file().get_basename()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(m)
	m.load_menu(path)
	return m

func _ready() -> void:
	var designer := editor_mode # true solo dentro de la pestaña "Menús"
	# Como nodo en el editor de escenas: vista previa estática
	if Engine.is_editor_hint() and not editor_mode:
		editor_mode = true
	if not designer:
		if not Engine.is_editor_hint():
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Recién agregado como nodo: ocupar toda la pantalla/padre
		if size == Vector2.ZERO and (get_parent() is Control or get_parent() is Window):
			set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not UIStrings.events.language_changed.is_connected(_on_language_changed):
		UIStrings.events.language_changed.connect(_on_language_changed)
	if data.is_empty() and menu_file != "":
		load_menu(menu_file)

func _exit_tree() -> void:
	if UIStrings.events.language_changed.is_connected(_on_language_changed):
		UIStrings.events.language_changed.disconnect(_on_language_changed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not data.is_empty():
		relayout()

func load_menu(path: String) -> Error:
	var text := _read(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("UIMenu: no se pudo leer %s" % path)
		return ERR_PARSE_ERROR
	menu_path = path
	set_data(parsed)
	return OK

func set_data(d: Dictionary) -> void:
	data = d
	rebuild()

func get_element(id: String) -> Control:
	return nodes.get(id)

## Cambia el texto de un elemento en tiempo de ejecución (texto literal o clave).
func set_element_text(id: String, text: String) -> void:
	var el := _find(id)
	if el.is_empty():
		return
	el["text"] = text
	_apply_text(nodes.get(id), el)

## Muestra u oculta un elemento. Con animated = true usa sus animaciones de
## entrada y salida (configuradas en el editor).
func set_element_visible(id: String, v: bool, animated: bool = false) -> void:
	var n: Control = nodes.get(id)
	if n == null:
		return
	var el := _find(id)
	_state[id].wanted = v
	v = v and _page_ok(id)
	if not animated or editor_mode:
		_state[id].ph = 0
		n.visible = v
		return
	if v:
		var k := str(_p(el, "anim_in", "none"))
		if k == "none":
			k = "fade"
		_phase(id, 1, k, 0.0, float(_p(el, "anim_in_time", 0.35)))
	elif n.visible:
		var k := _out_kind(el)
		if k == "none":
			k = "fade"
		_phase(id, -1, k, 0.0, _out_time(el))

func show_element(id: String) -> void:
	set_element_visible(id, true, true)

func hide_element(id: String) -> void:
	set_element_visible(id, false, true)

## Activa o desactiva la interacción (ratón, mando, teclado) sin ocultar el
## menú. Útil cuando abres otro menú encima de este.
func set_interactive(on: bool) -> void:
	for el in data.get("elements", []):
		var n: Control = nodes.get(el.get("id", ""))
		if n == null or not str(el.get("type", "")) in INTERACTIVE:
			continue
		var targets: Array = n.get_children() if el.get("type") == "tabs" else [n]
		for c in targets:
			c.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
			c.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	set_process_unhandled_input(on)
	if on:
		_aplicar_niveles()

func tags() -> PackedStringArray:
	return preview_tags if editor_mode and not preview_tags.is_empty() else UIPlatform.current_tags()

# ------------------------------------------------------------------ mostrar / ocultar animado

## Muestra el menú reproduciendo las animaciones de entrada.
func show_animated() -> void:
	visible = true
	_bg_fade(1.0, 0.2)
	_play_intro()
	_play_sound("open")
	set_interactive(true)
	focus_default()

## Oculta el menú con la animación de salida de cada elemento (por defecto la
## entrada al revés). Emite "closed" al acabar.
##   await menu.hide_animated()
func hide_animated() -> Signal:
	_play_sound("close")
	set_interactive(false)
	var stagger := float(data.get("stagger", 0.06))
	var i := 0
	for el in data.get("elements", []):
		var id: String = el.get("id", "")
		var n: Control = nodes.get(id)
		if n == null or not n.visible:
			continue
		var k := _out_kind(el)
		if k != "none":
			_phase(id, -1, k, i * stagger * 0.5, _out_time(el))
			i += 1
	_bg_fade(0.0, float(data.get("anim_out_time", 0.25)))
	_when_done(func():
		visible = false
		_restore_wanted()
		closed.emit())
	return closed

## Vista previa de la entrada en el editor de menús.
func preview_intro() -> void:
	_anim_preview = true
	_play_intro()
	_when_done(func():
		_anim_preview = false
		relayout())

func _play_intro() -> void:
	var stagger := float(data.get("stagger", 0.06))
	var i := 0
	for el in data.get("elements", []):
		var id: String = el.get("id", "")
		if not nodes.has(id) or not _should_show(id):
			continue
		var k := str(_p(el, "anim_in", "none"))
		if k == "none":
			nodes[id].visible = true
			continue
		_phase(id, 1, k, float(_p(el, "anim_in_delay", 0.0)) + i * stagger, float(_p(el, "anim_in_time", 0.35)))
		i += 1
	_when_done(func(): intro_finished.emit())

func _has_intro_anims() -> bool:
	for el in data.get("elements", []):
		if str(_p(el, "anim_in", "none")) != "none":
			return true
	return false

## Animación de salida de un elemento ("reverse" = la entrada al revés).
func _out_kind(el: Dictionary) -> String:
	var k := str(_p(el, "anim_out", "reverse"))
	return str(_p(el, "anim_in", "none")) if k == "reverse" else k

func _out_time(el: Dictionary) -> float:
	return float(_p(el, "anim_out_time", data.get("anim_out_time", 0.25)))

func _phase(id: String, mode: int, kind: String, delay: float, dur: float) -> void:
	var st: Dictionary = _state[id]
	st.ph = mode
	st.t = -delay
	st.dur = max(dur, 0.01)
	st.kind = kind
	if mode == 1:
		nodes[id].visible = true
	set_process(true)

func _any_phase() -> bool:
	for id in _state:
		if _state[id].ph != 0:
			return true
	return false

func _when_done(cb: Callable) -> void:
	_phase_done = cb
	if not _any_phase():
		_finish_phases.call_deferred()

func _finish_phases() -> void:
	if _any_phase() or not _phase_done.is_valid():
		return
	var cb := _phase_done
	_phase_done = Callable()
	cb.call()

func _restore_wanted() -> void:
	for id in _state:
		_state[id].ph = 0
		nodes[id].visible = _should_show(id)
	relayout()

func _bg_fade(to: float, time: float) -> void:
	if _bg == null:
		return
	_bg_move = {}
	_bg.position = Vector2.ZERO
	if _bg_tween:
		_bg_tween.kill()
	if time <= 0.0 or not is_inside_tree():
		_bg.modulate.a = to
		_bg.visible = to > 0.0
		return
	_bg.visible = true
	_bg_tween = create_tween()
	_bg_tween.tween_property(_bg, "modulate:a", to, time)
	if to <= 0.0:
		_bg_tween.tween_callback(func(): _bg.visible = false)

## Desliza el fondo del menú junto con los elementos (from/to en pantallas:
## (-1, 0) = una pantalla a la izquierda). Sin dirección hace fundido.
func _bg_slide(from: Vector2, to: Vector2, time: float, showing: bool) -> void:
	if _bg == null:
		return
	if from == to or time <= 0.0:
		_bg_fade(1.0 if showing else 0.0, time)
		return
	if _bg_tween:
		_bg_tween.kill()
	_bg.visible = true
	_bg.modulate.a = 1.0
	_bg_move = {"from": from, "to": to, "t": 0.0, "dur": time, "showing": showing}
	_bg.position = from * size
	set_process(true)

# ------------------------------------------------------------------ navegación entre menús

## Menú que maneja la navegación (el primero que se abrió).
func nav_root() -> UIMenu:
	return _nav_root if _nav_root else self

## Menú que se está mostrando ahora.
func current_menu() -> UIMenu:
	var r := nav_root()
	return r._stack[-1] if not r._stack.is_empty() else r

## Abre otro menú con una transición. direction: "left" (este menú se va a la
## izquierda y el nuevo entra por la derecha), "right", "up", "down", "fade"
## o "none". go_back() hace lo mismo al revés.
##   menu.go_to("res://menus/opciones.json", "left")
func go_to(path: String, direction: String = "left") -> UIMenu:
	var r := nav_root()
	if r != self:
		return r.go_to(path, direction)
	if _busy:
		return null
	var from := current_menu()
	if from.menu_path == path:
		return from
	var to: UIMenu = _submenus.get(path)
	if to == null:
		to = UIMenu.new()
		to.name = path.get_file().get_basename().validate_node_name()
		to.play_intro = false
		to.auto_focus = auto_focus
		to.sounds_enabled = sounds_enabled
		to._nav_root = self
		to.set_meta("_ui_submenu", true)
		to.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		to.mouse_filter = Control.MOUSE_FILTER_IGNORE
		to.visible = false
		add_child(to)
		if to.load_menu(path) != OK:
			to.queue_free()
			return null
		to.action.connect(func(a, i, v): action.emit(a, i, v))
		_submenus[path] = to
	elif _stack.has(to):
		return to # ya está abierto más atrás en la pila
	move_child(to, -1) # dibujarlo encima
	to._entered_with = _dir_vec(direction)
	_stack.append(to)
	_run_transition(from, to, to._entered_with, direction == "none")
	return to

## Vuelve al menú anterior con la transición inversa. false si ya estás en el primero.
func go_back() -> bool:
	var r := nav_root()
	if r != self:
		return r.go_back()
	if _busy or _stack.is_empty():
		return false
	var from: UIMenu = _stack.pop_back()
	var to := current_menu()
	_run_transition(from, to, -from._entered_with, false)
	return true

## Vuelve directamente al primer menú.
func go_home() -> void:
	var r := nav_root()
	while r._stack.size() > 1:
		var m: UIMenu = r._stack.pop_back()
		m._hide_instant()
	r.go_back()

func _run_transition(from: UIMenu, to: UIMenu, move: Vector2, instant: bool) -> void:
	var r := nav_root()
	r._busy = true
	var t := 0.0 if instant else float(to.data.get("transition_time", data.get("transition_time", 0.4)))
	from._transition_out(move, t)
	to._transition_in(move, t)
	to._when_done(func():
		r._busy = false
		to.set_interactive(true)
		to.focus_default()
		r.menu_changed.emit(to))

## Salida por transición. move: hacia dónde se mueve el contenido.
func _transition_out(move: Vector2, time: float) -> void:
	set_interactive(false)
	var kind := _screen_kind(move)
	var stagger := float(data.get("transition_stagger", 0.03))
	var keep_bg := false
	var i := 0
	for el in data.get("elements", []):
		var id: String = el.get("id", "")
		var n: Control = nodes.get(id)
		if n == null or not n.visible:
			continue
		if _is_fixed(el):
			keep_bg = true
			continue
		if time <= 0.0:
			n.visible = false
			_state[id].ph = 0
		else:
			_phase(id, -1, kind, i * stagger, time)
			i += 1
	if not keep_bg:
		_bg_slide(Vector2.ZERO, move, time, false)
	_when_done(func(): pass)

## Entrada por transición: llega desde el lado contrario al movimiento.
func _transition_in(move: Vector2, time: float) -> void:
	var was_visible := visible and (_bg == null or _bg.visible)
	visible = true
	set_interactive(false)
	var kind := _screen_kind(-move)
	var stagger := float(data.get("transition_stagger", 0.03))
	var i := 0
	for el in data.get("elements", []):
		var id: String = el.get("id", "")
		var n: Control = nodes.get(id)
		if n == null or not _should_show(id):
			continue
		if _is_fixed(el):
			if not n.visible:
				if time > 0.0:
					_phase(id, 1, "fade", 0.0, time)
				else:
					n.visible = true
			continue
		if time <= 0.0:
			n.visible = true
			_state[id].ph = 0
		else:
			_phase(id, 1, kind, i * stagger, time)
			i += 1
	if not was_visible or (_bg and (not _bg.visible or _bg.modulate.a < 1.0 or _bg.position != Vector2.ZERO)):
		_bg_slide(-move, Vector2.ZERO, time, true)

func _hide_instant() -> void:
	set_interactive(false)
	for id in _state:
		_state[id].ph = 0
		nodes[id].visible = false
	_bg_fade(0.0, 0.0)

## Los elementos "fijos" no se mueven al cambiar de menú (p. ej. el fondo 3D).
func _is_fixed(el: Dictionary) -> bool:
	return bool(_p(el, "fixed", str(el.get("type", "")) == "scene"))

static func _dir_vec(direction: String) -> Vector2:
	match direction:
		"left": return Vector2.LEFT
		"right": return Vector2.RIGHT
		"up": return Vector2.UP
		"down": return Vector2.DOWN
	return Vector2.ZERO

static func _screen_kind(move: Vector2) -> String:
	if move == Vector2.LEFT: return "screen_left"
	if move == Vector2.RIGHT: return "screen_right"
	if move == Vector2.UP: return "screen_up"
	if move == Vector2.DOWN: return "screen_down"
	return "fade"

# ------------------------------------------------------------------ construcción

func rebuild() -> void:
	for c in get_children():
		if c is AudioStreamPlayer or c.has_meta("_ui_submenu"):
			continue
		remove_child(c)
		c.queue_free()
	nodes.clear()
	rects.clear()
	_state.clear()
	_base.clear()
	_sprites.clear()
	_bg = null
	if data.is_empty():
		return
	if data.has("theme") and str(data.theme) != "" and ResourceLoader.exists(data.theme):
		theme = load(data.theme)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if data.get("pixel_art", false) else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_icon_cache.clear()
	_init_pages()
	var bg := str(data.get("background", ""))
	if bg != "":
		var cr := ColorRect.new()
		cr.name = "_background"
		# Fondo "blur"/"desenfoque" = shader que difumina lo que hay detrás
		# (el juego pausado). En el editor no hay nada detrás, así que se ve gris.
		if bg == "blur" or bg == "desenfoque":
			var sh := load("res://addons/menu_designer/shaders/fondo_desenfoque.gdshader")
			if sh:
				var mat := ShaderMaterial.new()
				mat.shader = sh
				mat.set_shader_parameter("desenfoque", float(data.get("blur_radio", 3.0)))
				mat.set_shader_parameter("oscurecer", float(data.get("blur_oscurecer", 0.35)))
				cr.material = mat
			cr.color = Color(0.2, 0.2, 0.2, 1.0) if editor_mode else Color.WHITE
		else:
			cr.color = Color.from_string(bg, Color.BLACK)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not editor_mode:
			cr.mouse_filter = Control.MOUSE_FILTER_STOP # no dejar pasar clics al menú de atrás
		add_child(cr)
		_bg = cr
	var t := tags()
	for el in data.get("elements", []):
		if not UIPlatform.matches(el.get("platforms", []), t):
			continue
		var n := _create(el, t)
		if n == null:
			continue
		var id: String = el.get("id", "")
		n.name = id.validate_node_name()
		add_child(n)
		nodes[id] = n
		_state[id] = {"hover": false, "hs": 1.0, "press": -1.0, "ph": 0, "t": 0.0,
			"dur": 0.3, "kind": "", "wanted": bool(el.get("visible", true)) or editor_mode}
		_base[id] = {"rot": 0.0, "alpha": 1.0}
		if not editor_mode:
			n.visible = el.get("visible", true) and _page_ok(id)
			_connect_feedback(n, el, id)
		else:
			n.visible = _page_ok(id)
			if not el.get("visible", true):
				_base[id].alpha = 0.35
	_montar_listas()
	_sort_by_layer()
	for tid in _pages:
		_sync_tab_buttons(tid)
	relayout()
	_refresh_all_texts()
	if not editor_mode:
		if play_intro and _has_intro_anims():
			_play_intro()
		if auto_focus:
			focus_default.call_deferred()
	set_process(true)

## Ordena los nodos según la "Capa (z)" del editor. Se usa el orden de los
## hijos (no z_index) para que una capa negativa nunca quede detrás del padre.
func _sort_by_layer() -> void:
	var list := []
	var i := 0
	for el in data.get("elements", []):
		var n: Control = nodes.get(el.get("id", ""))
		if n:
			list.append([int(_p(el, "z", 0)), i, n])
		i += 1
	list.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var start := 1 if has_node("_background") else 0
	var k2 := 0
	for k in list.size():
		if list[k][2].get_parent() == self:  # las filas de una lista viven dentro de ella
			move_child(list[k][2], start + k2)
			k2 += 1

func _create(el: Dictionary, t: PackedStringArray) -> Control:
	var type := str(el.get("type", "label"))
	var n: Control
	match type:
		"panel":
			if str(_p(el, "texture", "")) != "":
				var np := NinePatchRect.new()
				var m := int(_p(el, "nine_patch_margin", 0))
				np.patch_margin_left = m; np.patch_margin_right = m
				np.patch_margin_top = m; np.patch_margin_bottom = m
				np.self_modulate = _color(_p(el, "color", "#ffffff"))
				_bind_sprite(np, "texture", _p(el, "texture", ""), el)
				n = np
			else:
				var pn := Panel.new()
				pn.add_theme_stylebox_override("panel", _box(el, _p(el, "bg_color", "#00000099")))
				n = pn
		"label":
			var l := Label.new()
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = _halign(_p(el, "align", "center"))
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			n = l
		"button":
			var b := Button.new()
			b.alignment = _halign(_p(el, "align", "center"))
			b.clip_text = true
			if str(_p(el, "icon", "")) != "":
				_bind_sprite(b, "icon", _p(el, "icon", ""), el)
				b.expand_icon = true
			_style_button(b, el)
			if not editor_mode:
				b.pressed.connect(func(): _emit(el, null))
			n = b
		"image":
			var tr := TextureRect.new()
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if _p(el, "keep_aspect", true) else TextureRect.STRETCH_SCALE
			tr.self_modulate = _color(_p(el, "color", "#ffffff"))
			tr.flip_h = bool(_p(el, "flip_h", false))
			_bind_sprite(tr, "texture", _p(el, "texture", ""), el)
			n = tr
		"slider":
			var s := HSlider.new()
			s.min_value = float(_p(el, "min", 0.0))
			s.max_value = float(_p(el, "max", 1.0))
			s.step = float(_p(el, "step", 0.05))
			s.value = float(_p(el, "value", 1.0))
			if not editor_mode:
				s.value_changed.connect(func(v): _emit(el, v))
			n = s
		"toggle" when str(_p(el, "toggle_style", "switch")) == "text":
			# interruptor con texto a la derecha (ON / OFF)
			var tb := Button.new()
			tb.toggle_mode = true
			tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			tb.button_pressed = bool(_p(el, "value", false))
			_style_button(tb, el)
			_valor_label(tb)
			_texto_toggle(tb, el)
			if not editor_mode:
				tb.toggled.connect(func(v):
					_texto_toggle(tb, el)
					_emit(el, v))
			n = tb
		"selector":
			# Selector:  Texto ............ < Opción >
			var sb := Button.new()
			sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_style_button(sb, el)
			_valor_label(sb)
			var ops: Array = _p(el, "options", [])
			sb.set_meta("valor", clampi(int(_p(el, "value", 0)), 0, maxi(ops.size() - 1, 0)))
			_texto_selector(sb, el)
			if not editor_mode:
				sb.pressed.connect(func(): _mover_selector(sb, el, 1))
				sb.gui_input.connect(func(e: InputEvent):
					if e.is_action_pressed("ui_left", true):
						_mover_selector(sb, el, -1)
						sb.accept_event()
					elif e.is_action_pressed("ui_right", true):
						_mover_selector(sb, el, 1)
						sb.accept_event())
			n = sb
		"list":
			n = _create_list(el)
		"toggle":
			var c := CheckButton.new()
			c.button_pressed = bool(_p(el, "value", false))
			_style_button(c, el)
			if not editor_mode:
				c.toggled.connect(func(v): _emit(el, v))
			n = c
		"dropdown":
			var o := OptionButton.new()
			_style_button(o, el)
			for k in _p(el, "options", []):
				o.add_item(UIStrings.t(str(k)))
			if o.item_count > 0:
				o.select(clampi(int(_p(el, "value", 0)), 0, o.item_count - 1))
			if not editor_mode:
				o.item_selected.connect(func(i): _emit(el, i))
			n = o
		"input":
			var le := LineEdit.new()
			le.alignment = _halign(_p(el, "align", "left"))
			if not editor_mode:
				le.text_submitted.connect(func(v): _emit(el, v))
			n = le
		"scene":
			n = _create_scene(el)
		"tabs":
			n = _create_tabs(el)
		_:
			push_warning("UIMenu: tipo desconocido '%s'" % type)
			return null
	_apply_skin(n, el, type)
	if type in ["label", "button", "toggle", "dropdown", "input"]:
		n.add_theme_color_override("font_color", _color(_p(el, "color", "#ffffff")))
		n.add_theme_color_override("font_placeholder_color", _color(_p(el, "color", "#ffffff"), 0.5))
		var font_path := str(_p(el, "font", data.get("font", "")))
		if font_path != "" and ResourceLoader.exists(font_path):
			n.add_theme_font_override("font", load(font_path))
		var outline := int(_p(el, "outline", 0))
		if outline > 0:
			n.add_theme_constant_override("outline_size", outline)
			n.add_theme_color_override("font_outline_color", _color(_p(el, "outline_color", "#000000")))
	if editor_mode:
		_disable_input(n)
	else:
		n.focus_mode = Control.FOCUS_ALL if type in ["button", "slider", "toggle", "dropdown", "input", "selector"] else Control.FOCUS_NONE
		if type in ["label", "image"]:
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n

## Escena 2D o 3D dentro del menú (p. ej. un fondo 3D animado).
## Puede ser siempre la misma, una al azar de una lista/carpeta (como los fondos
## de Half-Life 2), una distinta cada vez, o según el progreso (variable de Juego).
func _create_scene(el: Dictionary) -> Control:
	var holder := Control.new()
	holder.clip_contents = true
	holder.set_meta("el", el)
	var path := _elegir_escena(el)
	_poner_escena(holder, el, path)
	var fade := ColorRect.new()
	fade.name = "_fundido"
	fade.color = Color(_color(_p(el, "scene_fade_color", "#000000")), 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(fade)
	var cada := float(_p(el, "scene_rotate", 0.0))
	if cada > 0.0 and not editor_mode and _lista_escenas(el).size() > 1:
		var t := Timer.new()
		t.wait_time = cada
		t.autostart = true
		t.timeout.connect(_rotar_escena.bind(holder))
		holder.add_child(t)
	var interactive := bool(_p(el, "scene_input", false))
	holder.mouse_filter = Control.MOUSE_FILTER_STOP if interactive and not editor_mode else Control.MOUSE_FILTER_IGNORE
	return holder

func _poner_escena(holder: Control, el: Dictionary, path: String) -> void:
	var viejo := holder.get_node_or_null("_contenido")
	if viejo:
		holder.remove_child(viejo)
		viejo.queue_free()
	holder.set_meta("escena_actual", path)
	var ps = load(path) if path != "" and ResourceLoader.exists(path) else null
	var inst: Node = null
	if ps is PackedScene and (not editor_mode or _p(el, "editor_preview", true)):
		inst = ps.instantiate()
	var cont: Control
	if inst == null or inst is Control or inst is Node2D:
		cont = Control.new()
		cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if inst:
			cont.add_child(inst)
			if inst is Control:
				inst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		elif editor_mode:
			var ph := ColorRect.new()
			ph.color = Color(0.2, 0.3, 0.5, 0.35)
			ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			cont.add_child(ph)
	else:
		# 3D: se renderiza en su propio SubViewport
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.stretch_shrink = clampi(int(_p(el, "scene_shrink", 1)), 1, 8)
		svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sv := SubViewport.new()
		sv.own_world_3d = true
		sv.transparent_bg = bool(_p(el, "transparent", false))
		sv.handle_input_locally = false
		sv.add_child(inst)
		if _find_camera(inst) == null:
			var cam := Camera3D.new()
			cam.position = Vector3(0, 1.5, 5)
			sv.add_child(cam)
			cam.look_at.call_deferred(Vector3.ZERO)
		svc.add_child(sv)
		cont = svc
	cont.name = "_contenido"
	cont.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(cont)
	holder.move_child(cont, 0)

## Todas las escenas posibles: la lista + las de la carpeta.
func _lista_escenas(el: Dictionary) -> Array:
	var out := []
	for l in str(_p(el, "scene_list", "")).split("\n", false):
		var x := l.strip_edges()
		if x != "" and not x in out:
			out.append(x)
	var carpeta := str(_p(el, "scene_folder", "")).strip_edges()
	if carpeta != "":
		var d := DirAccess.open(carpeta)
		if d:
			var nombres := []
			for f in d.get_files():
				f = f.trim_suffix(".remap")  # en el juego exportado
				if f.ends_with(".tscn") or f.ends_with(".scn"):
					nombres.append(f)
			nombres.sort()
			for f in nombres:
				var r := carpeta.path_join(f)
				if not r in out:
					out.append(r)
	return out

const _FONDOS_CFG := "user://menu_fondos.cfg"

func _elegir_escena(el: Dictionary) -> String:
	var una := str(_p(el, "scene", ""))
	var modo := str(_p(el, "scene_pick", "one"))
	if modo == "one":
		return una
	var lista := _lista_escenas(el)
	if una != "" and not una in lista:
		lista.push_front(una)
	if lista.is_empty():
		return una
	if editor_mode:
		var fija := str(_p(el, "scene_editor_pick", ""))
		return fija if fija in lista else lista[0]
	var clave := str(el.get("id", "fondo"))
	var cfg := ConfigFile.new()
	cfg.load(_FONDOS_CFG)
	var ultimo := str(cfg.get_value("ultimo", clave, ""))
	var elegido := ""
	match modo:
		"random":
			var opciones := lista.duplicate()
			if opciones.size() > 1 and bool(_p(el, "scene_no_repeat", true)):
				opciones.erase(ultimo)
			elegido = opciones[randi() % opciones.size()]
		"sequence":
			var i := lista.find(ultimo)
			elegido = lista[(i + 1) % lista.size()]
		"progress":
			var var_nombre := str(_p(el, "scene_var", "capitulo"))
			var valor := 0
			var j := get_node_or_null("/root/Juego")
			if j and j.has_method("valor"):
				valor = int(j.valor(var_nombre, 0))
			elegido = lista[clampi(valor, 0, lista.size() - 1)]
		_:
			elegido = lista[0]
	cfg.set_value("ultimo", clave, elegido)
	cfg.save(_FONDOS_CFG)
	return elegido

## Cambia a otra escena de la lista con un fundido (opción "Cambiar cada X seg").
func _rotar_escena(holder: Control) -> void:
	if not is_instance_valid(holder) or not holder.is_inside_tree():
		return
	var el: Dictionary = holder.get_meta("el")
	var lista := _lista_escenas(el)
	var una := str(_p(el, "scene", ""))
	if una != "" and not una in lista:
		lista.push_front(una)
	lista.erase(holder.get_meta("escena_actual", ""))
	if lista.is_empty():
		return
	var siguiente: String = lista[randi() % lista.size()]
	var fade: ColorRect = holder.get_node("_fundido")
	var dur := float(_p(el, "scene_fade_time", 0.8))
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(fade, "color:a", 1.0, dur * 0.5)
	await tw.finished
	if not is_instance_valid(holder):
		return
	_poner_escena(holder, el, siguiente)
	var tw2 := create_tween().set_ignore_time_scale(true)
	tw2.tween_property(fade, "color:a", 0.0, dur * 0.5)

static func _find_camera(n: Node) -> Camera3D:
	if n is Camera3D:
		return n
	for c in n.get_children():
		var r := _find_camera(c)
		if r:
			return r
	return null

func _style_button(b: Button, el: Dictionary) -> void:
	var c := _color(_p(el, "color", "#ffffff"))
	for k in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, c)
	var normal: StyleBox
	var hover: StyleBox
	var pressed: StyleBox
	var disabled: StyleBox
	var focus: StyleBox
	if str(_p(el, "tex_normal", "")) != "":
		# Botón con sprites: una imagen (o animación) por estado
		normal = _tex_box(el, "tex_normal", "tex_normal")
		hover = _tex_box(el, "tex_hover", "tex_normal")
		pressed = _tex_box(el, "tex_pressed", "tex_hover")
		disabled = _tex_box(el, "tex_disabled", "tex_normal")
		if str(_p(el, "tex_focus", "")) != "":
			focus = _tex_box(el, "tex_focus", "tex_focus")
		else:
			focus = StyleBoxEmpty.new()
	else:
		var bg = _p(el, "bg_color", "")
		if str(bg) == "":
			return # usa el tema del proyecto
		var base := _color(bg)
		normal = _box(el, bg)
		hover = _box(el, base.lightened(0.15).to_html())
		pressed = _box(el, base.darkened(0.2).to_html())
		disabled = _box(el, base.darkened(0.5).to_html())
		var fb := _box(el, "#00000000")
		fb.draw_center = false
		fb.border_color = _color(_p(el, "focus_color", "#ffffff"))
		fb.set_border_width_all(3)
		focus = fb
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", focus)
	if not editor_mode:
		# Con mando/teclado el botón enfocado se ve como "encima"
		b.focus_entered.connect(func(): b.add_theme_stylebox_override("normal", hover))
		b.focus_exited.connect(func(): b.add_theme_stylebox_override("normal", normal))

func _has(el: Dictionary, key: String) -> bool:
	return str(_p(el, key, "")) != ""

## Sprites para los demás tipos de elemento.
func _apply_skin(n: Control, el: Dictionary, type: String) -> void:
	match type:
		"label":
			if _has(el, "tex_normal"):
				n.add_theme_stylebox_override("normal", _tex_box(el, "tex_normal", "tex_normal"))
		"input":
			if _has(el, "tex_normal"):
				var nb := _tex_box(el, "tex_normal", "tex_normal")
				n.add_theme_stylebox_override("normal", nb)
				n.add_theme_stylebox_override("read_only", nb)
				n.add_theme_stylebox_override("focus", _tex_box(el, "tex_focus", "tex_focus") if _has(el, "tex_focus") else StyleBoxEmpty.new())
		"slider":
			var boxes := []
			if _has(el, "tex_track"):
				var tb := _tex_box(el, "tex_track", "tex_track")
				n.add_theme_stylebox_override("slider", tb)
				boxes.append(tb)
			if _has(el, "tex_fill"):
				var fb := _tex_box(el, "tex_fill", "tex_fill")
				n.add_theme_stylebox_override("grabber_area", fb)
				n.add_theme_stylebox_override("grabber_area_highlight", fb)
				boxes.append(fb)
			n.set_meta("track_boxes", boxes)
		"dropdown":
			var pm: PopupMenu = n.get_popup()
			if _has(el, "tex_popup"):
				pm.add_theme_stylebox_override("panel", _tex_box(el, "tex_popup", "tex_popup"))
			if _has(el, "tex_popup_hover"):
				pm.add_theme_stylebox_override("hover", _tex_box(el, "tex_popup_hover", "tex_popup_hover"))
			pm.add_theme_color_override("font_color", _color(_p(el, "color", "#ffffff")))
			if data.get("pixel_art", false):
				pm.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST

## Iconos (agarrador de la barra, interruptor, flecha) escalados con el menú.
func _apply_icons(n: Control, el: Dictionary, type: String) -> void:
	var k := layout_scale * float(_p(el, "icon_scale", 1.0))
	match type:
		"slider":
			if _has(el, "tex_grabber"):
				var g := _scaled_icon(str(_p(el, "tex_grabber", "")), k, el)
				var gh := _scaled_icon(str(_p(el, "tex_grabber_hover", "")), k, el) if _has(el, "tex_grabber_hover") else g
				n.add_theme_icon_override("grabber", g)
				n.add_theme_icon_override("grabber_highlight", gh)
				n.add_theme_icon_override("grabber_disabled", g)
			var h := float(n.size.y) * float(_p(el, "track_height", 40.0)) / 100.0
			for b in n.get_meta("track_boxes", []):
				b.content_margin_top = h * 0.5
				b.content_margin_bottom = h * 0.5
		"toggle":
			for pair in [["tex_on", "checked"], ["tex_off", "unchecked"]]:
				if _has(el, pair[0]):
					var ic := _scaled_icon(str(_p(el, pair[0], "")), k, el)
					for suffix in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
						n.add_theme_icon_override(pair[1] + suffix, ic)
		"dropdown":
			if _has(el, "tex_arrow"):
				n.add_theme_icon_override("arrow", _scaled_icon(str(_p(el, "tex_arrow", "")), k, el))

func _scaled_icon(path: String, k: float, el: Dictionary) -> Texture2D:
	var key := "%s@%.3f" % [path, k]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var frames: Array = _sprite_frames(path, el).frames
	if frames.is_empty():
		return null
	var tex: Texture2D = frames[0]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	var sz := (Vector2(img.get_size()) * k).round()
	if sz.x >= 1 and sz.y >= 1 and sz != Vector2(img.get_size()):
		img.resize(int(sz.x), int(sz.y), Image.INTERPOLATE_NEAREST if data.get("pixel_art", false) else Image.INTERPOLATE_BILINEAR)
	var out := ImageTexture.create_from_image(img)
	_icon_cache[key] = out
	return out

# ------------------------------------------------------------------ pestañas

func _create_tabs(el: Dictionary) -> Control:
	# Disposición: horizontal (fila), vertical (columna), cuadrícula o libre (cada
	# pestaña en la posición que quieras dentro del elemento).
	var layout := str(_p(el, "tab_layout", "horizontal"))
	var box: Control
	match layout:
		"vertical":
			box = VBoxContainer.new()
		"grid":
			box = GridContainer.new()
			(box as GridContainer).columns = maxi(1, int(_p(el, "tab_columns", 2)))
		"custom":
			box = Control.new()
		_:
			box = HBoxContainer.new()
	if box is BoxContainer:
		box.alignment = {"start": BoxContainer.ALIGNMENT_BEGIN, "end": BoxContainer.ALIGNMENT_END}.get(str(_p(el, "tab_align", "center")), BoxContainer.ALIGNMENT_CENTER)
	var rellenar := bool(_p(el, "tab_fill", true))
	var group := ButtonGroup.new()
	var id := str(el.get("id", ""))
	var items: Array = _p(el, "tabs", [])
	for i in items.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.clip_text = true
		var fill := Control.SIZE_EXPAND_FILL if rellenar else Control.SIZE_SHRINK_CENTER
		b.size_flags_horizontal = fill
		b.size_flags_vertical = fill
		b.set_meta("page", str(items[i].get("page", "")) if items[i] is Dictionary else "")
		_style_tab(b, el)
		var fp := str(_p(el, "font", data.get("font", "")))
		if fp != "" and ResourceLoader.exists(fp):
			b.add_theme_font_override("font", load(fp))
		if not editor_mode:
			b.pressed.connect(func(): select_tab(id, i))
			# por niveles: aceptar / clic en la pestaña = entrar a sus opciones
			b.gui_input.connect(func(e: InputEvent):
				if not _niveles(id):
					return
				var acep := str(data.get("accept_action", "action_z"))
				var acepta := e.is_action_pressed("ui_accept") or (InputMap.has_action(acep) and e.is_action_pressed(acep))
				var clic: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed
				if acepta or clic:
					if acepta:
						_play_sound("press", el)
					select_tab(id, i)
					entrar_pestana.call_deferred(id)
					if acepta:
						b.accept_event())
		box.add_child(b)
	return box

## Coloca y separa las pestañas según la disposición (se llama al cambiar el tamaño).
func _layout_tabs(n: Control, el: Dictionary, r: Rect2) -> void:
	var sep := int(float(_p(el, "tab_spacing", 8)) * layout_scale)
	n.add_theme_constant_override("separation", sep)
	n.add_theme_constant_override("h_separation", sep)
	n.add_theme_constant_override("v_separation", sep)
	var items: Array = _p(el, "tabs", [])
	var bs := n.get_children()
	var tam: Array = _p(el, "tab_size", [220, 70])
	var rellenar := bool(_p(el, "tab_fill", true))
	var custom := str(_p(el, "tab_layout", "horizontal")) == "custom"
	for i in bs.size():
		var b: Button = bs[i]
		var it: Dictionary = items[i] if i < items.size() and items[i] is Dictionary else {}
		if custom:
			# x, y, w, h en % del rectángulo del elemento
			var x := float(it.get("x", 0.0 if items.size() <= 1 else 100.0 * i / items.size()))
			var y := float(it.get("y", 0.0))
			var w := float(it.get("w", 100.0 / maxf(items.size(), 1)))
			var h := float(it.get("h", 100.0))
			b.position = Vector2(r.size.x * x / 100.0, r.size.y * y / 100.0)
			b.size = Vector2(r.size.x * w / 100.0, r.size.y * h / 100.0)
		elif not rellenar:
			b.custom_minimum_size = Vector2(float(tam[0]), float(tam[1])) * layout_scale
		else:
			b.custom_minimum_size = Vector2.ZERO

func _style_tab(b: Button, el: Dictionary) -> void:
	var c := _color(_p(el, "color", "#ffffff"))
	var cs := _color(_p(el, "selected_text_color", _p(el, "color", "#ffffff")))
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, c)
	for k in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, cs)
	var normal: StyleBox
	var hover: StyleBox
	var selected: StyleBox
	var focus: StyleBox
	if _has(el, "tex_normal"):
		normal = _tex_box(el, "tex_normal", "tex_normal")
		hover = _tex_box(el, "tex_hover", "tex_normal")
		selected = _tex_box(el, "tex_pressed", "tex_hover")
		focus = _tex_box(el, "tex_focus", "tex_focus") if _has(el, "tex_focus") else StyleBoxEmpty.new()
	else:
		var bg := _color(_p(el, "bg_color", "#2b3350"))
		normal = _box(el, bg.to_html())
		hover = _box(el, bg.lightened(0.15).to_html())
		selected = _box(el, _p(el, "tab_selected_color", "#3a6df0"))
		var fb := _box(el, "#00000000")
		fb.draw_center = false
		fb.border_color = _color(_p(el, "focus_color", "#ffffff"))
		fb.set_border_width_all(3)
		focus = fb
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", selected)
	b.add_theme_stylebox_override("hover_pressed", selected)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("focus", focus)
	if not editor_mode:
		# con mando/teclado la pestaña en la que estás encima se ve como "encima"
		b.focus_entered.connect(func(): b.add_theme_stylebox_override("normal", hover))
		b.focus_exited.connect(func(): b.add_theme_stylebox_override("normal", normal))

func _init_pages() -> void:
	_pages.clear()
	_page_group.clear()
	var t := tags()
	for el in data.get("elements", []):
		if str(el.get("type", "")) != "tabs" or not UIPlatform.matches(el.get("platforms", []), t):
			continue
		var id := str(el.get("id", ""))
		var items: Array = _p(el, "tabs", [])
		var list := []
		for it in items:
			var pg := str(it.get("page", "")) if it is Dictionary else ""
			if pg != "":
				_page_group[pg] = id
				list.append(pg)
		if list.is_empty():
			continue
		var start: String = page_override.get(id, "")
		if not start in list:
			start = list[clampi(int(_p(el, "value", 0)), 0, list.size() - 1)]
		_pages[id] = start

## true si el elemento no pertenece a una pestaña o su pestaña está activa.
func _page_ok(id: String) -> bool:
	var el := _find(id)
	if str(_p(el, "in_list", "")) != "":
		return true  # una fila se ve si se ve su lista
	var pg := str(_p(el, "page", ""))
	if pg == "" or not _page_group.has(pg):
		return true
	return _pages.get(_page_group[pg], "") == pg

func _should_show(id: String) -> bool:
	return _state[id].wanted and _page_ok(id)

func _sync_tab_buttons(tid: String) -> void:
	var box: Control = nodes.get(tid)
	if box == null:
		return
	for b in box.get_children():
		b.set_pressed_no_signal(b.get_meta("page", "") == _pages.get(tid, ""))

## Página activa de un elemento Pestañas.
func get_page(tabs_id: String) -> String:
	return _pages.get(tabs_id, "")

## Cambia de pestaña por número (0, 1, 2...).
func select_tab(tabs_id: String, index: int, animated: bool = true) -> void:
	var el := _find(tabs_id)
	var items: Array = _p(el, "tabs", [])
	if items.is_empty():
		return
	index = clampi(index, 0, items.size() - 1)
	set_page(str(items[index].get("page", "")), animated)

## Cambia a una página por nombre ("video", "audio"...).
func set_page(page: String, animated: bool = true) -> void:
	if not _page_group.has(page):
		return
	var tid: String = _page_group[page]
	var old: String = _pages.get(tid, "")
	_pages[tid] = page
	page_override[tid] = page
	_sync_tab_buttons(tid)
	if old == page:
		return
	var tel := _find(tid)
	var names := []
	for it in _p(tel, "tabs", []):
		names.append(str(it.get("page", "")) if it is Dictionary else "")
	var forward := names.find(page) >= names.find(old)
	var mode := str(_p(tel, "tab_anim", "slide"))
	var time := float(_p(tel, "tab_anim_time", 0.2))
	var vertical := str(_p(tel, "tab_layout", "horizontal")) == "vertical" or mode == "slide_v"
	var sl_a := "slide_down" if vertical else "slide_right"
	var sl_b := "slide_up" if vertical else "slide_left"
	var animate := animated and not editor_mode and mode != "none" and is_visible_in_tree()
	var focus_lost := false
	var fo := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for el in data.get("elements", []):
		var id := str(el.get("id", ""))
		var n: Control = nodes.get(id)
		if n == null:
			continue
		if _padre_lista.has(id):
			continue
		var pg := str(_p(el, "page", ""))
		if pg == old:
			if fo and (fo == n or n.is_ancestor_of(fo)):
				focus_lost = true
			if animate and n.visible:
				_phase(id, -1, "fade" if mode == "fade" else (sl_a if forward else sl_b), 0.0, time)
			else:
				_state[id].ph = 0
				n.visible = false
		elif pg == page and _state[id].wanted:
			if animate:
				_phase(id, 1, "fade" if mode == "fade" else (sl_b if forward else sl_a), time * 0.4, time)
			else:
				_state[id].ph = 0
				n.visible = true
	_aplicar_niveles()
	if _nivel_tabs == tid and not editor_mode:
		_enfocar_pagina_luego(tid, time * 0.5 if animate else 0.0)
	elif focus_lost:
		for b in nodes[tid].get_children():
			if b.button_pressed:
				b.grab_focus()
	if not editor_mode:
		tab_changed.emit(tid, page)
		var a := str(tel.get("action", ""))
		if a != "":
			action.emit(a, tid, page)
		_handle_behavior(tel, page)

func _tex_box(el: Dictionary, key: String, fallback: String) -> StyleBoxTexture:
	var path := str(_p(el, key, ""))
	if path == "":
		path = str(_p(el, fallback, ""))
	if path == "":
		path = str(_p(el, "tex_normal", ""))
	var sb := StyleBoxTexture.new()
	var m := float(_p(el, "nine_patch_margin", 0))
	var simple := path != "" and not path.ends_with(".tres") and int(_p(el, "hframes", 1)) <= 1 and int(_p(el, "vframes", 1)) <= 1
	# Sin 9-slice, un marco fino se pierde al encoger el sprite: si la imagen
	# tiene un borde de un solo color, lo detectamos y usamos 9-slice solo.
	if m <= 0.0 and simple and bool(_p(el, "auto_nine_patch", true)):
		m = _detectar_marco(path)
	var k := maxi(1, int(_p(el, "nine_patch_scale", 1)))
	sb.texture_margin_left = m * k; sb.texture_margin_right = m * k
	sb.texture_margin_top = m * k; sb.texture_margin_bottom = m * k
	sb.content_margin_left = max(m * k, 8.0); sb.content_margin_right = max(m * k, 8.0)
	if simple and k > 1:
		sb.texture = _escalada(path, k)
	else:
		_bind_sprite(sb, "texture", path, el)
	return sb

static var _marcos := {}
static var _escaladas := {}

## Grosor del marco de un sprite (si sus bordes son de un solo color distinto
## del centro). 0 = no tiene marco.
static func _detectar_marco(path: String) -> float:
	if _marcos.has(path):
		return _marcos[path]
	var res := 0.0
	var tex = load(path) if ResourceLoader.exists(path) else null
	var img: Image = tex.get_image() if tex is Texture2D else null
	if img and not img.is_compressed() and img.get_width() >= 6 and img.get_height() >= 6:
		var w := img.get_width()
		var h := img.get_height()
		var borde := img.get_pixel(0, 0)
		var centro := img.get_pixel(w / 2, h / 2)
		var igual := func(a: Color, b: Color) -> bool: return a.is_equal_approx(b) or (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a)) < 0.04
		var uniforme := true
		for x in w:
			if not igual.call(img.get_pixel(x, 0), borde) or not igual.call(img.get_pixel(x, h - 1), borde):
				uniforme = false
				break
		if uniforme:
			for y in h:
				if not igual.call(img.get_pixel(0, y), borde) or not igual.call(img.get_pixel(w - 1, y), borde):
					uniforme = false
					break
		if uniforme and not igual.call(centro, borde):
			var t := 0
			while t < mini(w, h) / 3 and igual.call(img.get_pixel(w / 2, t), borde) and igual.call(img.get_pixel(t, h / 2), borde):
				t += 1
			res = float(t)
	_marcos[path] = res
	return res

## La imagen agrandada k veces sin suavizar (pixel art con bordes más gruesos).
static func _escalada(path: String, k: int) -> Texture2D:
	var key := "%s@%d" % [path, k]
	if _escaladas.has(key):
		return _escaladas[key]
	var tex = load(path) if ResourceLoader.exists(path) else null
	if not tex is Texture2D:
		return null
	var img: Image = tex.get_image()
	if img == null or img.is_compressed():
		return tex
	img = img.duplicate()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	var out := ImageTexture.create_from_image(img)
	_escaladas[key] = out
	return out

func _box(el: Dictionary, color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = _color(color)
	sb.set_corner_radius_all(int(_p(el, "radius", 8)))
	var bw := int(_p(el, "border_width", 0))
	if bw > 0:
		sb.set_border_width_all(bw)
		sb.border_color = _color(_p(el, "border_color", "#ffffff"))
	sb.content_margin_left = 8; sb.content_margin_right = 8
	return sb

func _disable_input(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.focus_mode = Control.FOCUS_NONE
	for c in n.get_children(true):
		if c is Control:
			_disable_input(c)

# ------------------------------------------------------------------ sprites

## Pone una textura en target.prop. Acepta:
##  - una imagen normal (.png, .webp, .svg...)
##  - una hoja de sprites (imagen + "hframes"/"vframes"/"fps" del elemento)
##  - un SpriteFrames (.tres) — usa "animation" del elemento o "default"
## Si hay varios cuadros, se anima sola.
func _bind_sprite(target: Object, prop: StringName, path, el: Dictionary) -> void:
	var anim := _sprite_frames(str(path), el)
	if anim.frames.is_empty():
		return
	target.set(prop, anim.frames[0])
	if anim.frames.size() > 1:
		_sprites.append({"target": target, "prop": prop, "frames": anim.frames,
			"fps": anim.fps, "loop": anim.loop, "t": 0.0})

func _sprite_frames(path: String, el: Dictionary) -> Dictionary:
	var out := {"frames": [], "fps": 10.0, "loop": true}
	if path == "" or not ResourceLoader.exists(path):
		return out
	var res = load(path)
	if res is SpriteFrames:
		var anim := str(_p(el, "animation", "default"))
		if not res.has_animation(anim):
			var names: PackedStringArray = res.get_animation_names()
			if names.is_empty():
				return out
			anim = names[0]
		for i in res.get_frame_count(anim):
			out.frames.append(res.get_frame_texture(anim, i))
		out.fps = res.get_animation_speed(anim)
		out.loop = res.get_animation_loop(anim)
	elif res is Texture2D:
		var hf := maxi(int(_p(el, "hframes", 1)), 1)
		var vf := maxi(int(_p(el, "vframes", 1)), 1)
		if hf * vf == 1:
			out.frames.append(res)
		else:
			var fs: Vector2 = res.get_size() / Vector2(hf, vf)
			var count := int(_p(el, "frame_count", hf * vf))
			for i in mini(count, hf * vf):
				var at := AtlasTexture.new()
				at.atlas = res
				at.region = Rect2(Vector2(i % hf, i / hf) * fs, fs)
				out.frames.append(at)
		out.fps = float(_p(el, "fps", 10.0))
		out.loop = bool(_p(el, "loop", true))
	return out

# ------------------------------------------------------------------ distribución

## Recalcula posiciones y tamaños. Se llama solo al cambiar el tamaño.
func relayout() -> void:
	var t := tags()
	var ref := _vec(data.get("reference", [1920, 1080]), Vector2(1920, 1080))
	var area := Rect2(Vector2.ZERO, size)
	if data.get("safe_area", true):
		if not editor_mode:
			area = _safe_area()
		elif preview_safe_area.has_area():
			area = preview_safe_area
	layout_area = area
	var s := 1.0
	match str(data.get("scale_mode", "fit")):
		"fit": s = min(area.size.x / ref.x, area.size.y / ref.y)
		"width": s = area.size.x / ref.x
		"height": s = area.size.y / ref.y
		"none": s = 1.0
	var ps: Dictionary = data.get("platform_scale", {})
	for tag in t:
		if ps.has(tag):
			s *= float(ps[tag])
			break
	layout_scale = max(s, 0.01)
	for el in data.get("elements", []):
		var id = el.get("id", "")
		var n: Control = nodes.get(id)
		if n == null:
			continue
		var r := compute_rect(el, t)
		rects[id] = r
		n.position = r.position
		n.size = r.size
		n.pivot_offset = r.size * 0.5
		_base[id].rot = deg_to_rad(float(_p(el, "rotation", 0.0)))
		n.rotation = _base[id].rot
		n.scale = Vector2.ONE
		n.modulate.a = _base[id].alpha
		var fs := int(round(float(_p(el, "font_size", 32)) * layout_scale))
		n.add_theme_font_size_override("font_size", max(fs, 6))
		if n is Button and n.icon:
			n.add_theme_constant_override("icon_max_width", int(r.size.y * 0.7))
		var type := str(el.get("type", ""))
		if type in ["slider", "toggle", "dropdown"]:
			_apply_icons(n, el, type)
		if n is OptionButton:
			n.get_popup().add_theme_font_size_override("font_size", max(fs, 6))
		if type == "tabs":
			_layout_tabs(n, el, r)
			for b in n.get_children():
				b.add_theme_font_size_override("font_size", max(fs, 6))
		if n.has_node("_valor"):
			var vl: Label = n.get_node("_valor")
			vl.add_theme_font_size_override("font_size", max(fs, 6))
			vl.add_theme_color_override("font_color", _color(_p(el, "value_color", _p(el, "color", "#ffffff"))))
			var fnt := str(_p(el, "font", data.get("font", "")))
			if fnt != "" and ResourceLoader.exists(fnt):
				vl.add_theme_font_override("font", load(fnt))
			vl.offset_right = -float(_p(_find(_padre_lista.get(str(id), "")), "row_text_padding", 16)) * layout_scale if _padre_lista.has(id) else -12.0 * layout_scale
	_post_layout()

func _post_layout() -> void:
	for lid in _contenido.keys():
		_layout_lista(lid, false)

## Rectángulo de un elemento con la escala y área actuales.
func compute_rect(el: Dictionary, t: PackedStringArray = PackedStringArray()) -> Rect2:
	if t.is_empty():
		t = tags()
	var anchor := _vec(_p(el, "anchor", [0.5, 0.5]), Vector2(0.5, 0.5))
	var offset := _vec(_p(el, "offset", [0, 0]), Vector2.ZERO)
	var sz := _vec(_p(el, "size", [300, 80]), Vector2(300, 80))
	var mode: Array = _p(el, "size_mode", ["px", "px"])
	var w := sz.x * layout_scale if str(mode[0]) == "px" else sz.x / 100.0 * layout_area.size.x
	var h := sz.y * layout_scale if str(mode[1]) == "px" else sz.y / 100.0 * layout_area.size.y
	var px := Vector2(w, h)
	var pos := layout_area.position + anchor * layout_area.size + offset * layout_scale - anchor * px
	return Rect2(pos, px)

func _safe_area() -> Rect2:
	var full := Rect2(Vector2.ZERO, size)
	if not (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		return full
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0 or win.y <= 0:
		return full
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var k := get_viewport_rect().size / win
	var r := Rect2(safe.position * k - global_position, safe.size * k)
	return full.intersection(r) if full.intersects(r) else full

# ------------------------------------------------------------------ animación por cuadro

func _process(delta: float) -> void:
	_time += delta
	# Sprites animados (también en el editor)
	for s in _sprites:
		if not is_instance_valid(s.target):
			continue
		s.t += delta
		var count: int = s.frames.size()
		var idx := int(s.t * s.fps)
		idx = idx % count if s.loop else mini(idx, count - 1)
		s.target.set(s.prop, s.frames[idx])
	if editor_mode and not _anim_preview:
		return
	if not _bg_move.is_empty() and _bg:
		_bg_move.t += delta
		var bp := clampf(_bg_move.t / _bg_move.dur, 0.0, 1.0)
		var margin := 40.0 * layout_scale
		var span := size + Vector2(margin, margin)
		_bg.position = _bg_move.from.lerp(_bg_move.to, ease(bp, -2.4)) * span
		if bp >= 1.0:
			if not _bg_move.showing:
				_bg.visible = false
			_bg.position = Vector2.ZERO
			_bg_move = {}
	for el in data.get("elements", []):
		var id: String = el.get("id", "")
		var n: Control = nodes.get(id)
		if n == null or not rects.has(id):
			continue
		var st: Dictionary = _state[id]
		var base: Rect2 = rects[id]
		var off := Vector2.ZERO
		var sc := 1.0
		var rot: float = _base[id].rot
		var alpha: float = _base[id].alpha

		# Entrada / salida / transición
		if st.ph != 0:
			st.t += delta
			var p := clampf(st.t / st.dur, 0.0, 1.0)
			# v: cuánto está "fuera" (1 = fuera del todo, 0 = en su sitio)
			var v := pow(1.0 - p, 3.0) if st.ph == 1 else p * p * p
			if str(st.kind).begins_with("screen_"):
				# Transiciones: misma curva al entrar y al salir, para que un
				# menú "empuje" al otro.
				var e := ease(p, -2.4)
				v = 1.0 - e if st.ph == 1 else e
			var a := _away(str(st.kind), v, p, st.ph == 1, base)
			off += a[0]
			sc *= a[1]
			rot += a[2]
			alpha *= a[3]
			if st.t >= st.dur:
				if st.ph == -1:
					n.visible = false
				st.ph = 0

		# Al pasar el ratón o enfocar
		var hover_kind := str(_p(el, "anim_hover", "none"))
		var target := 1.0
		if st.hover:
			match hover_kind:
				"grow": target = 1.08
				"shrink": target = 0.94
		st.hs = lerpf(st.hs, target, clampf(delta * 14.0, 0.0, 1.0))
		sc *= st.hs
		if st.hover:
			match hover_kind:
				"shake": off.x += sin(_time * 45.0) * 3.0 * layout_scale
				"lift": off.y -= 6.0 * layout_scale
				"wiggle": rot += sin(_time * 18.0) * 0.06
		var bright := 1.25 if st.hover and hover_kind == "bright" else 1.0

		# Al pulsar
		if st.press >= 0.0:
			st.press += delta
			var pp: float = st.press / 0.18
			if pp >= 1.0:
				st.press = -1.0
			else:
				match str(_p(el, "anim_press", "punch")):
					"punch": sc *= 1.0 - 0.1 * sin(PI * pp)
					"squash": sc *= 1.0 + 0.08 * sin(PI * pp)

		# En reposo (bucle)
		var speed := float(_p(el, "anim_idle_speed", 1.0))
		match str(_p(el, "anim_idle", "none")):
			"pulse": sc *= 1.0 + 0.04 * sin(_time * 3.0 * speed)
			"float": off.y += sin(_time * 2.0 * speed) * 8.0 * layout_scale
			"sway": rot += sin(_time * 1.5 * speed) * 0.05
			"spin": rot += _time * speed
			"blink": alpha *= 0.55 + 0.45 * absf(cos(_time * 2.0 * speed))

		var origen := Vector2.ZERO
		if _padre_lista.has(id) and rects.has(_padre_lista[id]):
			origen = rects[_padre_lista[id]].position
		n.position = base.position - origen + off
		n.scale = Vector2(sc, sc)
		n.rotation = rot
		n.modulate = Color(bright, bright, bright, alpha)

	if _phase_done.is_valid() and not _any_phase():
		_finish_phases()

## Desplazamiento, escala, giro y opacidad de un elemento que está "v" fuera.
func _away(kind: String, v: float, p: float, entering: bool, base: Rect2) -> Array:
	var off := Vector2.ZERO
	var sc := 1.0
	var rot := 0.0
	var alpha := 1.0 - v
	var unit := 60.0 * layout_scale
	var margin := 40.0 * layout_scale
	match kind:
		"slide_up": off.y = v * unit * 2
		"slide_down": off.y = -v * unit * 2
		"slide_left": off.x = v * unit * 3
		"slide_right": off.x = -v * unit * 3
		"pop":
			sc = lerpf(0.4, 1.0, _back_out(p)) if entering else 1.0 - 0.6 * v
		"shrink": sc = 1.0 - 0.7 * v
		"zoom": sc = 1.0 + 0.6 * v
		"spin": rot = v * PI
		# Todo el menú se mueve la misma distancia (un ancho/alto de pantalla)
		# para que viaje como un bloque y no se desarme.
		"screen_left":
			off.x = -(size.x + margin) * v
			alpha = 1.0
		"screen_right":
			off.x = (size.x + margin) * v
			alpha = 1.0
		"screen_up":
			off.y = -(size.y + margin) * v
			alpha = 1.0
		"screen_down":
			off.y = (size.y + margin) * v
			alpha = 1.0
	return [off, sc, rot, alpha]

static func _back_out(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)

# ------------------------------------------------------------------ sonido e interacción

func _connect_feedback(n: Control, el: Dictionary, id: String) -> void:
	var type := str(el.get("type", ""))
	if type == "tabs":
		for b in n.get_children():
			b.mouse_entered.connect(func(): _play_sound("hover", el))
			b.focus_entered.connect(func(): _play_sound("hover", el))
			b.pressed.connect(func(): _play_sound("press", el))
		return
	if not type in INTERACTIVE:
		return
	var on_hover := func(v: bool):
		if not _state.has(id):
			return
		if v and not _state[id].hover:
			_play_sound("hover", el)
		_state[id].hover = v
	n.mouse_entered.connect(on_hover.bind(true))
	n.mouse_exited.connect(func(): if not n.has_focus(): on_hover.call(false))
	n.focus_entered.connect(on_hover.bind(true))
	n.focus_exited.connect(on_hover.bind(false))
	if n is BaseButton:
		n.button_down.connect(func():
			if _state.has(id): _state[id].press = 0.0)
		n.pressed.connect(func(): _play_sound("toggle" if type == "toggle" else "press", el))
	if n is Range:
		n.value_changed.connect(func(_v):
			if _time - _last_slider_sound > 0.07:
				_last_slider_sound = _time
				_play_sound("slider", el))

## Reproduce un sonido del menú: hover, press, back, toggle, slider, open, close.
## El elemento puede sobrescribirlo con "sound_<evento>" ("-" = silencio).
func _play_sound(event: String, el: Dictionary = {}) -> void:
	if not sounds_enabled or editor_mode or (_quiet and event == "hover"):
		return
	var path := ""
	if el.has("sound_" + event):
		path = str(el["sound_" + event])
	else:
		path = str(data.get("sounds", {}).get(event, ""))
	if path == "" or path == "-":
		return
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	var stream: AudioStream = _streams[path]
	if stream == null:
		return
	if _players.is_empty():
		var bus := str(data.get("sound_bus", "Master"))
		if AudioServer.get_bus_index(bus) < 0:
			bus = "Master"
		for i in 4:
			var p := AudioStreamPlayer.new()
			p.bus = bus
			add_child(p)
			_players.append(p)
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.volume_db = float(data.get("sound_volume_db", 0.0))
	player.play()

# ------------------------------------------------------------------ textos

func _on_language_changed(_code: String) -> void:
	_refresh_all_texts()

func _refresh_all_texts() -> void:
	for el in data.get("elements", []):
		var n = nodes.get(el.get("id", ""))
		if n:
			_apply_text(n, el)

func _apply_text(n: Control, el: Dictionary) -> void:
	if n == null:
		return
	var key := str(_p(el, "text", "", tags()))
	var text := UIStrings.t(key)
	if n is Label or n is Button:
		n.text = text
	elif n is LineEdit:
		n.placeholder_text = text
	if el.get("type") == "tabs":
		var items: Array = _p(el, "tabs", [])
		var bs := n.get_children()
		for i in min(items.size(), bs.size()):
			bs[i].text = UIStrings.t(str(items[i].get("text", "")) if items[i] is Dictionary else str(items[i]))
	if n is OptionButton:
		var opts: Array = _p(el, "options", [])
		for i in min(opts.size(), n.item_count):
			n.set_item_text(i, UIStrings.t(str(opts[i])))
	var tip := str(_p(el, "tooltip", ""))
	n.tooltip_text = UIStrings.t(tip) if tip != "" else ""

# ------------------------------------------------------------------ entrada

## Enfoca el elemento con "Foco inicial" (o el primero). Útil al volver a mostrar un menú.
func focus_default() -> void:
	if editor_mode or not is_inside_tree():
		return
	if UIPlatform.uses_touch() and not UIPlatform.is_console() and not "desktop" in tags():
		return
	var first: Control = null
	var chosen: Control = null
	_aplicar_niveles()
	var tid_niv := _tabs_por_niveles()
	if tid_niv != "" and _nivel_tabs == "":
		var tb := _boton_pestana(tid_niv)
		if tb:
			_quiet = true
			tb.grab_focus()
			_quiet = false
			return
	for el in data.get("elements", []):
		var n: Control = nodes.get(el.get("id", ""))
		if n == null or not n.visible or n.focus_mode != Control.FOCUS_ALL:
			continue
		if el.get("default_focus", false):
			chosen = n
			break
		if first == null:
			first = n
	if chosen == null:
		chosen = first
	if chosen:
		_quiet = true # sin sonido de "hover" por el foco automático
		chosen.grab_focus()
		_quiet = false

func _unhandled_input(event: InputEvent) -> void:
	if editor_mode or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		for lid in _contenido:
			var ln: Control = nodes.get(lid)
			if ln and ln.is_visible_in_tree() and ln.get_global_rect().has_point(event.global_position):
				var lel := _find(lid)
				var paso := (float(_p(lel, "row_height", 70)) + float(_p(lel, "row_spacing", 4))) * layout_scale
				_desplazar(lid, _scroll.get(lid, 0.0) + (paso if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -paso))
				get_viewport().set_input_as_handled()
				return
	# action_z (o la que elijas) también pulsa botones, como ui_accept
	var acep := str(data.get("accept_action", "action_z"))
	if InputMap.has_action(acep) and event.is_action_pressed(acep) and not event.is_action("ui_accept"):
		var fo := get_viewport().gui_get_focus_owner()
		if fo and is_ancestor_of(fo):
			if fo is OptionButton:
				fo.show_popup()
			elif fo is BaseButton:
				if fo.toggle_mode and not fo.button_group:
					fo.button_pressed = not fo.button_pressed
				else:
					fo.pressed.emit()
			get_viewport().set_input_as_handled()
			return
	# dentro de las opciones de una pestaña: solo se sale con su botón de volver
	if _nivel_tabs != "" and nodes.has(_nivel_tabs) and nodes[_nivel_tabs].is_visible_in_tree():
		var tel0 := _find(_nivel_tabs)
		var salir_con := str(_p(tel0, "tab_back_action", "action_x"))
		if not InputMap.has_action(salir_con):
			salir_con = "ui_cancel"
		if event.is_action_pressed(salir_con):
			_play_sound("back", tel0)
			salir_pestana()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()  # no se sale del menú desde dentro
			return
	var step := 0
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER: step = 1
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q: step = -1
		elif event.physical_keycode == KEY_E: step = 1
	if step != 0:
		for tid in _pages:
			var tel := _find(tid)
			if not _p(tel, "switch_keys", true) or not nodes[tid].is_visible_in_tree():
				continue
			var items: Array = _p(tel, "tabs", [])
			var idx := -1
			for i in items.size():
				if str(items[i].get("page", "")) == _pages[tid]:
					idx = i
			var next := clampi(idx + step, 0, items.size() - 1)
			if next != idx:
				_play_sound("press", tel)
				select_tab(tid, next)
				if _niveles(tid) and _nivel_tabs != tid:
					var b := _boton_pestana(tid)
					if b:
						b.grab_focus()
			get_viewport().set_input_as_handled()
			return
	if not back_action:
		return
	if event.is_action_pressed("ui_cancel"):
		_play_sound("back")
		get_viewport().set_input_as_handled()
		if not nav_root().go_back():
			action.emit("back", "", null)

func _emit(el: Dictionary, value) -> void:
	var a := str(el.get("action", ""))
	if _behavior(el) == "action" and a == "back" and nav_root().go_back():
		return # volvió al menú anterior; no hace falta avisar
	if a != "":
		action.emit(a, str(el.get("id", "")), value)
	_handle_behavior(el, value)

## Qué hace el elemento al usarse (lo eliges en el editor, en "Al usarlo").
##   action: solo avisa a tu código con la señal action
##   call:   llama a una función de un nodo o autoload
##   menu:   va a otro menú con transición
##   scene:  cambia de escena
##   back:   vuelve al menú anterior
##   url:    abre una página web
##   quit:   sale del juego
func _behavior(el: Dictionary) -> String:
	var b := str(_p(el, "on_press", ""))
	if b == "":
		b = "menu" if str(_p(el, "goto", "")) != "" else "action"
	return b

func _handle_behavior(el: Dictionary, value) -> void:
	match _behavior(el):
		"menu":
			var target := str(_p(el, "goto", ""))
			if target != "":
				go_to(target, str(_p(el, "transition", "left")))
		"back":
			if not nav_root().go_back():
				action.emit("back", str(el.get("id", "")), value)
		"call":
			_call_function(el, value)
		"scene":
			var path := str(_p(el, "scene_path", ""))
			if path == "":
				return
			set_interactive(false)
			if _p(el, "scene_fade", true) and _has_intro_anims():
				await hide_animated()
			cambiar_escena(path, str(_p(el, "scene_mode", "auto")), int(_p(el, "scene_corruption", 0)))
		"url":
			var u := str(_p(el, "url", ""))
			if u != "":
				OS.shell_open(u)
		"quit":
			get_tree().quit()

## Cambia de escena. modo:
##   auto:       usa SceneTransition.change_scene (con fundido) si existe; si no,
##               GameManager.cambiar_escena_en_viewport; si no, el cambio normal.
##   transicion: SceneTransition.change_scene(ruta, corrupcion)
##   viewport:   GameManager.cambiar_escena_en_viewport(ruta) (sin fundido)
##   normal:     get_tree().change_scene_to_file(ruta) (reemplaza TODO)
func cambiar_escena(path: String, modo: String = "auto", corrupcion: int = 0) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	var gm := get_node_or_null("/root/GameManager")
	var usa_st := st != null and st.has_method("change_scene")
	var usa_gm := gm != null and gm.has_method("cambiar_escena_en_viewport") and gm.get("viewport_juego") != null
	if (modo == "auto" or modo == "transicion") and usa_st:
		st.change_scene(path, corrupcion)
	elif (modo == "auto" or modo == "viewport") and usa_gm:
		gm.cambiar_escena_en_viewport(path)
	else:
		get_tree().change_scene_to_file(path)

## Llama a call_method en el nodo call_node. Si la función tiene parámetros
## recibe (valor) o (valor, id_del_elemento).
func _call_function(el: Dictionary, value) -> void:
	var path := str(_p(el, "call_node", ""))
	var method := str(_p(el, "call_method", ""))
	var target := resolve_node(path)
	if target == null:
		push_warning("UIMenu: no encontré el nodo \"%s\" para el elemento %s" % [path, el.get("id", "")])
		return
	if method == "" or not target.has_method(method):
		push_warning("UIMenu: %s no tiene la función \"%s\"" % [target.name, method])
		return
	var argc := 0
	for m in target.get_method_list():
		if m.name == method:
			argc = m.args.size()
	var args := []
	if argc >= 1:
		args.append(value)
	if argc >= 2:
		args.append(str(el.get("id", "")))
	target.callv(method, args)

## Busca un nodo por nombre de autoload ("GameManager"), por ruta desde la
## escena actual ("Jugador", "UI/Pausa"), relativa al menú ("..") o absoluta
## ("/root/Main"). Vacío = la escena actual.
func resolve_node(path: String) -> Node:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if path == "":
		return tree.current_scene if tree.current_scene else owner
	if path.begins_with("/"):
		return get_node_or_null(path)
	var n := tree.root.get_node_or_null(path)
	if n == null and tree.current_scene:
		n = tree.current_scene.get_node_or_null(path)
	if n == null and owner:
		n = owner.get_node_or_null(path)
	if n == null:
		n = get_node_or_null(path)
	return n

# ------------------------------------------------------------------ utilidades

## Lee una propiedad aplicando las variaciones por plataforma ("overrides").
func _p(el: Dictionary, key: String, def = null, t: PackedStringArray = PackedStringArray()):
	return get_prop(el, key, def, t if not t.is_empty() else tags())

static func get_prop(el: Dictionary, key: String, def, t: PackedStringArray):
	var src := prop_source(el, key, t)
	if src != "":
		return el.overrides[src][key]
	return el.get(key, def)

## Qué variación aporta el valor de una propiedad ("" = el valor base).
## Primero la plataforma concreta (android), luego el grupo (mobile).
static func prop_source(el: Dictionary, key: String, t: PackedStringArray) -> String:
	var ov: Dictionary = el.get("overrides", {})
	if ov.is_empty():
		return ""
	for tag in t:
		if ov.has(tag) and ov[tag].has(key) and not tag in UIPlatform.GROUPS:
			return tag
	for tag in t:
		if ov.has(tag) and ov[tag].has(key):
			return tag
	return ""

func _find(id: String) -> Dictionary:
	for el in data.get("elements", []):
		if el.get("id", "") == id:
			return el
	return {}

static func _vec(v, def: Vector2) -> Vector2:
	if v is Array and v.size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	if v is Vector2:
		return v
	return def

static func _color(v, alpha_mul: float = 1.0) -> Color:
	var c := Color.from_string(str(v), Color.WHITE)
	c.a *= alpha_mul
	return c

static func _halign(v) -> HorizontalAlignment:
	match str(v):
		"left": return HORIZONTAL_ALIGNMENT_LEFT
		"right": return HORIZONTAL_ALIGNMENT_RIGHT
	return HORIZONTAL_ALIGNMENT_CENTER

func _read(path: String) -> String:
	if ResourceLoader.exists("res://addons/gpak/gpak.gd"):
		return load("res://addons/gpak/gpak.gd").read_text(path)
	return FileAccess.get_file_as_string(path)

# ------------------------------------------------------------------ pestañas por niveles (mando / teclado)
# Nivel 1: te mueves por las pestañas (sale un cuadro en la que estás encima).
# Al pulsarla entras a sus opciones (nivel 2) y solo puedes moverte por ellas
# hasta pulsar el botón de volver (action_x), que te devuelve a las pestañas.

var _nivel_tabs := ""

func _niveles(tid: String) -> bool:
	return bool(_p(_find(tid), "tab_levels", true))

## El elemento Pestañas visible que usa navegación por niveles ("" si ninguno).
func _tabs_por_niveles() -> String:
	for tid in _pages:
		if _niveles(tid) and nodes.has(tid) and nodes[tid].visible:
			return tid
	return ""

func _boton_pestana(tid: String) -> Button:
	var box: Control = nodes.get(tid)
	if box == null:
		return null
	for b in box.get_children():
		if b is Button and b.button_pressed:
			return b
	return box.get_child(0) if box.get_child_count() > 0 else null

## Elementos navegables con mando/teclado según el nivel (los demás solo con ratón).
func _aplicar_niveles() -> void:
	if editor_mode:
		return
	var tid := _tabs_por_niveles()
	if tid == "":
		return
	var dentro := _nivel_tabs == tid
	var pagina: String = _pages.get(tid, "")
	for el in data.get("elements", []):
		var id := str(el.get("id", ""))
		var n: Control = nodes.get(id)
		var type := str(el.get("type", ""))
		if n == null or not type in INTERACTIVE:
			continue
		var pg := _pagina_de(el)
		var navegable: bool
		if type == "tabs" and id == tid:
			navegable = not dentro
		elif pg != "" and pg == pagina:
			navegable = dentro
		else:
			navegable = not dentro
		var targets: Array = n.get_children() if type == "tabs" else [n]
		for c in targets:
			if c is Control and c.focus_mode != Control.FOCUS_NONE:
				c.focus_mode = Control.FOCUS_ALL if navegable else Control.FOCUS_CLICK

## Entra a las opciones de la pestaña seleccionada.
func entrar_pestana(tid: String) -> void:
	if editor_mode or not _pages.has(tid):
		return
	if _primero_de_pagina(tid) == null:
		return  # la pestaña no tiene nada que tocar: nos quedamos en la barra
	_nivel_tabs = tid
	_aplicar_niveles()
	var tel := _find(tid)
	var mode := str(_p(tel, "tab_anim", "slide"))
	_enfocar_pagina_luego(tid, 0.0 if mode == "none" else float(_p(tel, "tab_anim_time", 0.2)) * 0.5)

## Vuelve a la barra de pestañas.
func salir_pestana() -> void:
	var tid := _nivel_tabs
	_nivel_tabs = ""
	_aplicar_niveles()
	var b := _boton_pestana(tid)
	if b:
		b.grab_focus()

func esta_dentro_de_pestana() -> bool:
	return _nivel_tabs != ""

func _primero_de_pagina(tid: String) -> Control:
	var pagina: String = _pages.get(tid, "")
	var mejor: Control = null
	var mejor_r := Rect2()
	for el in data.get("elements", []):
		var n: Control = nodes.get(str(el.get("id", "")))
		if n == null or _pagina_de(el) != pagina or not str(el.get("type", "")) in INTERACTIVE or n.focus_mode == Control.FOCUS_NONE or not n.visible:
			continue
		if el.get("default_focus", false):
			return n
		var r: Rect2 = rects.get(str(el.get("id", "")), Rect2(n.position, n.size))
		if mejor == null or r.position.y < mejor_r.position.y - 4 or (absf(r.position.y - mejor_r.position.y) <= 4 and r.position.x < mejor_r.position.x):
			mejor = n
			mejor_r = r
	return mejor

func _enfocar_pagina_luego(tid: String, espera: float) -> void:
	if espera > 0.0:
		await get_tree().create_timer(espera, true, false, true).timeout
	else:
		await get_tree().process_frame
	if _nivel_tabs != tid:
		return
	var n := _primero_de_pagina(tid)
	if n:
		if not n.visible:
			await get_tree().process_frame
		n.grab_focus()

# ------------------------------------------------------------------ listas con scroll

func _create_list(el: Dictionary) -> Control:
	var lc := Control.new()
	lc.clip_contents = true
	lc.mouse_filter = Control.MOUSE_FILTER_PASS
	var fondo: Control
	if _has(el, "texture"):
		var np := NinePatchRect.new()
		var m := int(_p(el, "nine_patch_margin", 0))
		np.patch_margin_left = m; np.patch_margin_right = m; np.patch_margin_top = m; np.patch_margin_bottom = m
		_bind_sprite(np, "texture", _p(el, "texture", ""), el)
		fondo = np
	else:
		var pn := Panel.new()
		pn.add_theme_stylebox_override("panel", _box(el, _p(el, "bg_color", "#262626")))
		fondo = pn
	fondo.name = "_fondo"
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lc.add_child(fondo)
	var res: Control
	if _has(el, "tex_highlight"):
		var nh := NinePatchRect.new()
		var mh := int(_p(el, "highlight_margin", 0))
		nh.patch_margin_left = mh; nh.patch_margin_right = mh; nh.patch_margin_top = mh; nh.patch_margin_bottom = mh
		_bind_sprite(nh, "texture", _p(el, "tex_highlight", ""), el)
		res = nh
	else:
		var cr := ColorRect.new()
		cr.color = _color(_p(el, "highlight_color", "#e01e00"))
		res = cr
	res.name = "_resalte"
	res.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res.modulate.a = 1.0 if editor_mode else float(_p(el, "highlight_idle_alpha", 0.0))
	lc.add_child(res)
	var barra := ColorRect.new()
	barra.name = "_barra"
	barra.color = _color(_p(el, "scrollbar_color", "#ffffff66"))
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.visible = false
	lc.add_child(barra)
	_contenido[str(el.get("id", ""))] = 0.0
	return lc

## Mete las filas (elementos con "Dentro de la lista") dentro de su lista.
func _montar_listas() -> void:
	_padre_lista.clear()
	for el in data.get("elements", []):
		var lid := str(_p(el, "in_list", ""))
		var id := str(el.get("id", ""))
		if lid == "" or not nodes.has(lid) or not nodes.has(id) or lid == id:
			continue
		var n: Control = nodes[id]
		var lista: Control = nodes[lid]
		remove_child(n)
		lista.add_child(n)
		lista.move_child(lista.get_node("_barra"), -1)
		_padre_lista[id] = lid
		_estilo_fila(n, el)
		if not editor_mode:
			n.focus_entered.connect(_al_enfocar_fila.bind(lid, id))
			n.focus_exited.connect(_al_desenfocar_fila.bind(lid))
			n.mouse_entered.connect(func(): _resaltar(lid, id, true))

## Filas sin fondo propio: transparentes y con el texto a la izquierda (como un menú de opciones).
func _estilo_fila(n: Control, el: Dictionary) -> void:
	if not n is Button or _has(el, "tex_normal") or str(_p(el, "bg_color", "")) != "":
		return
	var pad := float(_p(_find(_padre_lista.get(str(el.get("id", "")), "")), "row_text_padding", 16))
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = pad
		e.content_margin_right = pad
		n.add_theme_stylebox_override(k, e)
	(n as Button).alignment = HORIZONTAL_ALIGNMENT_LEFT
	var c := _color(_p(el, "color", "#ffffff"))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		n.add_theme_color_override(k, c)

func _layout_lista(lid: String, animar: bool) -> void:
	var lista: Control = nodes.get(lid)
	if lista == null or not rects.has(lid):
		return
	var lel := _find(lid)
	var lr: Rect2 = rects[lid]
	var pad := float(_p(lel, "list_padding", 8)) * layout_scale
	var alto := float(_p(lel, "row_height", 70)) * layout_scale
	var gap := float(_p(lel, "row_spacing", 4)) * layout_scale
	var bw := float(_p(lel, "scrollbar_width", 6)) * layout_scale if bool(_p(lel, "scrollbar", true)) else 0.0
	var y := pad
	var filas := []
	for el in data.get("elements", []):
		var id := str(el.get("id", ""))
		if _padre_lista.get(id, "") != lid:
			continue
		var n: Control = nodes[id]
		if not _state[id].wanted:
			n.visible = false
			continue
		n.visible = true
		filas.append([id, y])
		y += alto + gap
	var total := y - gap + pad if not filas.is_empty() else 0.0
	_contenido[lid] = total
	var vista := lr.size.y
	var maxs := maxf(0.0, total - vista)
	_scroll[lid] = clampf(_scroll.get(lid, 0.0), 0.0, maxs)
	var sc: float = _scroll[lid]
	var ancho := lr.size.x - pad * 2.0 - (bw + pad * 0.5 if maxs > 0.0 else 0.0)
	for f in filas:
		var r := Rect2(lr.position + Vector2(pad, f[1] - sc), Vector2(ancho, alto))
		rects[f[0]] = r
		var n: Control = nodes[f[0]]
		n.size = r.size
		n.pivot_offset = r.size * 0.5
		n.position = r.position - lr.position
	var barra: ColorRect = lista.get_node("_barra")
	barra.visible = maxs > 0.0 and bw > 0.0
	if barra.visible:
		var bh := maxf(vista * vista / total, 20.0 * layout_scale)
		barra.size = Vector2(bw, bh)
		barra.position = Vector2(lr.size.x - bw - pad * 0.5, (vista - bh) * (sc / maxs))
	var activa: String = _fila_activa.get(lid, "")
	if activa == "" and editor_mode and not filas.is_empty():
		activa = filas[0][0]
	if activa != "" and rects.has(activa):
		_resaltar(lid, activa, animar)

func _resaltar(lid: String, id: String, animar: bool) -> void:
	var lista: Control = nodes.get(lid)
	if lista == null or not rects.has(id) or not rects.has(lid):
		return
	_fila_activa[lid] = id
	var res: Control = lista.get_node("_resalte")
	var r: Rect2 = rects[id]
	var lel := _find(lid)
	var ext := float(_p(lel, "highlight_full_width", 1)) > 0.5
	var pos: Vector2 = r.position - rects[lid].position
	var tam := r.size
	if ext:
		pos.x = 0.0
		tam.x = rects[lid].size.x
	var dur := float(_p(lel, "highlight_time", 0.12))
	if _tw_resalte.has(lid) and _tw_resalte[lid]:
		_tw_resalte[lid].kill()
	if animar and dur > 0.0 and res.size.x > 0.0 and not editor_mode:
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_ignore_time_scale(true)
		tw.tween_property(res, "position", pos, dur)
		tw.tween_property(res, "size", tam, dur)
		_tw_resalte[lid] = tw
	else:
		res.position = pos
		res.size = tam

func _al_enfocar_fila(lid: String, id: String) -> void:
	var lista: Control = nodes.get(lid)
	if lista == null:
		return
	# que la fila enfocada se vea entera (scroll automático)
	var lel := _find(lid)
	var pad := float(_p(lel, "list_padding", 8)) * layout_scale
	var r: Rect2 = rects[id]
	var lr: Rect2 = rects[lid]
	var arriba := r.position.y - lr.position.y
	var abajo := arriba + r.size.y
	var sc: float = _scroll.get(lid, 0.0)
	if arriba < pad:
		_desplazar(lid, sc - (pad - arriba))
	elif abajo > lr.size.y - pad:
		_desplazar(lid, sc + (abajo - (lr.size.y - pad)))
	_resaltar(lid, id, true)
	var res: Control = lista.get_node("_resalte")
	create_tween().set_ignore_time_scale(true).tween_property(res, "modulate:a", 1.0, 0.08)

func _al_desenfocar_fila(lid: String) -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var fo := get_viewport().gui_get_focus_owner()
	if fo and _padre_lista.get(str(fo.name), "") == lid:
		return
	for id in _padre_lista:
		if _padre_lista[id] == lid and nodes.get(id) == fo:
			return
	var lista: Control = nodes.get(lid)
	if lista:
		var a := float(_p(_find(lid), "highlight_idle_alpha", 0.0))
		create_tween().set_ignore_time_scale(true).tween_property(lista.get_node("_resalte"), "modulate:a", a, 0.12)

## Desplaza la lista (px), con animación suave.
func _desplazar(lid: String, valor: float) -> void:
	var lr: Rect2 = rects.get(lid, Rect2())
	var maxs := maxf(0.0, float(_contenido.get(lid, 0.0)) - lr.size.y)
	valor = clampf(valor, 0.0, maxs)
	if _tw_scroll.has(lid) and _tw_scroll[lid]:
		_tw_scroll[lid].kill()
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_ignore_time_scale(true)
	tw.tween_method(func(v):
		_scroll[lid] = v
		_layout_lista(lid, false), float(_scroll.get(lid, 0.0)), valor, 0.15)
	_tw_scroll[lid] = tw

## Pagina (pestaña) de un elemento; las filas usan la de su lista.
func _pagina_de(el: Dictionary) -> String:
	var lid := str(_p(el, "in_list", ""))
	if lid != "":
		return str(_p(_find(lid), "page", ""))
	return str(_p(el, "page", ""))

# ------------------------------------------------------------------ selector y toggle con texto

func _valor_label(b: Button) -> void:
	var l := Label.new()
	l.name = "_valor"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(l)

func _texto_toggle(b: Button, el: Dictionary) -> void:
	var l: Label = b.get_node("_valor")
	l.text = UIStrings.t(str(_p(el, "on_text", "ON"))) if b.button_pressed else UIStrings.t(str(_p(el, "off_text", "OFF")))

func _texto_selector(b: Button, el: Dictionary) -> void:
	var ops: Array = _p(el, "options", [])
	var l: Label = b.get_node("_valor")
	if ops.is_empty():
		l.text = ""
		return
	var i := int(b.get_meta("valor", 0))
	var t := UIStrings.t(str(ops[clampi(i, 0, ops.size() - 1)]))
	l.text = "%s %s %s" % [str(_p(el, "arrow_left", "<")), t, str(_p(el, "arrow_right", ">"))]

func _mover_selector(b: Button, el: Dictionary, paso: int) -> void:
	var ops: Array = _p(el, "options", [])
	if ops.is_empty():
		return
	var i := int(b.get_meta("valor", 0)) + paso
	if bool(_p(el, "wrap", true)):
		i = wrapi(i, 0, ops.size())
	else:
		i = clampi(i, 0, ops.size() - 1)
	if i == int(b.get_meta("valor", 0)):
		return
	b.set_meta("valor", i)
	_texto_selector(b, el)
	_play_sound("toggle", el)
	_emit(el, i)

## Valor actual de un selector (número de opción).
func get_selector_value(id: String) -> int:
	var n: Node = nodes.get(id)
	return int(n.get_meta("valor", 0)) if n else 0
