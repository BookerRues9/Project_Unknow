@tool
extends HSplitContainer
## Pestaña FX > Shaders: biblioteca, código con vista previa en vivo y parámetros.

const LIB_SCREEN := "res://addons/fx_lab/shaders/pantalla"
const LIB_SPRITE := "res://addons/fx_lab/shaders/sprite"
const MY_DIR := "res://assets/shaders/fx"
const MAT_DIR := "res://assets/shaders/fx/materiales"

var logger # FXLogger (captura errores de compilación)

var _tree: Tree
var _code: CodeEdit
var _error: Label
var _file_label: Label
var _params: VBoxContainer
var _desc: Label
var _actions: VBoxContainer
var _preview: SubViewport
var _world3d: Node3D
var _user_scene: Node
var _cam: Camera3D
var _orbit := true
var _orbit_t := 0.0
var _sprite_root: Node2D
var _sprite: Sprite2D
var _fx_layer: CanvasLayer
var _fx_rect: ColorRect
var _scene_pick: OptionButton
var _mat := ShaderMaterial.new()
var _path := ""
var _kind := "pantalla"
var _dirty := false
var _timer: Timer
var _uniform_sig := ""
var _last_error_line := -1
var _file_dlg: EditorFileDialog
var _file_cb: Callable

func _ready() -> void:
	name = "Shaders"
	_build()
	_refresh_tree()
	_open(LIB_SCREEN.path_join("crt.gdshader"))

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _cam == null:
		return
	if _orbit and _user_scene == null:
		_orbit_t += delta * 0.25
		_cam.position = Vector3(sin(_orbit_t) * 7.0, 3.0, cos(_orbit_t) * 7.0)
		_cam.look_at(Vector3(0, 0.8, 0))

# ================================================================== interfaz

func _icon(n: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(n, "EditorIcons")

func _btn(text: String, icon: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	if icon != "":
		b.icon = _icon(icon)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b

func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	# --- izquierda: biblioteca
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 230
	add_child(left)
	var lt := Label.new()
	lt.text = "Biblioteca"
	left.add_child(lt)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_selected.connect(_on_tree_selected)
	left.add_child(_tree)
	var nb := HFlowContainer.new()
	nb.add_child(_btn("Nuevo de pantalla", "Add", func(): _new_from(LIB_SCREEN.path_join("plantilla_pantalla.gdshader"), "efecto_pantalla"), "Crea un shader nuevo en %s desde la plantilla" % MY_DIR))
	nb.add_child(_btn("Nuevo de sprite", "Add", func(): _new_from(LIB_SPRITE.path_join("plantilla_sprite.gdshader"), "efecto_sprite")))
	nb.add_child(_btn("Duplicar", "Duplicate", func(): if _path != "": _new_from(_path, _path.get_file().get_basename()), "Copia este shader a %s para editarlo" % MY_DIR))
	left.add_child(nb)

	# --- centro: vista previa + código
	var right_split := HSplitContainer.new()
	right_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right_split)
	var center := VSplitContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_split.add_child(center)

	var pv := VBoxContainer.new()
	pv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(pv)
	var pbar := HBoxContainer.new()
	pbar.add_child(_lbl("Vista previa:"))
	_scene_pick = OptionButton.new()
	_scene_pick.add_item("Sala de prueba 3D")
	_scene_pick.add_item("Elegir escena del proyecto…")
	_scene_pick.item_selected.connect(func(i):
		if i == 0:
			_set_user_scene("")
		elif i == 1:
			_pick_file(["*.tscn", "*.scn"], func(p): _set_user_scene(p))
		else:
			_set_user_scene(_scene_pick.get_item_metadata(i)))
	pbar.add_child(_scene_pick)
	var orbit := CheckBox.new()
	orbit.text = "Girar cámara"
	orbit.button_pressed = true
	orbit.toggled.connect(func(v): _orbit = v)
	pbar.add_child(orbit)
	pbar.add_child(_btn("Imagen del sprite…", "Image", func(): _pick_file(["*.png", "*.webp", "*.svg", "*.jpg"], func(p): _sprite.texture = load(p)), "Para efectos de sprite: elige la imagen de prueba (o arrástrala a la vista previa)"))
	pv.add_child(pbar)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(320, 200)
	svc.set_drag_forwarding(Callable(), _can_drop_preview, _drop_preview)
	pv.add_child(svc)
	_preview = SubViewport.new()
	_preview.own_world_3d = true
	_preview.handle_input_locally = false
	_preview.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(_preview)
	_build_test_world()

	var cv := VBoxContainer.new()
	cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(cv)
	var cbar := HBoxContainer.new()
	_file_label = Label.new()
	_file_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_label.clip_text = true
	cbar.add_child(_file_label)
	cbar.add_child(_btn("Guardar", "Save", save, "Ctrl+S. Los shaders de la biblioteca se guardan como copia en %s" % MY_DIR))
	cbar.add_child(_btn("Abrir en Godot", "Shader", func():
		if _path != "" and not _path.begins_with("res://addons/fx_lab/"):
			EditorInterface.edit_resource(load(_path)), "Abre el archivo en el editor de shaders de Godot (con autocompletado). Los cambios se ven aquí también."))
	cv.add_child(cbar)
	_code = CodeEdit.new()
	_code.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code.gutters_draw_line_numbers = true
	_code.indent_automatic = true
	_code.auto_brace_completion_enabled = true
	_code.highlight_current_line = true
	_code.draw_tabs = false
	_code.minimap_draw = true
	_code.minimap_width = 60
	_code.syntax_highlighter = preload("shader_highlighter.gd").create()
	var et := EditorInterface.get_editor_theme()
	_code.add_theme_font_override("font", et.get_font("source", "EditorFonts"))
	_code.add_theme_font_size_override("font_size", et.get_font_size("source_size", "EditorFonts"))
	_code.text_changed.connect(_on_code_changed)
	_code.gui_input.connect(_on_code_input)
	cv.add_child(_code)
	_error = Label.new()
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_error)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.35
	_timer.timeout.connect(_compile)
	add_child(_timer)

	# --- derecha: parámetros y acciones
	var rs := ScrollContainer.new()
	rs.custom_minimum_size.x = 330
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_split.add_child(rs)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(rv)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.modulate = Color(1, 1, 1, 0.75)
	rv.add_child(_desc)
	rv.add_child(_section("Parámetros"))
	_params = VBoxContainer.new()
	rv.add_child(_params)
	rv.add_child(_section("Usar en el juego"))
	_actions = VBoxContainer.new()
	rv.add_child(_actions)

	_file_dlg = EditorFileDialog.new()
	_file_dlg.access = EditorFileDialog.ACCESS_RESOURCES
	_file_dlg.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dlg.file_selected.connect(func(p): if _file_cb.is_valid(): _file_cb.call(p))
	add_child(_file_dlg)

func _lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _section(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	return l

func _hint(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	l.modulate = Color(1, 1, 1, 0.6)
	box.add_child(l)

func _pick_file(filters: Array, cb: Callable) -> void:
	_file_cb = cb
	_file_dlg.clear_filters()
	for f in filters:
		_file_dlg.add_filter(f)
	_file_dlg.popup_file_dialog()

# ================================================================== vista previa

func _build_test_world() -> void:
	_world3d = Node3D.new()
	_preview.add_child(_world3d)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.35, 0.6)
	sm.sky_horizon_color = Color(0.75, 0.6, 0.55)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment = e
	_world3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	_world3d.add_child(sun)
	# suelo a cuadros
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var on := ((x / 8) + (y / 8)) % 2 == 0
			img.set_pixel(x, y, Color(0.75, 0.72, 0.68) if on else Color(0.35, 0.33, 0.38))
	var checker := ImageTexture.create_from_image(img)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = checker
	floor_mat.uv1_scale = Vector3(6, 6, 1)
	floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(24, 24)
	floor.mesh = pm
	floor.material_override = floor_mat
	_world3d.add_child(floor)
	var shapes := [
		[BoxMesh.new(), Vector3(-2.2, 0.5, 0), Color(0.9, 0.25, 0.2)],
		[SphereMesh.new(), Vector3(0, 0.6, -1.5), Color(0.2, 0.55, 0.95)],
		[CylinderMesh.new(), Vector3(2.2, 0.6, 0.2), Color(0.25, 0.8, 0.35)],
		[TorusMesh.new(), Vector3(0.2, 0.35, 1.8), Color(0.95, 0.75, 0.15)],
		[PrismMesh.new(), Vector3(-1.2, 0.6, 2.2), Color(0.7, 0.3, 0.9)],
		[BoxMesh.new(), Vector3(3.5, 1.5, -3.0), Color(0.95, 0.95, 0.95)],
	]
	for s in shapes:
		var mi := MeshInstance3D.new()
		mi.mesh = s[0]
		mi.position = s[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = s[2]
		m.roughness = 0.5
		mi.material_override = m
		_world3d.add_child(mi)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2, 0)
	lamp.light_color = Color(1.0, 0.6, 0.3)
	lamp.light_energy = 2.0
	_world3d.add_child(lamp)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 3, 7)
	_cam.fov = 60
	_world3d.add_child(_cam)
	_cam.current = true

	# 2D para efectos de sprite
	_sprite_root = Node2D.new()
	_sprite_root.visible = false
	_preview.add_child(_sprite_root)
	var bgc := ColorRect.new()
	bgc.color = Color(0.17, 0.16, 0.22)
	bgc.size = Vector2(4000, 4000)
	bgc.position = Vector2(-2000, -2000)
	_sprite_root.add_child(bgc)
	var cam2 := Camera2D.new()
	_sprite_root.add_child(cam2)
	_sprite = Sprite2D.new()
	_sprite.texture = _default_sprite()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(6, 6)
	_sprite_root.add_child(_sprite)

	# capa de efecto de pantalla
	_fx_layer = CanvasLayer.new()
	_preview.add_child(_fx_layer)
	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_fx_layer.add_child(bb)
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.add_child(_fx_rect)

## Muñequito pixel art para probar efectos de sprite.
func _default_sprite() -> Texture2D:
	var rows := [
		"....KKKK....", "...KSSSSK...", "..KSSSSSSK..", "..KSKSSKSK..", "..KSSSSSSK..", "...KSSSSK...",
		"....KKKK....", "..KKBBBBKK..", ".KBBBBBBBBK.", ".KBKBBBBKBK.", ".KSKBBBBKSK.", "..KKBBBBKK..",
		"...KBBKBBK..", "...KBK.KBK..", "...KKK.KKK..", "............"]
	var pal := {"K": Color(0.1, 0.08, 0.15), "S": Color(1.0, 0.8, 0.62), "B": Color(0.25, 0.5, 0.95)}
	var img := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			img.set_pixel(x, y, pal.get(ch, Color(0, 0, 0, 0)))
	return ImageTexture.create_from_image(img)

func _set_user_scene(path: String) -> void:
	if _user_scene:
		_user_scene.queue_free()
		_user_scene = null
	_world3d.visible = path == ""
	_cam.current = true
	if path == "":
		_scene_pick.select(0)
		return
	var ps = load(path)
	if not ps is PackedScene:
		return
	_user_scene = ps.instantiate()
	_preview.add_child(_user_scene)
	_preview.move_child(_user_scene, 0)
	var cams := _user_scene.find_children("*", "Camera3D", true, false)
	if cams.size() > 0:
		cams[0].current = true
	else:
		_world3d.visible = false
		_cam.current = true
	var found := -1
	for i in range(2, _scene_pick.item_count):
		if _scene_pick.get_item_metadata(i) == path:
			found = i
	if found < 0:
		_scene_pick.add_item(path.get_file())
		found = _scene_pick.item_count - 1
		_scene_pick.set_item_metadata(found, path)
	_scene_pick.select(found)

func _can_drop_preview(_p, d) -> bool:
	return d is Dictionary and d.get("type") == "files"

func _drop_preview(_p, d) -> void:
	var f: String = d.files[0]
	var ext := f.get_extension().to_lower()
	if ext in ["png", "webp", "svg", "jpg", "jpeg"]:
		_sprite.texture = load(f)
	elif ext in ["tscn", "scn"]:
		_set_user_scene(f)

func _apply_preview_mode() -> void:
	var screen := _kind == "pantalla"
	_fx_rect.visible = screen
	_fx_rect.material = _mat if screen else null
	_sprite.material = null if screen else _mat
	_sprite_root.visible = not screen
	_world3d.visible = screen and _user_scene == null
	if _user_scene:
		_user_scene.visible = screen

# ================================================================== archivos

func _refresh_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	for group in [["Pantalla completa", [LIB_SCREEN], "pantalla"], ["Sprites / UI", [LIB_SPRITE], "sprite"], ["Mis shaders (%s)" % MY_DIR, [MY_DIR], ""]]:
		var cat := _tree.create_item(root)
		cat.set_text(0, group[0])
		cat.set_selectable(0, false)
		cat.set_custom_color(0, EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
		var list := FXParamUI.list_shaders(group[1])
		list.sort_custom(func(a, b): return a.nombre.naturalnocasecmp_to(b.nombre) < 0)
		for info in list:
			var it := _tree.create_item(cat)
			it.set_text(0, info.nombre)
			it.set_tooltip_text(0, info.desc + "\n" + info.path)
			it.set_metadata(0, info.path)
			it.set_icon(0, _icon("ColorRect" if info.tipo == "pantalla" else "Sprite2D"))
			if info.path == _path:
				it.select(0)
		if list.is_empty():
			var e := _tree.create_item(cat)
			e.set_text(0, "(vacío: usa Nuevo o Duplicar)")
			e.set_selectable(0, false)

func _on_tree_selected() -> void:
	var it := _tree.get_selected()
	if it and it.get_metadata(0):
		_open(it.get_metadata(0))

func _open(path: String, keep_values: Dictionary = {}) -> void:
	if not FileAccess.file_exists(path):
		return
	_path = path
	var info := FXParamUI.shader_info(path)
	_kind = info.tipo
	_desc.text = "%s\n%s" % [info.nombre, info.desc]
	_code.text = FileAccess.get_file_as_string(path)
	_code.clear_undo_history()
	_dirty = false
	_mat = ShaderMaterial.new()
	for k in keep_values:
		_mat.set_shader_parameter(k, keep_values[k])
	_uniform_sig = ""
	_compile()
	_update_title()
	_build_actions()

func _new_from(src: String, base: String) -> void:
	DirAccess.make_dir_recursive_absolute(MY_DIR)
	var name := base
	var n := 1
	while FileAccess.file_exists(MY_DIR.path_join(name + ".gdshader")):
		n += 1
		name = "%s_%d" % [base, n]
	var path := MY_DIR.path_join(name + ".gdshader")
	var code := FileAccess.get_file_as_string(src)
	if src == _path:
		code = _code.text
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(code)
	f.close()
	EditorInterface.get_resource_filesystem().update_file(path)
	var values := {}
	if src == _path and _mat.shader:
		for u in _mat.shader.get_shader_uniform_list():
			var v = _mat.get_shader_parameter(u.name)
			if v != null:
				values[u.name] = v
	_refresh_tree()
	_open(path, values)
	_toast("Creado %s" % path)

func save() -> void:
	if _path == "":
		return
	if _path.begins_with("res://addons/fx_lab/"):
		_new_from(_path, _path.get_file().get_basename())
		return
	var f := FileAccess.open(_path, FileAccess.WRITE)
	f.store_string(_code.text)
	f.close()
	# Actualiza el shader en las escenas abiertas que ya lo usan
	if ResourceLoader.has_cached(_path):
		var sh: Shader = load(_path)
		sh.code = _code.text
	EditorInterface.get_resource_filesystem().update_file(_path)
	_dirty = false
	_update_title()
	_refresh_tree()

func _update_title() -> void:
	var lib := _path.begins_with("res://addons/fx_lab/")
	_file_label.text = "%s%s%s" % [_path.get_file(), " *" if _dirty else "", "   (biblioteca: al guardar se crea una copia tuya)" if lib else ""]

func _on_code_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and (e.ctrl_pressed or e.meta_pressed) and e.keycode == KEY_S:
		save()
		_code.accept_event()

# ================================================================== compilar

func _on_code_changed() -> void:
	_dirty = true
	_update_title()
	_timer.start()

func _compile() -> void:
	var sh := Shader.new()
	var errors := []
	if logger:
		logger.begin()
	sh.code = _code.text
	RenderingServer.get_shader_parameter_list(sh.get_rid())
	if logger:
		errors = logger.end()
	if _last_error_line >= 0 and _last_error_line < _code.get_line_count():
		_code.set_line_background_color(_last_error_line, Color(0, 0, 0, 0))
	_last_error_line = -1
	if not errors.is_empty():
		var e = errors[0]
		_last_error_line = int(e.line) - 1
		if _last_error_line >= 0 and _last_error_line < _code.get_line_count():
			_code.set_line_background_color(_last_error_line, Color(0.8, 0.15, 0.15, 0.35))
		_error.text = "✖ Línea %d: %s   (la vista previa mantiene la última versión que funcionaba)" % [int(e.line), e.msg]
		_error.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
		return
	_error.text = "✔ Compila bien" if not _dirty else "✔ Compila bien (sin guardar)"
	_error.add_theme_color_override("font_color", Color(0.55, 0.9, 0.55))
	if "shader_type canvas_item" in _code.text:
		var k := "pantalla" if "hint_screen_texture" in _code.text else "sprite"
		_kind = k
	_mat.shader = sh
	_apply_preview_mode()
	var sig := ""
	for u in sh.get_shader_uniform_list():
		sig += "%s:%d:%s;" % [u.name, u.type, u.hint_string]
	if sig != _uniform_sig:
		_uniform_sig = sig
		FXParamUI.build_shader(_mat, _params, Callable(), true)
	_build_actions()

# ================================================================== usar en el juego

func _build_actions() -> void:
	for c in _actions.get_children():
		c.queue_free()
	if _kind == "pantalla":
		_actions.add_child(_btn("Agregar a la escena abierta", "Add", _add_to_scene, "Agrega este efecto (con los valores actuales) al nodo ScreenFX de la escena abierta. Si no hay, lo crea."))
		_actions.add_child(_btn("Crear zona con este efecto", "Area3D", _create_zone, "Agrega una ZonaFX3D: el efecto aparece al entrar el jugador"))
		_hint(_actions, "Las capas de tu interfaz (CanvasLayer con número mayor que el del ScreenFX) no reciben el efecto.")
	else:
		_actions.add_child(_btn("Aplicar al nodo seleccionado", "Sprite2D", _apply_to_selected, "Sprite2D, TextureRect, botones, cualquier nodo 2D o de interfaz"))
		_hint(_actions, "Selecciona en tu escena un Sprite2D, AnimatedSprite2D, TextureRect, Button, etc.")
	_actions.add_child(_btn("Guardar material (.tres)", "ShaderMaterial", _save_material, "Guarda el shader con los valores actuales en %s" % MAT_DIR))
	_hint(_actions, "Desde código puedes animar cualquier parámetro:\n  material.set_shader_parameter(\"nombre\", valor)\n  ScreenFX.main.pulse(material, \"intensidad\", 1.0, 0.0, 0.3)")

## Material con el shader del archivo (no el temporal) y los valores actuales.
func _final_material() -> ShaderMaterial:
	if _dirty or (_path.begins_with("res://addons/fx_lab/") and _code.text != FileAccess.get_file_as_string(_path)):
		save()
	var m := ShaderMaterial.new()
	m.shader = load(_path)
	for u in _mat.shader.get_shader_uniform_list():
		var v = _mat.get_shader_parameter(u.name)
		if v != null:
			m.set_shader_parameter(u.name, v)
	return m

func _save_material() -> void:
	var m := _final_material()
	DirAccess.make_dir_recursive_absolute(MAT_DIR)
	var base := _path.get_file().get_basename()
	var p := MAT_DIR.path_join(base + ".tres")
	var n := 1
	while FileAccess.file_exists(p):
		n += 1
		p = MAT_DIR.path_join("%s_%d.tres" % [base, n])
	ResourceSaver.save(m, p)
	EditorInterface.get_resource_filesystem().update_file(p)
	_toast("Material guardado: %s" % p)

func _add_to_scene() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_toast("Abre primero la escena (nivel) donde quieres el efecto.")
		return
	var fx: ScreenFX = null
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is ScreenFX:
			fx = n
			break
	var m := _final_material()
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Agregar efecto de pantalla")
	if fx == null:
		fx = ScreenFX.new()
		fx.name = "EfectosPantalla"
		fx.stack = ScreenFXStack.new()
		ur.add_do_method(root, "add_child", fx, true)
		ur.add_do_method(fx, "set_owner", root)
		ur.add_do_reference(fx)
		ur.add_undo_method(root, "remove_child", fx)
	elif fx.stack == null:
		fx.stack = ScreenFXStack.new()
	ur.add_do_method(fx, "add", m)
	ur.add_undo_method(fx, "remove", m)
	ur.commit_action()
	EditorInterface.mark_scene_as_unsaved()
	_toast("Efecto agregado a \"%s\" en %s. Dale a ▶ para verlo." % [fx.name, root.name])

func _create_zone() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or not root is Node3D:
		_toast("Abre una escena 3D (tu nivel) para crear la zona.")
		return
	var z := ZonaFX3D.new()
	z.name = "ZonaFX"
	z.efecto_pantalla = _final_material()
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Crear ZonaFX3D")
	ur.add_do_method(root, "add_child", z, true)
	ur.add_do_method(z, "set_owner", root)
	ur.add_do_reference(z)
	ur.add_undo_method(root, "remove_child", z)
	ur.commit_action()
	_fix_owner.call_deferred(z, root)
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(z)
	_toast("Zona creada. Muévela y ajusta el tamaño de su forma en la vista 3D.")

func _fix_owner(z: Node, root: Node) -> void:
	for c in z.get_children():
		c.owner = root

func _apply_to_selected() -> void:
	var sel := EditorInterface.get_selection().get_selected_nodes().filter(func(n): return n is CanvasItem)
	if sel.is_empty():
		_toast("Selecciona un Sprite2D, TextureRect o control en tu escena.")
		return
	var m := _final_material()
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Aplicar efecto de sprite")
	for n in sel:
		var mm := m.duplicate()
		ur.add_do_property(n, "material", mm)
		ur.add_undo_property(n, "material", n.material)
	ur.commit_action()
	_toast("Efecto aplicado a %d nodo(s)." % sel.size())

func _toast(t: String) -> void:
	print("FX Lab: ", t)
	if EditorInterface.has_method("get_editor_toaster"):
		EditorInterface.call("get_editor_toaster").push_toast(t)
