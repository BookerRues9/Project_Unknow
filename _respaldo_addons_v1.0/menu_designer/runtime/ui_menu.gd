@tool
class_name UIMenu
extends Control
## Muestra un menú diseñado con el Editor de Menús (archivo .json).
##
##   var menu := UIMenu.open("res://menus/principal.json", self)
##   menu.action.connect(func(accion, id, valor):
##       match accion:
##           "jugar": get_tree().change_scene_to_file("res://scenes/nivel.tscn")
##           "salir": get_tree().quit()
##           "volumen": AudioServer.set_bus_volume_db(0, linear_to_db(valor)))
##
## El menú se adapta solo a cualquier resolución y relación de aspecto, respeta
## la zona segura (notch) en móviles y oculta los elementos que no son de la
## plataforma actual.

## Se emite cuando el jugador usa un elemento que tiene "acción".
## valor: null en botones, bool en interruptores, float en barras,
## int en listas desplegables, String en campos de texto.
signal action(action_name: String, element_id: String, value: Variant)

const TYPES := ["panel", "label", "button", "image", "slider", "toggle", "dropdown", "input"]

@export_file("*.json") var menu_file := "":
	set(v):
		menu_file = v
		if is_inside_tree() and v != "":
			load_menu(v)

## Enfoca un elemento al abrir el menú (para mando/teclado). En pantallas
## táctiles no se enfoca nada para no mostrar el recuadro de foco.
@export var auto_focus := true
## Emitir action("back") al pulsar ui_cancel (Esc / botón B).
@export var back_action := true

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

static func open(path: String, parent: Node) -> UIMenu:
	var m := UIMenu.new()
	m.name = path.get_file().get_basename()
	parent.add_child(m)
	m.load_menu(path)
	return m

func _ready() -> void:
	if not editor_mode:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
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

func set_element_visible(id: String, v: bool) -> void:
	var n: Control = nodes.get(id)
	if n:
		n.visible = v

func tags() -> PackedStringArray:
	return preview_tags if editor_mode and not preview_tags.is_empty() else UIPlatform.current_tags()

# ------------------------------------------------------------------ construcción

func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	nodes.clear()
	rects.clear()
	if data.has("theme") and str(data.theme) != "" and ResourceLoader.exists(data.theme):
		theme = load(data.theme)
	var bg := str(data.get("background", ""))
	if bg != "":
		var cr := ColorRect.new()
		cr.name = "_background"
		cr.color = Color.from_string(bg, Color.BLACK)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(cr)
	var t := tags()
	for el in data.get("elements", []):
		if not UIPlatform.matches(el.get("platforms", []), t):
			continue
		var n := _create(el, t)
		if n == null:
			continue
		n.name = str(el.get("id", "elemento")).validate_node_name()
		add_child(n)
		nodes[el.get("id", "")] = n
		if not editor_mode:
			n.visible = el.get("visible", true)
		elif not el.get("visible", true):
			n.modulate.a = 0.35
	relayout()
	_refresh_all_texts()
	if not editor_mode and auto_focus:
		focus_default.call_deferred()

func _create(el: Dictionary, t: PackedStringArray) -> Control:
	var type := str(el.get("type", "label"))
	var n: Control
	match type:
		"panel":
			if str(_p(el, "texture", "")) != "":
				var np := NinePatchRect.new()
				np.texture = _tex(_p(el, "texture", ""))
				var m := int(_p(el, "nine_patch_margin", 0))
				np.patch_margin_left = m; np.patch_margin_right = m
				np.patch_margin_top = m; np.patch_margin_bottom = m
				np.modulate = _color(_p(el, "color", "#ffffff"))
				n = np
			else:
				var pn := Panel.new()
				pn.add_theme_stylebox_override("panel", _box(el, t, _p(el, "bg_color", "#00000099")))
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
				b.icon = _tex(_p(el, "icon", ""))
				b.expand_icon = true
			_style_button(b, el, t)
			if not editor_mode:
				b.pressed.connect(func(): _emit(el, null))
			n = b
		"image":
			var tr := TextureRect.new()
			tr.texture = _tex(_p(el, "texture", ""))
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if _p(el, "keep_aspect", true) else TextureRect.STRETCH_SCALE
			tr.modulate = _color(_p(el, "color", "#ffffff"))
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
		"toggle":
			var c := CheckButton.new()
			c.button_pressed = bool(_p(el, "value", false))
			if not editor_mode:
				c.toggled.connect(func(v): _emit(el, v))
			n = c
		"dropdown":
			var o := OptionButton.new()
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
		_:
			push_warning("UIMenu: tipo desconocido '%s'" % type)
			return null
	if type in ["label", "button", "toggle", "dropdown", "input"]:
		n.add_theme_color_override("font_color", _color(_p(el, "color", "#ffffff")))
		n.add_theme_color_override("font_placeholder_color", _color(_p(el, "color", "#ffffff"), 0.5))
		var font_path := str(_p(el, "font", data.get("font", "")))
		if font_path != "" and ResourceLoader.exists(font_path):
			n.add_theme_font_override("font", load(font_path))
	if editor_mode:
		_disable_input(n)
	else:
		n.focus_mode = Control.FOCUS_ALL if type in ["button", "slider", "toggle", "dropdown", "input"] else Control.FOCUS_NONE
		if type in ["panel", "label", "image"]:
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE if type != "panel" else Control.MOUSE_FILTER_STOP
	return n

func _style_button(b: Button, el: Dictionary, t: PackedStringArray) -> void:
	var bg = _p(el, "bg_color", "")
	if str(bg) == "":
		return # usa el tema del proyecto
	var base := _color(bg)
	b.add_theme_stylebox_override("normal", _box(el, t, bg))
	b.add_theme_stylebox_override("hover", _box(el, t, base.lightened(0.15).to_html()))
	b.add_theme_stylebox_override("pressed", _box(el, t, base.darkened(0.2).to_html()))
	b.add_theme_stylebox_override("disabled", _box(el, t, base.darkened(0.5).to_html()))
	var focus := _box(el, t, "#00000000")
	focus.draw_center = false
	focus.border_color = _color(_p(el, "focus_color", "#ffffff"))
	focus.set_border_width_all(3)
	b.add_theme_stylebox_override("focus", focus)
	var c := _color(_p(el, "color", "#ffffff"))
	b.add_theme_color_override("font_hover_color", c)
	b.add_theme_color_override("font_pressed_color", c)
	b.add_theme_color_override("font_focus_color", c)

func _box(el: Dictionary, t: PackedStringArray, color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = _color(color)
	sb.set_corner_radius_all(int(_p(el, "radius", 8)))
	var bw := int(_p(el, "border_width", 0))
	if bw > 0:
		sb.set_border_width_all(bw)
		sb.border_color = _color(_p(el, "border_color", "#ffffff"))
	sb.content_margin_left = 8; sb.content_margin_right = 8
	return sb

func _disable_input(n: Control) -> void:
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.focus_mode = Control.FOCUS_NONE
	for c in n.get_children(true):
		if c is Control:
			_disable_input(c)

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
		n.rotation_degrees = float(_p(el, "rotation", 0.0))
		n.z_index = int(_p(el, "z", 0))
		var fs := int(round(float(_p(el, "font_size", 32)) * layout_scale))
		n.add_theme_font_size_override("font_size", max(fs, 6))
		if n is Button and n.icon:
			n.add_theme_constant_override("icon_max_width", int(r.size.y * 0.7))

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
	if n is OptionButton:
		var opts: Array = _p(el, "options", [])
		for i in min(opts.size(), n.item_count):
			n.set_item_text(i, UIStrings.t(str(opts[i])))
	var tip := str(_p(el, "tooltip", ""))
	n.tooltip_text = UIStrings.t(tip) if tip != "" else ""

# ------------------------------------------------------------------ entrada

## Enfoca el elemento con "Foco inicial" (o el primero). Útil al volver a mostrar un menú.
func focus_default() -> void:
	if UIPlatform.uses_touch() and not UIPlatform.is_console() and not "desktop" in tags():
		return
	var first: Control = null
	for el in data.get("elements", []):
		var n: Control = nodes.get(el.get("id", ""))
		if n == null or not n.visible or n.focus_mode == Control.FOCUS_NONE:
			continue
		if el.get("default_focus", false):
			n.grab_focus()
			return
		if first == null:
			first = n
	if first:
		first.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if editor_mode or not back_action or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		action.emit("back", "", null)
		get_viewport().set_input_as_handled()

func _emit(el: Dictionary, value) -> void:
	var a := str(el.get("action", ""))
	if a != "":
		action.emit(a, str(el.get("id", "")), value)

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

func _tex(path) -> Texture2D:
	var p := str(path)
	if p != "" and ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null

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
