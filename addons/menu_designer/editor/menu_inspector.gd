@tool
extends VBoxContainer
## Panel derecho: propiedades del elemento seleccionado o del menú.

var ed # menu_editor.gd
var _sync := []      # Callables que refrescan valores sin reconstruir
var _syncing := false

const SPRITE_FILTERS := "*.png,*.webp,*.svg,*.jpg,*.jpeg,*.tres"
const AUDIO_FILTERS := "*.ogg,*.wav,*.mp3"
const INTERACTIVE := ["button", "slider", "toggle", "dropdown", "input", "tabs", "selector"]
## Propiedades que solo cambian la distribución (no hace falta reconstruir)
const LAYOUT_ONLY := ["font_size", "rotation", "anim_in", "anim_in_delay", "anim_in_time",
	"anim_hover", "anim_press", "anim_idle", "anim_idle_speed"]

var _queued := false

const ANCHORS := [
	["↖", 0.0, 0.0], ["↑", 0.5, 0.0], ["↗", 1.0, 0.0],
	["←", 0.0, 0.5], ["•", 0.5, 0.5], ["→", 1.0, 0.5],
	["↙", 0.0, 1.0], ["↓", 0.5, 1.0], ["↘", 1.0, 1.0],
]

## Reconstruye el panel en el siguiente frame. Nunca se hace en el momento:
## si el control que disparó el cambio (p. ej. un selector de color) se borra
## mientras emite su señal, Godot se cierra.
func rebuild() -> void:
	if _queued:
		return
	_queued = true
	_rebuild_now.call_deferred()

func _rebuild_now() -> void:
	_queued = false
	if not is_inside_tree():
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_sync.clear()
	var el: Dictionary = ed.get_selected()
	if el.is_empty():
		_build_menu_settings()
	else:
		_build_element(el)

func sync() -> void:
	_syncing = true
	for f in _sync:
		f.call()
	_syncing = false

# ------------------------------------------------------------------ menú

func _build_menu_settings() -> void:
	_title("Ajustes del menú")
	var d: Dictionary = ed.data
	_hint("Selecciona un elemento en el lienzo para editarlo, o agrégalo desde la izquierda.")
	var name_le := LineEdit.new()
	name_le.text = str(d.get("name", ""))
	name_le.text_submitted.connect(func(t): _set_menu("name", t))
	name_le.focus_exited.connect(func(): _set_menu("name", name_le.text))
	_row("Nombre", name_le)

	var ref := UIMenu._vec(d.get("reference", [1920, 1080]), Vector2(1920, 1080))
	_row("Resolución base", _pair(ref, 320, 7680, 1, func(v): _set_menu("reference", [v.x, v.y])))
	_hint("Diseña pensando en esta resolución; en otras pantallas todo se escala.")

	var sm := OptionButton.new()
	var modes := [["fit", "Ajustar (recomendado)"], ["width", "Según el ancho"], ["height", "Según el alto"], ["none", "Sin escalar"]]
	for i in modes.size():
		sm.add_item(modes[i][1])
		if modes[i][0] == str(d.get("scale_mode", "fit")):
			sm.select(i)
	sm.item_selected.connect(func(i): _set_menu("scale_mode", modes[i][0]))
	_row("Escalado", sm)

	var sa := CheckBox.new()
	sa.text = "Evitar notch / zona segura"
	sa.button_pressed = d.get("safe_area", true)
	sa.toggled.connect(func(v): _set_menu("safe_area", v))
	_row("", sa)
	var px := CheckBox.new()
	px.text = "Pixel art (sin suavizado)"
	px.button_pressed = d.get("pixel_art", false)
	px.toggled.connect(func(v): _set_menu("pixel_art", v))
	_row("", px)

	_row("Fondo", _color_with_toggle(str(d.get("background", "")), "#11131c", func(c): _set_menu("background", c)))
	_row("Fuente", _path_field(str(d.get("font", "")), "*.ttf,*.otf,*.woff,*.woff2,*.tres", func(p): _set_menu("font", p)))
	_row("Tema", _path_field(str(d.get("theme", "")), "*.tres,*.theme", func(p): _set_menu("theme", p)))

	_title("Escala extra por plataforma")
	_hint("Ej.: 1.3 en móvil hace todo un 30 % más grande en teléfonos.")
	var ps: Dictionary = d.get("platform_scale", {})
	for g in ["mobile", "desktop", "console"]:
		var sp := _spin(float(ps.get(g, 1.0)), 0.3, 3.0, 0.05)
		sp.value_changed.connect(func(v):
			ed.begin_change()
			var cur: Dictionary = ed.data.get("platform_scale", {})
			if is_equal_approx(v, 1.0): cur.erase(g)
			else: cur[g] = v
			ed.data["platform_scale"] = cur
			ed.end_change()
			ed.refresh(false))
		_row(UIPlatform.LABELS[g], sp)

	_title("Animación del menú")
	var stg := _spin(float(d.get("stagger", 0.06)), 0.0, 2.0, 0.01)
	stg.value_changed.connect(func(v): _set_menu("stagger", v))
	_row("Escalonado (s)", stg)
	_hint("Tiempo entre la entrada de un elemento y el siguiente.")
	var out := _spin(float(d.get("anim_out_time", 0.25)), 0.0, 3.0, 0.05)
	out.value_changed.connect(func(v): _set_menu("anim_out_time", v))
	_row("Salida (s)", out)
	var tt := _spin(float(d.get("transition_time", 0.4)), 0.0, 3.0, 0.05)
	tt.value_changed.connect(func(v): _set_menu("transition_time", v))
	_row("Cambio de menú (s)", tt)
	var ts := _spin(float(d.get("transition_stagger", 0.03)), 0.0, 1.0, 0.01)
	ts.value_changed.connect(func(v): _set_menu("transition_stagger", v))
	_row("Escalonado cambio", ts)
	_hint("Duración de la transición al entrar/salir de este menú con \"Ir a menú\", y tiempo entre un elemento y el siguiente (0 = todos juntos).")

	_title("Sonidos del menú")
	_hint("Se usan en todos los elementos salvo que el elemento tenga el suyo.")
	for ev in [["hover", "Pasar/enfocar"], ["press", "Pulsar"], ["toggle", "Interruptor"], ["slider", "Barra"], ["back", "Volver (Esc/B)"], ["open", "Abrir menú"], ["close", "Cerrar menú"]]:
		var key: String = ev[0]
		_row(ev[1], _path_field(str(d.get("sounds", {}).get(key, "")), AUDIO_FILTERS, func(p):
			ed.begin_change()
			var snd: Dictionary = ed.data.get("sounds", {})
			if p == "": snd.erase(key)
			else: snd[key] = p
			ed.data["sounds"] = snd
			ed.end_change()))
	var bus := LineEdit.new()
	bus.text = str(d.get("sound_bus", "Master"))
	bus.text_submitted.connect(func(t): _set_menu("sound_bus", t))
	bus.focus_exited.connect(func(): _set_menu("sound_bus", bus.text))
	_row("Bus de audio", bus)
	var vol := _spin(float(d.get("sound_volume_db", 0.0)), -60, 24, 0.5)
	vol.value_changed.connect(func(v): _set_menu("sound_volume_db", v))
	_row("Volumen (dB)", vol)

func _set_menu(key: String, value) -> void:
	if ed.data.get(key) == value:
		return
	ed.begin_change()
	ed.data[key] = value
	ed.end_change()
	ed.refresh(true, false)

# ------------------------------------------------------------------ elemento

func _build_element(el: Dictionary) -> void:
	var type := str(el.get("type", ""))
	_title(ed.TYPE_NAMES.get(type, type))
	if ed.variation != "":
		var warn := Label.new()
		warn.text = "Editando variación: %s\nLos cambios solo aplican ahí." % UIPlatform.LABELS.get(ed.variation, ed.variation)
		warn.add_theme_color_override("font_color", Color.ORANGE)
		add_child(warn)
		var clear := Button.new()
		clear.text = "Quitar variación de este elemento"
		clear.pressed.connect(func():
			ed.begin_change()
			var ov: Dictionary = el.get("overrides", {})
			ov.erase(ed.variation)
			if ov.is_empty(): el.erase("overrides")
			ed.end_change()
			ed.refresh(true))
		add_child(clear)

	elif el.has("overrides"):
		var tags: PackedStringArray = ed.preview_tags()
		var active := []
		for tag in el.overrides:
			if tag in tags:
				active.append(UIPlatform.LABELS.get(tag, tag))
		if not active.is_empty():
			_hint("◆ En esta vista se usa la variación de %s: los valores que cambie esa variación se guardan ahí." % ", ".join(PackedStringArray(active)))

	# ID
	var id_le := LineEdit.new()
	id_le.text = str(el.get("id", ""))
	var commit_id := func(t: String):
		t = t.strip_edges().validate_node_name().replace(" ", "_")
		if t == "" or t == el.id: return
		if ed.find(t).size() > 0:
			id_le.text = el.id
			return
		ed.begin_change(); el["id"] = t; ed.selected_id = t; ed.end_change(); ed.refresh(true)
	id_le.text_submitted.connect(commit_id)
	id_le.focus_exited.connect(func(): commit_id.call(id_le.text))
	_row("ID", id_le)

	# Texto
	if type in ["label", "button", "toggle", "input", "selector"]:
		_text_field(el, "text", "Texto (clave)" if type != "input" else "Texto guía")
	if type in ["dropdown", "selector"]:
		var le := LineEdit.new()
		le.text = ", ".join(PackedStringArray(ed.get_prop(el, "options", [])))
		le.placeholder_text = "clave1, clave2, ..."
		le.text_submitted.connect(func(t): _setp(el, "options", _split(t), true))
		le.focus_exited.connect(func(): _setp(el, "options", _split(le.text), true))
		_row("Opciones (claves)", le)

	if type == "tabs":
		_tabs_editor(el)
	if type == "list":
		_list_editor(el)
	if type in INTERACTIVE:
		_behavior_section(el, type)

	_title("Posición y tamaño")
	_anchor_grid(el)
	var off := _pair(UIMenu._vec(ed.get_prop(el, "offset", [0, 0]), Vector2.ZERO), -10000, 10000, 1, func(v): _setp(el, "offset", [v.x, v.y], false))
	_row("Desplazamiento", off)
	_sync.append(func(): _set_pair(off, UIMenu._vec(ed.get_prop(el, "offset", [0, 0]), Vector2.ZERO)))
	var sz := _pair(UIMenu._vec(ed.get_prop(el, "size", [300, 80]), Vector2(300, 80)), 1, 10000, 1, func(v): _setp(el, "size", [v.x, v.y], false))
	_row("Tamaño", sz)
	_sync.append(func(): _set_pair(sz, UIMenu._vec(ed.get_prop(el, "size", [300, 80]), Vector2(300, 80))))
	var mode: Array = ed.get_prop(el, "size_mode", ["px", "px"])
	var mh := HBoxContainer.new()
	for axis in 2:
		var o := OptionButton.new()
		o.add_item("Ancho: escalado" if axis == 0 else "Alto: escalado")
		o.add_item("Ancho: % pantalla" if axis == 0 else "Alto: % pantalla")
		o.select(0 if mode[axis] == "px" else 1)
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.item_selected.connect(func(i):
			var m: Array = ed.get_prop(el, "size_mode", ["px", "px"]).duplicate()
			m[axis] = "px" if i == 0 else "%"
			_convert_size_mode(el, axis, m))
		mh.add_child(o)
	_row("", mh)
	_hint("\"% pantalla\" estira el elemento (útil para fondos y barras).")
	_row("Rotación", _num(el, "rotation", 0.0, -360, 360, 1))
	_row("Capa (z)", _num(el, "z", 0, -100, 100, 1))

	if type != "scene":
		_title("Apariencia")
	if type in ["label", "button", "toggle", "dropdown", "input", "tabs", "selector"]:
		_row("Tamaño de letra", _num(el, "font_size", 32, 6, 400, 1))
		_row("Color del texto", _color_field(el, "color", "#ffffff"))
		if type in ["label", "button", "input"]:
			var al := OptionButton.new()
			var aligns := [["left", "Izquierda"], ["center", "Centro"], ["right", "Derecha"]]
			var cur := str(ed.get_prop(el, "align", "left" if type == "input" else "center"))
			for i in 3:
				al.add_item(aligns[i][1])
				if aligns[i][0] == cur: al.select(i)
			al.item_selected.connect(func(i): _setp(el, "align", aligns[i][0], true))
			_row("Alineación", al)
		_row("Fuente", _path_field(str(ed.get_prop(el, "font", "")), "*.ttf,*.otf,*.woff,*.woff2,*.tres", func(p): _setp(el, "font", p, true)))
	if type == "tabs":
		_row("Texto seleccionada", _color_field(el, "selected_text_color", str(ed.get_prop(el, "color", "#ffffff"))))
		_row("Fondo", _color_field(el, "bg_color", "#2b3350"))
		_row("Fondo seleccionada", _color_field(el, "tab_selected_color", "#3a6df0"))
		_row("Esquinas", _num(el, "radius", 8, 0, 200, 1))
		_row("Separación", _num(el, "tab_spacing", 8, 0, 200, 1))
	if type in ["button", "panel"]:
		var def_bg := "#3a6df0" if type == "button" else "#00000099"
		_row("Fondo", _color_with_toggle(str(ed.get_prop(el, "bg_color", "" if type == "button" else def_bg)), def_bg, func(c): _setp(el, "bg_color", c, true)))
		_row("Esquinas", _num(el, "radius", 8, 0, 200, 1))
		_row("Borde", _num(el, "border_width", 0, 0, 40, 1))
		_row("Color del borde", _color_field(el, "border_color", "#ffffff"))
	if type == "button":
		_row("Color de foco", _color_field(el, "focus_color", "#ffffff"))
		_row("Icono", _path_field(str(ed.get_prop(el, "icon", "")), "*.png,*.svg,*.webp,*.jpg", func(p): _setp(el, "icon", p, true)))
	if type in ["image", "panel"]:
		_row("Imagen", _path_field(str(ed.get_prop(el, "texture", "")), SPRITE_FILTERS, func(p): _setp(el, "texture", p, true)))
		_row("Tinte", _color_field(el, "color", "#ffffff"))
	if type == "image":
		_row("", _check(el, "keep_aspect", true, "Mantener proporción"))
	if type == "panel":
		_row("Margen 9-slice", _num(el, "nine_patch_margin", 0, 0, 512, 1))
	if type == "slider":
		_row("Mínimo", _num(el, "min", 0.0, -100000, 100000, 0.01))
		_row("Máximo", _num(el, "max", 1.0, -100000, 100000, 0.01))
		_row("Paso", _num(el, "step", 0.05, 0.0, 1000, 0.001))
		_row("Valor inicial", _num(el, "value", 1.0, -100000, 100000, 0.01))
	if type == "toggle":
		_row("", _check(el, "value", false, "Activado al inicio"))
		_opt(el, "toggle_style", "Estilo", [["switch", "Interruptor"], ["text", "Texto a la derecha (ON / OFF)"]], "switch")
		_row("Texto activado", _line(el, "on_text"))
		_row("Texto desactivado", _line(el, "off_text"))
		_hint("Con «Texto a la derecha» se ve como en los menús de opciones: Shaders ........ OFF. Vacío = ON / OFF.")
	if type == "selector":
		_row("Opción inicial", _num(el, "value", 0, 0, 100, 1))
		_row("", _check(el, "wrap", true, "Al llegar al final vuelve al principio"))
		_row("Flecha izquierda", _line(el, "arrow_left"))
		_row("Flecha derecha", _line(el, "arrow_right"))
		_hint("Se cambia con ← / → (o la cruceta) y con clic. Envía la acción con el número de opción. Desde código: menu.get_selector_value(\"id\").")
	if type in ["toggle", "selector"]:
		_row("Color del valor", _color_field(el, "value_color", str(ed.get_prop(el, "color", "#ffffff"))))
	if type == "dropdown":
		_row("Opción inicial", _num(el, "value", 0, 0, 100, 1))
	if type in ["label", "button", "toggle"]:
		_row("Contorno letra", _num(el, "outline", 0, 0, 40, 1))
		_row("Color contorno", _color_field(el, "outline_color", "#000000"))

	if SPRITE_SLOTS.has(type):
		_title("Sprites")
		_hint("Imagen (.png, .webp, .svg) o SpriteFrames (.tres) para que esté animada. Los vacíos usan el estilo normal (o el de \"Normal\").")
		for st in SPRITE_SLOTS[type]:
			var k: String = st[0]
			_row(st[1], _path_field(str(ed.get_prop(el, k, "")), SPRITE_FILTERS, func(p): _setp(el, k, p, true)))
		if true:
			_row("Margen 9-slice", _num(el, "nine_patch_margin", 0, 0, 512, 1))
			_hint("9-slice: píxeles del borde que no se estiran, para que las esquinas no se deformen al cambiar el tamaño.")
			_row("", _check(el, "auto_nine_patch", true, "Detectar el marco solo (si el margen es 0)"))
			_row("Grosor del borde (pixel art)", _num(el, "nine_patch_scale", 1, 1, 16, 1))
			_hint("Si tu sprite tiene un marco fino (p. ej. 1 píxel) y el botón es más bajo que la imagen, el marco se perdía al encogerla. Ahora se detecta y no se estira. Con «Grosor» lo haces 2, 3, 4… veces más grueso sin perder el pixel art.")
		if type == "slider":
			_row("Alto de la barra %", _num(el, "track_height", 40.0, 1, 100, 1))
		if type in ["slider", "toggle", "dropdown"]:
			_row("Escala de iconos", _num(el, "icon_scale", 1.0, 0.1, 10, 0.1))
			_hint("Los iconos (agarrador, interruptor, flecha) se escalan con el menú. Con 1 miden lo mismo que tu imagen en la resolución base.")
	if type in ["image", "panel", "button", "toggle", "dropdown", "slider", "input", "label", "tabs"]:
		_sprite_anim(el)
	if type == "scene":
		_title("Escena")
		_row("Escena", _path_field(str(ed.get_prop(el, "scene", "")), "*.tscn,*.scn,*.glb,*.gltf", func(p): _setp(el, "scene", p, true)))
		_hint("Una escena 2D o 3D (por ejemplo tu fondo 3D con cámara y luces). Si no trae Camera3D se agrega una. Para fondo: tamaño 100 % × 100 % y capa negativa.")
		_opt(el, "scene_pick", "Qué escena", SCENE_PICKS, "one")
		_hint("Para fondos al azar (como Half-Life 2): elige «Al azar» y pon varias escenas en la lista (una ruta por línea) o una carpeta con tus mapas de menú.")
		var lista := TextEdit.new()
		lista.text = str(ed.get_prop(el, "scene_list", ""))
		lista.placeholder_text = "res://menus/fondos/fondo_1.tscn\nres://menus/fondos/fondo_2.tscn"
		lista.custom_minimum_size = Vector2(0, 70)
		lista.focus_exited.connect(func(): if str(ed.get_prop(el, "scene_list", "")) != lista.text: _setp(el, "scene_list", lista.text, true))
		_row("Lista", lista)
		_row("Añadir a la lista", _path_field("", "*.tscn,*.scn", func(p):
			if p == "": return
			var t := str(ed.get_prop(el, "scene_list", "")).strip_edges()
			_setp(el, "scene_list", (t + "\n" + p) if t != "" else p, true)
			rebuild.call_deferred()))
		var carpeta := _line(el, "scene_folder")
		carpeta.placeholder_text = "res://menus/fondos (opcional)"
		_row("Carpeta", carpeta)
		_row("", _check(el, "scene_no_repeat", true, "No repetir la del último arranque"))
		_row("Variable (progreso)", _line(el, "scene_var"))
		_hint("«Según el progreso»: usa la variable de Juego (Eventos) como número: 0 = primera escena de la lista, 1 = segunda… Ej.: Juego.poner(\"capitulo\", 2).")
		_row("Cambiar cada (seg)", _num(el, "scene_rotate", 0.0, 0, 600, 1))
		_row("Fundido (seg)", _num(el, "scene_fade_time", 0.8, 0, 10, 0.1))
		_row("Color del fundido", _color_field(el, "scene_fade_color", "#000000"))
		_row("Pixelado (3D)", _num(el, "scene_shrink", 1, 1, 8, 1))
		_hint("Pixelado: 1 = normal, 2–4 = resolución baja estilo PS1.")
		_row("", _check(el, "transparent", false, "Fondo transparente (3D)"))
		_row("", _check(el, "scene_input", false, "Recibir clics del ratón"))
		_row("", _check(el, "editor_preview", true, "Mostrar en el editor"))
	_animations(el, type)
	if type in INTERACTIVE:
		_sounds(el, type)

	_title("Comportamiento")
	if not type in ["tabs", "list", "scene"]:
		_in_list_field(el)
	if type != "tabs" and str(ed.get_prop(el, "in_list", "")) == "":
		_page_field(el)
	_row("", _check(el, "visible", true, "Visible al abrir"))
	if type in ["button", "slider", "toggle", "dropdown", "input", "selector"]:
		_row("", _check(el, "default_focus", false, "Foco inicial (mando/teclado)"))
	_row("Tooltip (clave)", _line(el, "tooltip"))

	_platforms(el)

# ------------------------------------------------------------------ campos

func _setp(el: Dictionary, key: String, value, rebuild: bool) -> void:
	if _syncing:
		return
	ed.begin_change()
	ed.set_prop(el, key, value)
	ed.end_change()
	ed.refresh(rebuild, false)

## Cambio en vivo (mientras arrastras en el selector de color). El deshacer se
## cierra al soltar, en _commit_live().
func _live(el: Dictionary, key: String, value) -> void:
	if _syncing:
		return
	ed.begin_change()
	ed.set_prop(el, key, value)
	ed.refresh(true, false)

func _commit_live() -> void:
	ed.end_change()

func _num(el: Dictionary, key: String, def, mn: float, mx: float, step: float) -> SpinBox:
	var sp := _spin(float(ed.get_prop(el, key, def)), mn, mx, step)
	var is_int := typeof(def) == TYPE_INT
	sp.value_changed.connect(func(v): _setp(el, key, int(v) if is_int else v, not key in LAYOUT_ONLY))
	return sp

func _spin(v: float, mn: float, mx: float, step: float) -> SpinBox:
	var sp := SpinBox.new()
	sp.min_value = mn
	sp.max_value = mx
	sp.step = step
	sp.value = v
	sp.allow_greater = true
	sp.allow_lesser = true
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sp

func _pair(v: Vector2, mn: float, mx: float, step: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var a := _spin(v.x, mn, mx, step)
	var b := _spin(v.y, mn, mx, step)
	a.prefix = "x"
	b.prefix = "y"
	a.value_changed.connect(func(_x): if not _syncing: cb.call(Vector2(a.value, b.value)))
	b.value_changed.connect(func(_y): if not _syncing: cb.call(Vector2(a.value, b.value)))
	h.add_child(a)
	h.add_child(b)
	return h

func _set_pair(h: HBoxContainer, v: Vector2) -> void:
	(h.get_child(0) as SpinBox).set_value_no_signal(v.x)
	(h.get_child(1) as SpinBox).set_value_no_signal(v.y)

func _line(el: Dictionary, key: String) -> LineEdit:
	var le := LineEdit.new()
	le.text = str(ed.get_prop(el, key, ""))
	le.text_submitted.connect(func(t): _setp(el, key, t, true))
	le.focus_exited.connect(func(): if str(ed.get_prop(el, key, "")) != le.text: _setp(el, key, le.text, true))
	return le

func _check(el: Dictionary, key: String, def: bool, text: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = bool(ed.get_prop(el, key, def))
	c.toggled.connect(func(v): _setp(el, key, v, true))
	return c

func _color_field(el: Dictionary, key: String, def: String) -> ColorPickerButton:
	var cp := ColorPickerButton.new()
	cp.color = Color.from_string(str(ed.get_prop(el, key, def)), Color.WHITE)
	cp.custom_minimum_size = Vector2(0, 26)
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp.color_changed.connect(func(c: Color): _live(el, key, "#" + c.to_html(c.a < 1.0)))
	cp.popup_closed.connect(_commit_live)
	return cp

func _color_with_toggle(cur: String, def: String, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var on := CheckBox.new()
	on.button_pressed = cur != ""
	var cp := ColorPickerButton.new()
	cp.color = Color.from_string(cur if cur != "" else def, Color.BLACK)
	cp.custom_minimum_size = Vector2(0, 26)
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp.disabled = cur == ""
	on.toggled.connect(func(v):
		cp.disabled = not v
		cb.call("#" + cp.color.to_html(true) if v else ""))
	cp.color_changed.connect(func(c: Color): cb.call("#" + c.to_html(c.a < 1.0)))
	h.add_child(on)
	h.add_child(cp)
	return h

func _path_field(cur: String, filters: String, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var le := LineEdit.new()
	le.text = cur
	le.placeholder_text = "res://..."
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(t): cb.call(t))
	var b := Button.new()
	b.icon = get_theme_icon("Load", "EditorIcons")
	b.tooltip_text = "Elegir archivo (también puedes arrastrarlo desde el panel Sistema de archivos)"
	b.pressed.connect(func(): ed.pick_file(filters, func(p): le.text = p; cb.call(p)))
	var x := Button.new()
	x.icon = get_theme_icon("Remove", "EditorIcons")
	x.tooltip_text = "Quitar"
	x.pressed.connect(func(): le.text = ""; cb.call(""))
	h.add_child(le)
	h.add_child(b)
	h.add_child(x)
	h.set_drag_forwarding(Callable(), func(_p, d): return d is Dictionary and d.get("type") == "files",
		func(_p, d): le.text = d.files[0]; cb.call(d.files[0]))
	return h

func _text_field(el: Dictionary, key: String, label: String) -> void:
	var h := HBoxContainer.new()
	var le := LineEdit.new()
	le.text = str(ed.get_prop(el, key, ""))
	le.placeholder_text = "menu.jugar  o texto literal"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preview := Label.new()
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.add_theme_color_override("font_color", get_theme_color("font_disabled_color", "Editor"))
	var upd := func():
		var k := le.text
		if k == "":
			preview.text = ""
		elif UIStrings.has_key(k):
			preview.text = "→ \"%s\"" % UIStrings.t(k)
		else:
			preview.text = "(sin traducción: se mostrará tal cual)"
	upd.call()
	le.text_changed.connect(func(_t): upd.call())
	le.text_submitted.connect(func(t): _setp(el, key, t, false); ed.canvas.refresh(true))
	le.focus_exited.connect(func(): if str(ed.get_prop(el, key, "")) != le.text: _setp(el, key, le.text, true))
	var pick := MenuButton.new()
	pick.icon = get_theme_icon("GuiDropdown", "EditorIcons")
	pick.tooltip_text = "Elegir una clave del JSON de textos"
	pick.flat = false
	pick.about_to_popup.connect(func():
		var pm := pick.get_popup()
		pm.clear()
		var keys := UIStrings.keys()
		for k in keys:
			pm.add_item("%s   (%s)" % [k, UIStrings.t(k).left(30)])
		if keys.is_empty():
			pm.add_item("(no hay textos en %s)" % UIStrings.directory)
			pm.set_item_disabled(0, true))
	pick.get_popup().index_pressed.connect(func(i):
		var keys := UIStrings.keys()
		if i < keys.size():
			le.text = keys[i]
			upd.call()
			_setp(el, key, keys[i], true))
	var edit := Button.new()
	edit.icon = get_theme_icon("Edit", "EditorIcons")
	edit.tooltip_text = "Editar/crear este texto en todos los idiomas"
	edit.pressed.connect(func():
		if le.text != str(ed.get_prop(el, key, "")):
			_setp(el, key, le.text, true)
		ed.open_text_dialog(le.text))
	h.add_child(le)
	h.add_child(pick)
	h.add_child(edit)
	_row(label, h)
	add_child(preview)

func _anchor_grid(el: Dictionary) -> void:
	var g := GridContainer.new()
	g.columns = 3
	var cur := UIMenu._vec(ed.get_prop(el, "anchor", [0.5, 0.5]), Vector2(0.5, 0.5))
	for a in ANCHORS:
		var b := Button.new()
		b.text = a[0]
		b.custom_minimum_size = Vector2(32, 28)
		b.toggle_mode = true
		b.button_pressed = cur.is_equal_approx(Vector2(a[1], a[2]))
		b.tooltip_text = "Pegar el elemento a este punto de la pantalla"
		b.pressed.connect(func(): _set_anchor_keep_position(el, Vector2(a[1], a[2])))
		g.add_child(b)
	var h := HBoxContainer.new()
	h.add_child(g)
	var info := Label.new()
	info.text = "Punto de la pantalla\nal que se pega.\nAl cambiar de pantalla\nmantiene la distancia\na ese punto."
	info.add_theme_font_size_override("font_size", 11)
	info.add_theme_color_override("font_color", get_theme_color("font_disabled_color", "Editor"))
	h.add_child(info)
	_row("Ancla", h)
	var custom := _pair(cur, 0, 1, 0.01, func(v): _set_anchor_keep_position(el, v))
	_row("Ancla exacta", custom)

func _set_anchor_keep_position(el: Dictionary, a: Vector2) -> void:
	var m: UIMenu = ed.canvas.menu
	var r: Rect2 = m.rects.get(el.id, Rect2())
	ed.begin_change()
	ed.set_prop(el, "anchor", [a.x, a.y])
	if r.has_area():
		var o := (r.position - m.layout_area.position - a * m.layout_area.size + a * r.size) / m.layout_scale
		ed.set_prop(el, "offset", [snappedf(o.x, 0.1), snappedf(o.y, 0.1)])
	ed.end_change()
	ed.refresh(false)
	rebuild()

func _convert_size_mode(el: Dictionary, axis: int, m: Array) -> void:
	var menu: UIMenu = ed.canvas.menu
	var r: Rect2 = menu.rects.get(el.id, Rect2())
	var s := UIMenu._vec(ed.get_prop(el, "size", [300, 80]), Vector2(300, 80))
	if r.has_area():
		s[axis] = r.size[axis] / menu.layout_scale if m[axis] == "px" else r.size[axis] / menu.layout_area.size[axis] * 100.0
		s[axis] = snappedf(s[axis], 0.1)
	ed.begin_change()
	ed.set_prop(el, "size_mode", m)
	ed.set_prop(el, "size", [s.x, s.y])
	ed.end_change()
	ed.refresh(false)
	rebuild()

func _platforms(el: Dictionary) -> void:
	_title("Plataformas")
	var plats: Array = el.get("platforms", [])
	var negative := plats.size() > 0 and str(plats[0]).begins_with("!")
	var mode := 0 if plats.is_empty() else (2 if negative else 1)
	var o := OptionButton.new()
	o.add_item("Mostrar en todas")
	o.add_item("Mostrar SOLO en...")
	o.add_item("Mostrar en todas EXCEPTO...")
	o.select(mode)
	add_child(o)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.visible = mode != 0
	var checks := {}
	var selected := {}
	for p in plats:
		selected[str(p).trim_prefix("!")] = true
	for tag in UIPlatform.LABELS:
		var c := CheckBox.new()
		c.text = UIPlatform.LABELS[tag]
		c.button_pressed = selected.has(tag)
		checks[tag] = c
		grid.add_child(c)
	add_child(grid)
	var apply := func():
		var list := []
		if o.selected != 0:
			for tag in checks:
				if checks[tag].button_pressed:
					list.append(("!" if o.selected == 2 else "") + tag)
		ed.begin_change()
		if list.is_empty(): el.erase("platforms")
		else: el["platforms"] = list
		ed.end_change()
		ed.refresh(true)
		ed.refresh_list()
	o.item_selected.connect(func(i): grid.visible = i != 0; apply.call())
	for tag in checks:
		checks[tag].toggled.connect(func(_v): apply.call())
	_hint("Consolas: añade la etiqueta (console, switch...) en \"Funciones personalizadas\" del preset de exportación.")

# ------------------------------------------------------------------ maquetación

func _title(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", get_theme_font("bold", "EditorFonts"))
	l.add_theme_color_override("font_color", get_theme_color("accent_color", "Editor"))
	var sep := HSeparator.new()
	add_child(sep)
	add_child(l)

func _hint(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", get_theme_color("font_disabled_color", "Editor"))
	add_child(l)

func _row(label: String, c: Control) -> void:
	if label == "":
		add_child(c)
		return
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 110
	l.clip_text = true
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(c)
	add_child(h)

static func _split(t: String) -> Array:
	var out := []
	for s in t.split(",", false):
		if s.strip_edges() != "":
			out.append(s.strip_edges())
	return out

# ------------------------------------------------------------------ secciones nuevas

func _opt(el: Dictionary, key: String, label: String, items: Array, def: String) -> void:
	var o := OptionButton.new()
	var cur := str(ed.get_prop(el, key, def))
	for i in items.size():
		o.add_item(items[i][1])
		if items[i][0] == cur:
			o.select(i)
	o.item_selected.connect(func(i): _setp(el, key, items[i][0], false))
	_row(label, o)

func _sprite_anim(el: Dictionary) -> void:
	_title("Animación de sprite")
	_hint("Hoja de sprites (todos los cuadros en una imagen): indica columnas y filas. SpriteFrames (.tres): escribe el nombre de la animación (vacío = default).")
	_row("Columnas", _num(el, "hframes", 1, 1, 128, 1))
	_row("Filas", _num(el, "vframes", 1, 1, 128, 1))
	_row("Cuadros/seg", _num(el, "fps", 10.0, 0.1, 120, 0.5))
	_row("Animación", _line(el, "animation"))
	_row("", _check(el, "loop", true, "Repetir"))

const IN_KINDS := [["none", "Ninguna"], ["fade", "Aparecer"], ["slide_up", "Subir"],
	["slide_down", "Bajar"], ["slide_left", "Desde la derecha"], ["slide_right", "Desde la izquierda"],
	["pop", "Rebote (pop)"], ["zoom", "Acercar"], ["spin", "Girar"],
	["screen_left", "Entrar desde fuera (izq.)"], ["screen_right", "Entrar desde fuera (der.)"],
	["screen_up", "Entrar desde fuera (arriba)"], ["screen_down", "Entrar desde fuera (abajo)"]]
const OUT_KINDS := [["reverse", "Igual que la entrada, al revés"], ["none", "Ninguna"], ["fade", "Desvanecer"],
	["slide_up", "Bajar y desvanecer"], ["slide_down", "Subir y desvanecer"],
	["slide_right", "Ir a la izquierda y desvanecer"], ["slide_left", "Ir a la derecha y desvanecer"],
	["shrink", "Encoger"], ["zoom", "Agrandar y desvanecer"], ["spin", "Girar"],
	["screen_left", "Salir por la izquierda"], ["screen_right", "Salir por la derecha"],
	["screen_up", "Salir por arriba"], ["screen_down", "Salir por abajo"]]
const SCENE_PICKS := [["one", "Siempre la misma"], ["random", "Al azar (cada vez que abres el juego)"],
	["sequence", "Una distinta cada vez (en orden)"], ["progress", "Según el progreso (variable)"]]
const SCENE_MODES := [["auto", "Automático (SceneTransition / GameManager)"],
	["transicion", "Con fundido: SceneTransition.change_scene"],
	["viewport", "Dentro del viewport: GameManager (sin fundido)"],
	["normal", "Normal: change_scene_to_file (reemplaza todo)"]]
const TRANSITIONS := [["left", "Este se va a la izquierda, el nuevo entra por la derecha"],
	["right", "Este se va a la derecha, el nuevo entra por la izquierda"],
	["up", "Este sube, el nuevo entra por abajo"], ["down", "Este baja, el nuevo entra por arriba"],
	["fade", "Fundido"], ["none", "Sin animación"]]

const SPRITE_SLOTS := {
	"button": [["tex_normal", "Normal"], ["tex_hover", "Encima/foco"], ["tex_pressed", "Pulsado"], ["tex_disabled", "Desactivado"], ["tex_focus", "Marco de foco"]],
	"toggle": [["tex_normal", "Fondo normal"], ["tex_hover", "Fondo encima"], ["tex_pressed", "Fondo pulsado"], ["tex_on", "Icono activado"], ["tex_off", "Icono desactivado"], ["tex_focus", "Marco de foco"]],
	"dropdown": [["tex_normal", "Normal"], ["tex_hover", "Encima/foco"], ["tex_pressed", "Abierto"], ["tex_arrow", "Flecha"], ["tex_popup", "Fondo de la lista"], ["tex_popup_hover", "Opción resaltada"], ["tex_focus", "Marco de foco"]],
	"slider": [["tex_track", "Barra (fondo)"], ["tex_fill", "Barra (relleno)"], ["tex_grabber", "Agarrador"], ["tex_grabber_hover", "Agarrador encima"]],
	"input": [["tex_normal", "Fondo"], ["tex_focus", "Fondo con foco"]],
	"label": [["tex_normal", "Fondo"]],
	"tabs": [["tex_normal", "Pestaña normal"], ["tex_hover", "Pestaña encima / con foco"], ["tex_pressed", "Pestaña seleccionada"], ["tex_focus", "Marco de foco (encima de todo)"]],
	"selector": [["tex_normal", "Normal"], ["tex_hover", "Encima/foco"], ["tex_pressed", "Pulsado"], ["tex_focus", "Marco de foco"]],
	"list": [["texture", "Fondo de la lista"], ["tex_highlight", "Resalte (cuadro de la opción)"]],
}

const BEHAVIORS := [
	["action", "Avisar a mi código (señal action)"],
	["call", "Llamar una función de un nodo"],
	["menu", "Ir a otro menú"],
	["scene", "Cambiar de escena"],
	["back", "Volver al menú anterior"],
	["url", "Abrir una página web"],
	["quit", "Salir del juego"],
]

func _behavior_section(el: Dictionary, type: String) -> void:
	_title("Al usarlo")
	var allowed := ["action", "call"] if type != "button" else BEHAVIORS.map(func(b): return b[0])
	var cur := str(el.get("on_press", ""))
	if cur == "":
		cur = "menu" if str(ed.get_prop(el, "goto", "")) != "" else "action"
	var o := OptionButton.new()
	var keys := []
	for b in BEHAVIORS:
		if b[0] in allowed:
			o.add_item(b[1])
			keys.append(b[0])
			if b[0] == cur:
				o.select(o.item_count - 1)
	o.item_selected.connect(func(i):
		ed.begin_change()
		el["on_press"] = keys[i]
		ed.end_change()
		ed.refresh(false, false)
		rebuild())
	_row("Qué hace", o)
	var value_hint: String = {"button": "", "slider": "el valor (número)", "toggle": "true/false", "dropdown": "el número de opción", "input": "el texto escrito", "tabs": "el nombre de la página", "selector": "el número de opción"}[type]
	match cur:
		"call":
			_node_picker(el)
			_method_picker(el)
			_hint("Si tu función tiene parámetros recibe %s y luego el id del elemento. Ejemplo:\n  func empezar_partida():\n  func cambiar_volumen(valor):" % (value_hint if value_hint != "" else "null (botón)"))
		"menu":
			_row("Ir a menú", _path_field(str(ed.get_prop(el, "goto", "")), "*.json", func(p): _setp(el, "goto", p, false)))
			_opt(el, "transition", "Transición", TRANSITIONS, "left")
			_hint("Al volver (acción \"back\", Esc o B) se hace la transición al revés.")
		"scene":
			_row("Escena", _path_field(str(ed.get_prop(el, "scene_path", "")), "*.tscn,*.scn", func(p): _setp(el, "scene_path", p, false)))
			_row("", _check(el, "scene_fade", true, "Animar la salida del menú antes"))
			_opt(el, "scene_mode", "Cómo cambiar", SCENE_MODES, "auto")
			_row("Corrupción (solo SceneTransition)", _num(el, "scene_corruption", 0, 0, 10, 1))
			_hint("Automático: usa tu SceneTransition (fundido) o tu GameManager si existen.")
		"url":
			_row("Dirección", _line(el, "url"))
	var a := LineEdit.new()
	a.text = str(el.get("action", ""))
	a.placeholder_text = "ej. jugar, volumen (opcional)" if cur != "action" else "ej. jugar, salir, volumen"
	a.text_changed.connect(func(t): el["action"] = t; ed.mark_dirty())
	_row("Nombre de acción", a)
	_hint("Siempre se envía la señal action(nombre, id, valor) si pones un nombre, para que tu código también pueda reaccionar." + (" Recibe %s." % value_hint if value_hint != "" else ""))

func _node_picker(el: Dictionary) -> void:
	var h := HBoxContainer.new()
	var le := LineEdit.new()
	le.text = str(ed.get_prop(el, "call_node", ""))
	le.placeholder_text = "GameManager  o  Jugador  o  /root/Main"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(t): _setp(el, "call_node", t, false); rebuild())
	le.focus_exited.connect(func(): if le.text != str(ed.get_prop(el, "call_node", "")): _setp(el, "call_node", le.text, false); rebuild())
	var pick := MenuButton.new()
	pick.icon = get_theme_icon("GuiDropdown", "EditorIcons")
	pick.flat = false
	pick.tooltip_text = "Autoloads del proyecto y nodos de la escena abierta"
	var names := []
	pick.about_to_popup.connect(func():
		var pm := pick.get_popup()
		pm.clear()
		names.clear()
		for a in _autoloads():
			pm.add_item("%s   (autoload)" % a)
			names.append(a)
		var root := EditorInterface.get_edited_scene_root()
		if root:
			pm.add_separator("Escena: " + root.name)
			names.append("")
			pm.add_item(".   (raíz: %s)" % root.name)
			names.append("")
			for n in root.find_children("*", "", true, false):
				if n.get_script() != null and not n is UIMenu:
					pm.add_item(str(root.get_path_to(n)))
					names.append(str(root.get_path_to(n))))
	pick.get_popup().index_pressed.connect(func(i):
		if i < names.size():
			le.text = names[i]
			_setp(el, "call_node", names[i], false)
			rebuild())
	h.add_child(le)
	h.add_child(pick)
	_row("Nodo", h)
	_hint("Nombre de un autoload, o ruta del nodo desde la raíz de la escena donde está el menú. Vacío = la raíz de esa escena.")

func _method_picker(el: Dictionary) -> void:
	var h := HBoxContainer.new()
	var le := LineEdit.new()
	le.text = str(ed.get_prop(el, "call_method", ""))
	le.placeholder_text = "empezar_partida"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(t): _setp(el, "call_method", t, false))
	le.focus_exited.connect(func(): if le.text != str(ed.get_prop(el, "call_method", "")): _setp(el, "call_method", le.text, false))
	h.add_child(le)
	var script := _script_for(str(ed.get_prop(el, "call_node", "")))
	if script:
		var pick := MenuButton.new()
		pick.icon = get_theme_icon("GuiDropdown", "EditorIcons")
		pick.flat = false
		pick.tooltip_text = "Funciones de " + script.resource_path.get_file()
		var methods := []
		for m in script.get_script_method_list():
			if not str(m.name).begins_with("_") and not m.name in methods and not "@" in str(m.name):
				methods.append(m.name)
		methods.sort()
		for m in methods:
			pick.get_popup().add_item(m)
		pick.get_popup().index_pressed.connect(func(i):
			le.text = methods[i]
			_setp(el, "call_method", methods[i], false))
		h.add_child(pick)
	_row("Función", h)

func _autoloads() -> Array:
	var out := []
	for prop in ProjectSettings.get_property_list():
		var n := str(prop.name)
		if n.begins_with("autoload/"):
			out.append(n.trim_prefix("autoload/"))
	return out

## Script del nodo elegido (para listar sus funciones en el editor).
func _script_for(path: String) -> Script:
	if ProjectSettings.has_setting("autoload/" + path):
		var file := str(ProjectSettings.get_setting("autoload/" + path)).trim_prefix("*")
		if file.begins_with("uid://"):
			file = ResourceUID.get_id_path(ResourceUID.text_to_id(file))
		if file.ends_with(".gd"):
			return load(file)
		if file.ends_with(".tscn") or file.ends_with(".scn"):
			var ps = load(file)
			if ps is PackedScene:
				var st: SceneState = ps.get_state()
				for i in st.get_node_property_count(0):
					if st.get_node_property_name(0, i) == "script":
						return st.get_node_property_value(0, i)
		return null
	var root := EditorInterface.get_edited_scene_root()
	if root:
		var n := root if path in ["", "."] else root.get_node_or_null(path)
		if n and n.get_script():
			return n.get_script()
	return null

func _tabs_editor(el: Dictionary) -> void:
	_title("Pestañas")
	var items: Array = ed.get_prop(el, "tabs", []).duplicate(true)
	var commit := func():
		_setp(el, "tabs", items.duplicate(true), true)
		ed.refresh_list()
	for i in items.size():
		var it: Dictionary = items[i]
		var h := HBoxContainer.new()
		var t := LineEdit.new()
		t.text = str(it.get("text", ""))
		t.placeholder_text = "texto o clave"
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.tooltip_text = "Texto de la pestaña (o clave del JSON de idiomas)"
		var pg := LineEdit.new()
		pg.text = str(it.get("page", ""))
		pg.placeholder_text = "página"
		pg.custom_minimum_size.x = 90
		pg.tooltip_text = "Nombre de la página: los elementos con esta página se ven al elegir la pestaña"
		var on_text := func(_x = null):
			if it.text != t.text:
				it["text"] = t.text
				commit.call()
		var on_page := func(_x = null):
			var v := pg.text.strip_edges().to_snake_case()
			if v != "" and it.page != v:
				_rename_page(str(it.page), v)
				it["page"] = v
				commit.call()
		t.text_submitted.connect(on_text)
		t.focus_exited.connect(on_text)
		pg.text_submitted.connect(on_page)
		pg.focus_exited.connect(on_page)
		var view := Button.new()
		view.icon = get_theme_icon("GuiVisibilityVisible", "EditorIcons")
		view.tooltip_text = "Ver esta pestaña en el lienzo"
		view.pressed.connect(func(): ed.set_editor_page(el.id, str(it.page)))
		var del := Button.new()
		del.icon = get_theme_icon("Remove", "EditorIcons")
		del.tooltip_text = "Quitar pestaña"
		del.pressed.connect(func():
			items.remove_at(i)
			commit.call()
			rebuild())
		h.add_child(t)
		h.add_child(pg)
		h.add_child(view)
		h.add_child(del)
		add_child(h)
	var add := Button.new()
	add.text = "Agregar pestaña"
	add.icon = get_theme_icon("Add", "EditorIcons")
	add.pressed.connect(func():
		var n := items.size() + 1
		var name := "pagina_%d" % n
		while ed.all_pages().has(name):
			n += 1
			name = "pagina_%d" % n
		items.append({"text": "Pestaña %d" % n, "page": name})
		commit.call()
		rebuild())
	add_child(add)
	_hint("Cada pestaña muestra los elementos que tengan su \"página\" (sección Comportamiento de cada elemento). Haz clic en una pestaña del lienzo para editarla: lo que agregues irá a esa página.")
	_title("Disposición de las pestañas")
	var lay := str(ed.get_prop(el, "tab_layout", "horizontal"))
	var ob := OptionButton.new()
	var lays := [["horizontal", "Horizontal (de izquierda a derecha)"], ["vertical", "Vertical (de arriba a abajo)"], ["grid", "Cuadrícula"], ["custom", "Libre (cada pestaña donde quieras)"]]
	for k in lays.size():
		ob.add_item(lays[k][1])
		if lays[k][0] == lay:
			ob.select(k)
	ob.item_selected.connect(func(k):
		_setp(el, "tab_layout", lays[k][0], true)
		rebuild.call_deferred())
	_row("Disposición", ob)
	if lay == "grid":
		_row("Columnas", _num(el, "tab_columns", 2, 1, 20, 1))
	if lay in ["horizontal", "vertical", "grid"]:
		_row("", _check(el, "tab_fill", true, "Estirar las pestañas para llenar el elemento"))
		_opt(el, "tab_align", "Alinear", [["start", "Al inicio"], ["center", "Al centro"], ["end", "Al final"]], "center")
		var ts: Array = ed.get_prop(el, "tab_size", [220, 70])
		var tw := _spin(float(ts[0]), 1, 4000, 1)
		var th := _spin(float(ts[1]), 1, 4000, 1)
		var set_ts := func(_v): _setp(el, "tab_size", [tw.value, th.value], true)
		tw.value_changed.connect(set_ts)
		th.value_changed.connect(set_ts)
		var hb := HBoxContainer.new()
		hb.add_child(tw)
		hb.add_child(th)
		_row("Tamaño (si no se estiran)", hb)
	if lay == "custom":
		_hint("Libre: pon cada pestaña con X, Y, Ancho y Alto en % del rectángulo del elemento Pestañas (0–100). Ej.: una columna a la izquierda y otra arriba, o un círculo.")
		for i in items.size():
			var it: Dictionary = items[i]
			var n := items.size()
			var hbox := HBoxContainer.new()
			var lbl := Label.new()
			lbl.text = str(it.get("text", "")).left(10)
			lbl.custom_minimum_size.x = 70
			lbl.clip_text = true
			hbox.add_child(lbl)
			var defs := {"x": 100.0 * i / maxf(n, 1), "y": 0.0, "w": 100.0 / maxf(n, 1), "h": 100.0}
			for k in ["x", "y", "w", "h"]:
				var sp := _spin(float(it.get(k, defs[k])), -500, 500, 0.5)
				sp.prefix = {"x": "X", "y": "Y", "w": "An", "h": "Al"}[k]
				sp.suffix = "%"
				sp.tooltip_text = {"x": "Posición horizontal (%)", "y": "Posición vertical (%)", "w": "Ancho (%)", "h": "Alto (%)"}[k]
				sp.value_changed.connect(func(v):
					it[k] = v
					_setp(el, "tabs", items.duplicate(true), true))
				hbox.add_child(sp)
			add_child(hbox)
		var preset := MenuButton.new()
		preset.text = "Colocar automáticamente…"
		preset.flat = false
		preset.get_popup().add_item("En fila", 0)
		preset.get_popup().add_item("En columna", 1)
		preset.get_popup().add_item("En diagonal (escalera)", 2)
		preset.get_popup().add_item("En círculo", 3)
		preset.get_popup().id_pressed.connect(func(modo):
			var n := items.size()
			for i in n:
				var it: Dictionary = items[i]
				match modo:
					0: it.merge({"x": 100.0 * i / n, "y": 0.0, "w": 100.0 / n * 0.95, "h": 100.0}, true)
					1: it.merge({"x": 0.0, "y": 100.0 * i / n, "w": 100.0, "h": 100.0 / n * 0.9}, true)
					2: it.merge({"x": 100.0 * i / n * 0.6, "y": 100.0 * i / n, "w": 40.0, "h": 100.0 / n * 0.9}, true)
					3:
						var a := TAU * i / n - PI / 2
						it.merge({"x": 50.0 + cos(a) * 38.0 - 12.0, "y": 50.0 + sin(a) * 38.0 - 10.0, "w": 24.0, "h": 20.0}, true)
			_setp(el, "tabs", items.duplicate(true), true)
			rebuild.call_deferred())
		_row("", preset)
	_row("Pestaña inicial", _num(el, "value", 0, 0, 50, 1))
	_opt(el, "tab_anim", "Animación", [["slide", "Deslizar (de lado; en vertical, de arriba/abajo)"], ["slide_v", "Deslizar de arriba/abajo"], ["fade", "Fundido"], ["none", "Ninguna"]], "slide")
	_row("Duración (s)", _num(el, "tab_anim_time", 0.2, 0.0, 3.0, 0.05))
	_row("", _check(el, "switch_keys", true, "Cambiar con LB / RB y Q / E"))
	_title("Mando y teclado")
	_row("", _check(el, "tab_levels", true, "Navegar por niveles: primero las pestañas, luego sus opciones"))
	_hint("Por niveles: con ↑↓←→ te mueves por las pestañas (sale un cuadro en la que estás encima). Al pulsarla (action_z / Enter) entras a sus opciones y solo te mueves por ellas hasta pulsar el botón de volver, que te regresa a las pestañas. El ratón funciona siempre.")
	var acciones := ["action_x", "ui_cancel"]
	for prop in ProjectSettings.get_property_list():
		var nm: String = prop.name
		if nm.begins_with("input/") and not nm.substr(6) in acciones:
			acciones.append(nm.substr(6))
	var cur := str(ed.get_prop(el, "tab_back_action", "action_x"))
	if not cur in acciones:
		acciones.push_front(cur)
	var ob2 := OptionButton.new()
	for a in acciones:
		ob2.add_item(a)
	ob2.select(acciones.find(cur))
	ob2.item_selected.connect(func(k): _setp(el, "tab_back_action", acciones[k], false))
	_row("Volver a las pestañas con", ob2)
	_row("Cuadro de foco", _color_field(el, "focus_color", "#ffffff"))

func _rename_page(old: String, new_name: String) -> void:
	if old == "":
		return
	for e in ed.elements():
		if str(e.get("page", "")) == old:
			e["page"] = new_name

func _page_field(el: Dictionary) -> void:
	var pages: Array = ed.all_pages()
	if pages.is_empty():
		return
	var o := OptionButton.new()
	o.add_item("(siempre visible)")
	var cur := str(el.get("page", ""))
	for i in pages.size():
		o.add_item(pages[i])
		if pages[i] == cur:
			o.select(i + 1)
	o.item_selected.connect(func(i):
		ed.begin_change()
		if i == 0: el.erase("page")
		else: el["page"] = pages[i - 1]
		ed.end_change()
		ed.refresh(true, false))
	_row("Página", o)

func _navigation(el: Dictionary) -> void:
	_title("Al pulsar: ir a otro menú")
	_row("Ir a menú", _path_field(str(ed.get_prop(el, "goto", "")), "*.json", func(p): _setp(el, "goto", p, false)))
	_opt(el, "transition", "Transición", TRANSITIONS, "left")
	_hint("Al volver (botón con acción \"back\", Esc o B) se hace la transición al revés automáticamente. Sin código.")

func _animations(el: Dictionary, type: String) -> void:
	_title("Animaciones")
	_opt(el, "anim_in", "Entrada", IN_KINDS, "none")
	_row("Retraso (s)", _num(el, "anim_in_delay", 0.0, 0.0, 10.0, 0.05))
	_row("Duración (s)", _num(el, "anim_in_time", 0.35, 0.05, 5.0, 0.05))
	_opt(el, "anim_out", "Salida", OUT_KINDS, "reverse")
	_row("Duración salida", _num(el, "anim_out_time", float(ed.data.get("anim_out_time", 0.25)), 0.05, 5.0, 0.05))
	if type in INTERACTIVE:
		_opt(el, "anim_hover", "Al pasar/enfocar", [["none", "Nada"], ["grow", "Crecer"], ["shrink", "Encoger"],
			["lift", "Elevar"], ["bright", "Brillar"], ["shake", "Temblar"], ["wiggle", "Menear"]], "none")
	if type in ["button", "toggle"]:
		_opt(el, "anim_press", "Al pulsar", [["punch", "Golpe"], ["squash", "Estirar"], ["none", "Nada"]], "punch")
	_opt(el, "anim_idle", "En reposo", [["none", "Nada"], ["pulse", "Latir"], ["float", "Flotar"],
		["sway", "Balancear"], ["spin", "Girar siempre"], ["blink", "Parpadear"]], "none")
	_row("Velocidad reposo", _num(el, "anim_idle_speed", 1.0, 0.1, 10.0, 0.1))
	_row("", _check(el, "fixed", type == "scene", "Fijo al cambiar de menú"))
	_hint("Los elementos fijos (p. ej. el fondo 3D) se quedan quietos cuando este menú se va o vuelve con una transición.")
	_hint("\"Animar\" en la barra muestra la entrada aquí. Las de pasar, pulsar y las transiciones se ven con \"Probar\".")

func _sounds(el: Dictionary, type: String) -> void:
	_title("Sonidos")
	_hint("Vacío = el sonido general del menú (clic en un espacio vacío del lienzo para configurarlo).")
	var main := {"toggle": "toggle", "slider": "slider"}.get(type, "press")
	var main_label := {"toggle": "Al cambiar", "slider": "Al mover"}.get(type, "Al pulsar")
	for ev in [[main, main_label], ["hover", "Al pasar/enfocar"]]:
		var key: String = "sound_" + ev[0]
		var cur := str(el.get(key, ""))
		_row(ev[1], _path_field("" if cur == "-" else cur, AUDIO_FILTERS, func(p):
			ed.begin_change()
			if p == "": el.erase(key)
			else: el[key] = p
			ed.end_change()))
	var mute := CheckBox.new()
	mute.text = "Sin sonido"
	mute.button_pressed = str(el.get("sound_" + main, "")) == "-"
	mute.toggled.connect(func(v):
		ed.begin_change()
		for k in ["sound_" + main, "sound_hover"]:
			if v: el[k] = "-"
			elif str(el.get(k, "")) == "-": el.erase(k)
		ed.end_change()
		rebuild())
	_row("", mute)


## «Dentro de la lista»: la fila se coloca sola dentro de una Lista con scroll.
func _in_list_field(el: Dictionary) -> void:
	var listas := [""]
	for e in ed.elements():
		if str(e.get("type", "")) == "list":
			listas.append(str(e.get("id", "")))
	if listas.size() == 1:
		return
	var cur := str(ed.get_prop(el, "in_list", ""))
	var o := OptionButton.new()
	for l in listas:
		o.add_item("(ninguna)" if l == "" else l)
	o.select(maxi(0, listas.find(cur)))
	o.item_selected.connect(func(i):
		_setp(el, "in_list", listas[i], true)
		ed.refresh_list()
		rebuild.call_deferred())
	_row("Dentro de la lista", o)
	_hint("Las filas se ordenan según su orden en la lista de elementos (súbelas o bájalas allí). Su página es la de la lista.")

func _list_editor(el: Dictionary) -> void:
	_title("Lista con scroll")
	_hint("Mete aquí las opciones de una pestaña: se ponen una debajo de otra, con scroll (rueda, mando o teclado) y un cuadro de color debajo de la opción seleccionada. Ponle la página de la pestaña en «Comportamiento».")
	_row("Alto de cada fila", _num(el, "row_height", 70, 10, 1000, 1))
	_row("Separación", _num(el, "row_spacing", 4, 0, 200, 1))
	_row("Margen interior", _num(el, "list_padding", 8, 0, 200, 1))
	_row("Margen del texto", _num(el, "row_text_padding", 16, 0, 200, 1))
	_row("Fondo", _color_field(el, "bg_color", "#262626"))
	_row("Esquinas", _num(el, "radius", 0, 0, 200, 1))
	_title("Cuadro de la opción seleccionada")
	_row("Color", _color_field(el, "highlight_color", "#e01e00"))
	_row("", _check(el, "highlight_full_width", true, "De lado a lado"))
	_row("Duración del movimiento", _num(el, "highlight_time", 0.12, 0.0, 2.0, 0.01))
	_row("Opacidad sin foco", _num(el, "highlight_idle_alpha", 0.0, 0.0, 1.0, 0.05))
	_hint("Opacidad sin foco: cómo se ve el cuadro cuando estás en las pestañas (0 = oculto). Para usar tu sprite, ponlo en Sprites → Resalte.")
	_row("Margen 9-slice del resalte", _num(el, "highlight_margin", 0, 0, 512, 1))
	_title("Barra de scroll")
	_row("", _check(el, "scrollbar", true, "Mostrar barra"))
	_row("Ancho", _num(el, "scrollbar_width", 6, 1, 100, 1))
	_row("Color", _color_field(el, "scrollbar_color", "#ffffff66"))
	var add := MenuButton.new()
	add.text = "Agregar fila…"
	add.flat = false
	add.icon = get_theme_icon("Add", "EditorIcons")
	var tipos := [["selector", "Selector < >"], ["toggle", "Interruptor (texto ON/OFF)"], ["button", "Botón"], ["slider", "Barra"], ["dropdown", "Desplegable"], ["label", "Texto (título de sección)"]]
	for k in tipos.size():
		add.get_popup().add_item(tipos[k][1], k)
	add.get_popup().id_pressed.connect(func(k):
		var t: String = tipos[k][0]
		var extra := {"in_list": str(el.get("id", ""))}
		if t == "toggle":
			extra["toggle_style"] = "text"
			extra["text"] = "Opción"
		elif t == "selector":
			extra["text"] = "Opción"
		elif t == "button":
			extra["text"] = "Opción"
			extra["bg_color"] = ""
		ed.call_deferred("add_element", t, null, extra))
	_row("", add)
