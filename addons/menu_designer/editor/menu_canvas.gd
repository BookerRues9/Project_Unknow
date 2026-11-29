@tool
extends Control
## Lienzo del editor: muestra el menú en la resolución elegida y permite
## seleccionar, mover y redimensionar elementos con el ratón.

const HANDLE := 10.0
const SNAP := 10.0

var ed # menu_editor.gd
var menu: UIMenu
var frame := Control.new()
var overlay := Control.new()
var resolution := Vector2(1920, 1080)
var zoom := 1.0          # zoom efectivo (fit_zoom * user_zoom)
var fit_zoom := 1.0      # zoom que hace caber toda la resolución
var user_zoom := 1.0     # 1.0 = ajustado a la ventana; 2.0 = el doble de cerca
var pan := Vector2.ZERO  # desplazamiento manual de la vista (píxeles del lienzo)
var frame_pos := Vector2.ZERO
var show_grid := true
var snap := true

const ZOOM_MIN := 0.2
const ZOOM_MAX := 8.0
const ZOOM_PASO := 1.1   # cuánto acerca/aleja cada muesca de la rueda

enum { NONE, MOVE, RESIZE }
var _mode := NONE
var _drag_start := Vector2.ZERO
var _orig_offset := Vector2.ZERO
var _orig_size := Vector2.ZERO
var _changed := false
var _panning := false
var _pan_start := Vector2.ZERO
var _pan_orig := Vector2.ZERO

func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	menu = UIMenu.new()
	menu.editor_mode = true
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(menu)
	# Capa encima del menú para cuadrícula, contornos y selección
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()

func set_resolution(r: Vector2) -> void:
	resolution = r
	reset_view()

func reset_view() -> void:
	user_zoom = 1.0
	pan = Vector2.ZERO
	_fit()

## Acerca/aleja manteniendo fijo el punto del menú que está bajo 'focus'.
func _zoom_at(factor: float, focus: Vector2) -> void:
	var mp := to_menu(focus)  # punto del menú bajo el cursor ANTES de cambiar
	user_zoom = clampf(user_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	var avail := size - Vector2(40, 40)
	if avail.x > 0 and avail.y > 0:
		fit_zoom = min(avail.x / resolution.x, avail.y / resolution.y)
	var z := fit_zoom * user_zoom
	var centered := ((size - resolution * z) * 0.5).floor()
	pan = focus - mp * z - centered  # recolocamos para que 'mp' siga bajo el cursor
	_fit()

func _fit() -> void:
	var avail := size - Vector2(40, 40)
	if avail.x <= 0 or avail.y <= 0:
		return
	fit_zoom = min(avail.x / resolution.x, avail.y / resolution.y)
	zoom = fit_zoom * user_zoom
	var disp := resolution * zoom
	frame_pos = ((size - disp) * 0.5).floor() + pan
	frame.position = frame_pos
	frame.size = disp
	menu.position = Vector2.ZERO
	menu.size = resolution
	menu.scale = Vector2(zoom, zoom)
	_update_safe_area()
	overlay.size = size
	if not menu.data.is_empty():
		menu.relayout()
	if ed:
		ed._update_status()
	queue_redraw()

func _update_safe_area() -> void:
	# Simula el notch de los móviles para ver si algo queda tapado
	if "mobile" in menu.preview_tags:
		var inset := 0.04
		if resolution.x >= resolution.y:
			menu.preview_safe_area = Rect2(resolution.x * inset, 0, resolution.x * (1 - inset * 2), resolution.y)
		else:
			menu.preview_safe_area = Rect2(0, resolution.y * inset, resolution.x, resolution.y * (1 - inset * 2))
	else:
		menu.preview_safe_area = Rect2()

func refresh(rebuild: bool = true) -> void:
	_update_safe_area()
	if rebuild:
		menu.set_data(ed.data)
	else:
		menu.data = ed.data
		menu.relayout()
	queue_redraw()

func to_menu(p: Vector2) -> Vector2:
	return (p - frame_pos) / zoom

func to_canvas(p: Vector2) -> Vector2:
	return p * zoom + frame_pos

# ------------------------------------------------------------------ dibujo

func _draw() -> void:
	var bg := get_theme_color("dark_color_2", "Editor")
	draw_rect(Rect2(Vector2.ZERO, size), bg.darkened(0.3))
	draw_rect(Rect2(frame_pos, resolution * zoom), Color.BLACK)
	# Indicador de zoom y ayuda rápida (esquina inferior izquierda)
	var font := get_theme_default_font()
	var hint := "Zoom %d%%   ·   rueda: acercar   ·   botón central: mover   ·   Ctrl+0: ajustar" % roundi(user_zoom * 100.0)
	draw_string(font, Vector2(8, size.y - 8), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.4))
	overlay.queue_redraw()

func _draw_overlay() -> void:
	var fr := Rect2(frame_pos, resolution * zoom)
	if show_grid:
		_draw_grid(fr)
	# Zona segura simulada
	if menu.preview_safe_area.has_area():
		var sa := Rect2(to_canvas(menu.preview_safe_area.position), menu.preview_safe_area.size * zoom)
		var col := Color(1, 0.3, 0.3, 0.12)
		if resolution.x >= resolution.y:
			overlay.draw_rect(Rect2(fr.position, Vector2(sa.position.x - fr.position.x, fr.size.y)), col)
			overlay.draw_rect(Rect2(Vector2(sa.end.x, fr.position.y), Vector2(fr.end.x - sa.end.x, fr.size.y)), col)
		else:
			overlay.draw_rect(Rect2(fr.position, Vector2(fr.size.x, sa.position.y - fr.position.y)), col)
			overlay.draw_rect(Rect2(Vector2(fr.position.x, sa.end.y), Vector2(fr.size.x, fr.end.y - sa.end.y)), col)
	overlay.draw_rect(fr, Color(1, 1, 1, 0.35), false, 1.0)

	# Contorno tenue de todos los elementos
	for id in menu.rects:
		if not menu.nodes.has(id) or not menu.nodes[id].visible:
			continue
		var r: Rect2 = menu.rects[id]
		overlay.draw_rect(Rect2(to_canvas(r.position), r.size * zoom), Color(1, 1, 1, 0.12), false, 1.0)

	var el: Dictionary = ed.get_selected()
	if el.is_empty() or not menu.rects.has(ed.selected_id):
		return
	var r: Rect2 = menu.rects[ed.selected_id]
	var cr := Rect2(to_canvas(r.position), r.size * zoom)
	var accent := get_theme_color("accent_color", "Editor")
	overlay.draw_rect(cr, accent, false, 2.0)
	overlay.draw_rect(Rect2(cr.end - Vector2(HANDLE, HANDLE), Vector2(HANDLE, HANDLE)), accent)
	# Ancla: punto de la pantalla al que está "pegado" el elemento
	var anchor := UIMenu._vec(ed.get_prop(el, "anchor", [0.5, 0.5]), Vector2(0.5, 0.5))
	var area := menu.layout_area
	var ap := to_canvas(area.position + anchor * area.size)
	var ep := cr.position + anchor * cr.size
	overlay.draw_dashed_line(ap, ep, Color(accent, 0.7), 1.0, 4.0)
	var d := 7.0
	overlay.draw_colored_polygon(PackedVector2Array([ap + Vector2(0, -d), ap + Vector2(d, 0), ap + Vector2(0, d), ap + Vector2(-d, 0)]), Color.ORANGE)
	var font := get_theme_default_font()
	overlay.draw_string(font, cr.position + Vector2(0, -6), "%s  %d×%d" % [ed.selected_id, r.size.x, r.size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent)

func _draw_grid(fr: Rect2) -> void:
	var step := 100.0 * menu.layout_scale * zoom
	if step < 8:
		return
	var c := Color(1, 1, 1, 0.04)
	var center := fr.get_center()
	var x := center.x
	while x < fr.end.x:
		overlay.draw_line(Vector2(x, fr.position.y), Vector2(x, fr.end.y), c)
		x += step
	x = center.x - step
	while x > fr.position.x:
		overlay.draw_line(Vector2(x, fr.position.y), Vector2(x, fr.end.y), c)
		x -= step
	var y := center.y
	while y < fr.end.y:
		overlay.draw_line(Vector2(fr.position.x, y), Vector2(fr.end.x, y), c)
		y += step
	y = center.y - step
	while y > fr.position.y:
		overlay.draw_line(Vector2(fr.position.x, y), Vector2(fr.end.x, y), c)
		y -= step
	overlay.draw_line(Vector2(center.x, fr.position.y), Vector2(center.x, fr.end.y), Color(1, 1, 1, 0.1))
	overlay.draw_line(Vector2(fr.position.x, center.y), Vector2(fr.end.x, center.y), Color(1, 1, 1, 0.1))

# ------------------------------------------------------------------ ratón y teclado

func _hit(p: Vector2) -> String:
	var mp := to_menu(p)
	var best := ""
	var best_z := -999999
	var i := 0
	for el in ed.data.get("elements", []):
		var id = el.get("id", "")
		if menu.rects.has(id) and menu.rects[id].has_point(mp) and menu.nodes.has(id) and menu.nodes[id].visible:
			var z := int(ed.get_prop(el, "z", 0)) * 10000 + i
			if z >= best_z:
				best_z = z
				best = id
		i += 1
	return best

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_at(ZOOM_PASO, event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_at(1.0 / ZOOM_PASO, event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			# Botón central: arrastrar para mover la vista
			if event.pressed:
				grab_focus()
				_panning = true
				_pan_start = event.position
				_pan_orig = pan
				mouse_default_cursor_shape = Control.CURSOR_DRAG
			else:
				_panning = false
				mouse_default_cursor_shape = Control.CURSOR_ARROW
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab_focus()
				_press(event.position)
			else:
				if _mode != NONE and _changed:
					ed.end_change()
				_mode = NONE
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var id := _hit(event.position)
			if id != "":
				ed.select(id)
				ed.show_context_menu(get_screen_position() + event.position)
			accept_event()
	elif event is InputEventMouseMotion:
		if _panning:
			pan = _pan_orig + (event.position - _pan_start)
			_fit()
			accept_event()
		elif _mode != NONE:
			_drag(event.position, event.alt_pressed)
			accept_event()
		else:
			var el: Dictionary = ed.get_selected()
			if not el.is_empty() and menu.rects.has(ed.selected_id):
				var r: Rect2 = menu.rects[ed.selected_id]
				var cr := Rect2(to_canvas(r.position), r.size * zoom)
				var h := Rect2(cr.end - Vector2(HANDLE, HANDLE), Vector2(HANDLE, HANDLE) * 1.6)
				mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE if h.has_point(event.position) else Control.CURSOR_ARROW
	elif event is InputEventKey and event.pressed:
		if _key(event):
			accept_event()

func _press(p: Vector2) -> void:
	var el: Dictionary = ed.get_selected()
	if not el.is_empty() and menu.rects.has(ed.selected_id):
		var r: Rect2 = menu.rects[ed.selected_id]
		var cr := Rect2(to_canvas(r.position), r.size * zoom)
		var h := Rect2(cr.end - Vector2(HANDLE, HANDLE), Vector2(HANDLE, HANDLE) * 1.6)
		if h.has_point(p):
			_start(p, RESIZE)
			return
	var id := _hit(p)
	ed.select(id)
	if id != "":
		var hit_el: Dictionary = ed.find(id)
		if hit_el.get("type") == "tabs":
			# Clic en una pestaña: ver esa página
			var local: Vector2 = to_menu(p) - menu.rects[id].position
			for b in menu.nodes[id].get_children():
				if b.get_rect().has_point(local):
					ed.set_editor_page(id, str(b.get_meta("page", "")))
		_start(p, MOVE)

func _start(p: Vector2, mode: int) -> void:
	var el: Dictionary = ed.get_selected()
	_mode = mode
	_drag_start = p
	_changed = false
	_orig_offset = UIMenu._vec(ed.get_prop(el, "offset", [0, 0]), Vector2.ZERO)
	_orig_size = UIMenu._vec(ed.get_prop(el, "size", [300, 80]), Vector2(300, 80))
	ed.begin_change()

func _drag(p: Vector2, no_snap: bool) -> void:
	var el: Dictionary = ed.get_selected()
	if el.is_empty():
		return
	var delta_px := (p - _drag_start) / zoom          # píxeles de la resolución
	var delta_ref := delta_px / menu.layout_scale      # unidades de referencia
	var do_snap := snap and not no_snap
	if _mode == MOVE:
		var o := _orig_offset + delta_ref
		if do_snap:
			o = o.snapped(Vector2(SNAP, SNAP))
		ed.set_prop(el, "offset", [o.x, o.y])
	elif _mode == RESIZE:
		var mode: Array = ed.get_prop(el, "size_mode", ["px", "px"])
		var anchor := UIMenu._vec(ed.get_prop(el, "anchor", [0.5, 0.5]), Vector2(0.5, 0.5))
		var s := _orig_size
		for axis in 2:
			var d: float = delta_ref[axis] if mode[axis] == "px" else delta_px[axis] / menu.layout_area.size[axis] * 100.0
			s[axis] = max(_orig_size[axis] + d, 4.0 if mode[axis] == "px" else 0.5)
		if do_snap:
			for axis in 2:
				s[axis] = snappedf(s[axis], SNAP if mode[axis] == "px" else 0.5)
		# Mantener fija la esquina superior izquierda aunque el ancla no esté en 0,0
		var grow := Vector2.ZERO
		for axis in 2:
			var old_px: float = _orig_size[axis] * menu.layout_scale if mode[axis] == "px" else _orig_size[axis] / 100.0 * menu.layout_area.size[axis]
			var new_px: float = s[axis] * menu.layout_scale if mode[axis] == "px" else s[axis] / 100.0 * menu.layout_area.size[axis]
			grow[axis] = (new_px - old_px) * anchor[axis] / menu.layout_scale
		var o := _orig_offset + grow
		ed.set_prop(el, "size", [s.x, s.y])
		ed.set_prop(el, "offset", [o.x, o.y])
	_changed = true
	refresh(false)
	ed.inspector_sync()

func _key(e: InputEventKey) -> bool:
	var el: Dictionary = ed.get_selected()
	var ctrl := e.ctrl_pressed or e.meta_pressed
	if ctrl:
		match e.keycode:
			KEY_Z:
				if e.shift_pressed: ed.redo()
				else: ed.undo()
				return true
			KEY_Y:
				ed.redo(); return true
			KEY_S:
				ed.save(); return true
			KEY_D:
				ed.duplicate_selected(); return true
			KEY_0:
				reset_view(); return true
		return false
	match e.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			ed.delete_selected(); return true
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			if el.is_empty():
				return false
			var step := 10.0 if e.shift_pressed else 1.0
			var dir := Vector2.ZERO
			match e.keycode:
				KEY_LEFT: dir.x = -step
				KEY_RIGHT: dir.x = step
				KEY_UP: dir.y = -step
				KEY_DOWN: dir.y = step
			ed.begin_change()
			var o := UIMenu._vec(ed.get_prop(el, "offset", [0, 0]), Vector2.ZERO) + dir
			ed.set_prop(el, "offset", [o.x, o.y])
			ed.end_change()
			refresh(false)
			ed.inspector_sync()
			return true
	return false

# ------------------------------------------------------------------ arrastrar archivos

func _can_drop_data(_at: Vector2, d) -> bool:
	return d is Dictionary and d.get("type") == "files"

func _drop_data(at: Vector2, d) -> void:
	var mp := to_menu(at)
	for f in d.files:
		var ext: String = f.get_extension().to_lower()
		if ext in ["png", "jpg", "jpeg", "webp", "svg", "bmp", "tga"]:
			ed.add_element("image", mp, {"texture": f})
		elif ext in ["tscn", "scn", "glb", "gltf"]:
			ed.add_element("scene", null, {"scene": f})
		elif ext == "tres" and load(f) is SpriteFrames:
			ed.add_element("image", mp, {"texture": f, "size": [256, 256]})
		elif ext in ["ttf", "otf", "woff", "woff2"]:
			var el: Dictionary = ed.get_selected()
			if not el.is_empty():
				ed.begin_change()
				ed.set_prop(el, "font", f)
				ed.end_change()
				refresh()
		mp += Vector2(30, 30)
