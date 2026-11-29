@tool
extends VBoxContainer
## Panel derecho: propiedades del elemento seleccionado o del menú.

var ed # menu_editor.gd
var _sync := []      # Callables que refrescan valores sin reconstruir
var _syncing := false

const ANCHORS := [
	["↖", 0.0, 0.0], ["↑", 0.5, 0.0], ["↗", 1.0, 0.0],
	["←", 0.0, 0.5], ["•", 0.5, 0.5], ["→", 1.0, 0.5],
	["↙", 0.0, 1.0], ["↓", 0.5, 1.0], ["↘", 1.0, 1.0],
]

func rebuild() -> void:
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

func _set_menu(key: String, value) -> void:
	if ed.data.get(key) == value:
		return
	ed.begin_change()
	ed.data[key] = value
	ed.end_change()
	ed.refresh(true)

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
	if type in ["label", "button", "toggle", "input"]:
		_text_field(el, "text", "Texto (clave)" if type != "input" else "Texto guía")
	if type == "dropdown":
		var le := LineEdit.new()
		le.text = ", ".join(PackedStringArray(ed.get_prop(el, "options", [])))
		le.placeholder_text = "clave1, clave2, ..."
		le.text_submitted.connect(func(t): _setp(el, "options", _split(t), true))
		le.focus_exited.connect(func(): _setp(el, "options", _split(le.text), true))
		_row("Opciones (claves)", le)

	# Acción
	if type in ["button", "slider", "toggle", "dropdown", "input"]:
		var a := LineEdit.new()
		a.text = str(el.get("action", ""))
		a.placeholder_text = "ej. jugar, salir, volumen"
		a.text_changed.connect(func(t): el["action"] = t; ed.mark_dirty())
		_row("Acción", a)
		_hint("Nombre que recibirás en la señal action(...) del menú.")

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

	_title("Apariencia")
	if type in ["label", "button", "toggle", "dropdown", "input"]:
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
		_row("Imagen", _path_field(str(ed.get_prop(el, "texture", "")), "*.png,*.svg,*.webp,*.jpg,*.jpeg", func(p): _setp(el, "texture", p, true)))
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
	if type == "dropdown":
		_row("Opción inicial", _num(el, "value", 0, 0, 100, 1))

	_title("Comportamiento")
	_row("", _check(el, "visible", true, "Visible al abrir"))
	if type in ["button", "slider", "toggle", "dropdown", "input"]:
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
	ed.refresh(rebuild)

func _num(el: Dictionary, key: String, def, mn: float, mx: float, step: float) -> SpinBox:
	var sp := _spin(float(ed.get_prop(el, key, def)), mn, mx, step)
	var is_int := typeof(def) == TYPE_INT
	sp.value_changed.connect(func(v): _setp(el, key, int(v) if is_int else v, key in ["min", "max", "step", "value", "nine_patch_margin", "radius", "border_width"]))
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
	cp.popup_closed.connect(func(): _setp(el, key, "#" + cp.color.to_html(cp.color.a < 1.0), true))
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
	cp.popup_closed.connect(func(): cb.call("#" + cp.color.to_html(cp.color.a < 1.0)))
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
