extends CanvasLayer
## Cámara libre de depuración (solo en pruebas). FXLab la crea sola.
## Funciona aunque tu juego se dibuje dentro de un SubViewport (la cámara del
## editor de Godot solo mueve el viewport principal, por eso allí no se movía).
##
##  F7            activar / desactivar
##  Clic derecho  mantener para mirar con el ratón
##  WASD / flechas mover · Q / E bajar / subir · Shift rápido · rueda = velocidad
##  Clic izquierdo seleccionar un objeto (muestra nombre, ruta y posición)
##  P             pausar / continuar el juego
##  T             traer al jugador a donde miras
##  C             copiar la posición (de lo seleccionado o de la cámara)
##  R             volver a donde estaba la cámara del juego
##  F8            sacar captura estilo PS1 (se guarda en user://capturas)

const S_KEY := "fx_lab/camara_libre/tecla"
const CARPETA_CAPTURAS := "user://capturas"
## Resolución vertical de la captura PS1 (el ancho se calcula por proporción).
const ALTO_PS1 := 240
## Niveles de color por canal (menos = más look PS1). 32 = suave, 16 = marcado.
const NIVELES_COLOR := 32

var activa := false
var _vp: Viewport
var _cam: Camera3D
var _cam_previa: Camera3D
var _vel := 6.0
var _giro := Vector2.ZERO
var _mirando := false
var _pausa_previa := false
var _hud: Label
var _info: Label
var _sel: Node
var _caja: MeshInstance3D
var _clic_pendiente := Vector2(-1, -1)
var _t_pendiente := false

func _ready() -> void:
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	_hud = _etiqueta(Color("#80ffe0"))
	_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.position += Vector2(-8, 8)
	raiz.add_child(_hud)
	_info = _etiqueta(Color("#ffe066"))
	_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_info.position += Vector2(-8, -8)
	raiz.add_child(_info)
	visible = false

func _etiqueta(c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _tecla() -> Key:
	return int(ProjectSettings.get_setting(S_KEY, KEY_F7)) as Key

# ================================================================ Entrar / salir
func alternar() -> void:
	if activa:
		salir()
	else:
		entrar()

func entrar() -> void:
	_vp = _viewport_juego()
	if _vp == null:
		return
	_cam_previa = _vp.get_camera_3d()
	_cam = Camera3D.new()
	_cam.name = "CamaraLibreDebug"
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	_vp.add_child(_cam)
	if _cam_previa:
		_cam.global_transform = _cam_previa.global_transform
		_cam.fov = _cam_previa.fov
		_cam.near = _cam_previa.near
		_cam.far = maxf(_cam_previa.far, 500.0)
	var r := _cam.rotation
	_giro = Vector2(r.y, r.x)
	_cam.make_current()
	_pausa_previa = get_tree().paused
	get_tree().paused = true
	activa = true
	visible = true
	_actualizar_hud()

func salir() -> void:
	activa = false
	visible = false
	_soltar_raton()
	get_tree().paused = _pausa_previa
	if is_instance_valid(_cam_previa):
		_cam_previa.make_current()
	if is_instance_valid(_cam):
		_cam.queue_free()
	if is_instance_valid(_caja):
		_caja.queue_free()
	_cam = null
	_sel = null

func _viewport_juego() -> Viewport:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("viewport_juego") is Viewport:
		return gm.viewport_juego
	# el SubViewport más grande que tenga una cámara 3D
	var mejor: Viewport = null
	var area := -1
	for sv in get_tree().root.find_children("*", "SubViewport", true, false):
		if sv.get_camera_3d() and sv.size.x * sv.size.y > area:
			mejor = sv
			area = sv.size.x * sv.size.y
	return mejor if mejor else get_tree().root

# ================================================================ Entrada
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == _tecla():
		alternar()
		get_viewport().set_input_as_handled()
		return
	if not activa:
		return
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_RIGHT:
				if e.pressed:
					_mirando = true
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				else:
					_soltar_raton()
			MOUSE_BUTTON_LEFT:
				if e.pressed and not _mirando:
					_clic_pendiente = e.position
			MOUSE_BUTTON_WHEEL_UP:
				_vel = minf(_vel * 1.2, 200.0)
				_actualizar_hud()
			MOUSE_BUTTON_WHEEL_DOWN:
				_vel = maxf(_vel / 1.2, 0.2)
				_actualizar_hud()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and _mirando:
		_giro.x -= e.relative.x * 0.003
		_giro.y = clampf(_giro.y - e.relative.y * 0.003, -1.55, 1.55)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_P:
				get_tree().paused = not get_tree().paused
				_actualizar_hud()
			KEY_T:
				_t_pendiente = true
			KEY_C:
				var pos: Vector3 = _sel.global_position if _sel is Node3D else _cam.global_position
				var txt := "Vector3(%.2f, %.2f, %.2f)" % [pos.x, pos.y, pos.z]
				DisplayServer.clipboard_set(txt)
				_avisar("Copiado: " + txt)
			KEY_R:
				if is_instance_valid(_cam_previa):
					_cam.global_transform = _cam_previa.global_transform
					_giro = Vector2(_cam.rotation.y, _cam.rotation.x)
			KEY_F8:
				_capturar.call_deferred(false)   # sin interfaz (solo el juego)
			KEY_F9:
				_capturar.call_deferred(true)    # con interfaz
			KEY_ESCAPE:
				salir()
		get_viewport().set_input_as_handled()

func _soltar_raton() -> void:
	_mirando = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _tecla_on(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func _process(delta: float) -> void:
	if not activa or not is_instance_valid(_cam):
		if activa:
			salir()
		return
	var d := delta
	_cam.rotation = Vector3(_giro.y, _giro.x, 0)
	var mov := Vector3.ZERO
	if _tecla_on(KEY_W) or _tecla_on(KEY_UP): mov.z -= 1
	if _tecla_on(KEY_S) or _tecla_on(KEY_DOWN): mov.z += 1
	if _tecla_on(KEY_A) or _tecla_on(KEY_LEFT): mov.x -= 1
	if _tecla_on(KEY_D) or _tecla_on(KEY_RIGHT): mov.x += 1
	if _tecla_on(KEY_E): mov.y += 1
	if _tecla_on(KEY_Q): mov.y -= 1
	if mov != Vector3.ZERO:
		var v := _vel * (4.0 if _tecla_on(KEY_SHIFT) else 1.0)
		var b := _cam.global_transform.basis
		_cam.global_position += (b.x * mov.x + Vector3.UP * mov.y + b.z * mov.z).normalized() * v * d
	if _sel is Node3D and is_instance_valid(_sel):
		_mostrar_info()

func _physics_process(_d: float) -> void:
	if not activa or not is_instance_valid(_cam):
		return
	if _clic_pendiente.x >= 0.0:
		_seleccionar(_a_viewport(_clic_pendiente))
		_clic_pendiente = Vector2(-1, -1)
	if _t_pendiente:
		_t_pendiente = false
		_traer_jugador()

# ================================================================ Selección
## Convierte la posición del ratón en la ventana a píxeles del SubViewport.
func _a_viewport(p: Vector2) -> Vector2:
	if _vp == get_tree().root:
		return p
	var cont := _vp.get_parent()
	if cont is Control:
		var local: Vector2 = (cont as Control).get_global_transform_with_canvas().affine_inverse() * p
		var tam: Vector2 = (cont as Control).size
		if tam.x > 0 and tam.y > 0:
			return local / tam * Vector2(_vp.size)
	return Vector2(_vp.size) * 0.5

## Primero busca cuerpos (paredes, suelo, NPCs); si no hay, zonas (Area3D).
func _rayo(p: Vector2, con_areas := true) -> Dictionary:
	var desde := _cam.project_ray_origin(p)
	var hacia := desde + _cam.project_ray_normal(p) * 1000.0
	var espacio := _cam.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(desde, hacia)
	var hit := espacio.intersect_ray(q)
	if hit.is_empty() and con_areas:
		q.collide_with_areas = true
		q.collide_with_bodies = false
		hit = espacio.intersect_ray(q)
	return hit

func _seleccionar(p: Vector2) -> void:
	var hit := _rayo(p)
	if hit.is_empty():
		_sel = null
		_info.text = "(nada ahí — solo se pueden elegir objetos con colisión)"
		if is_instance_valid(_caja):
			_caja.visible = false
		return
	_sel = hit.collider
	var nivel := _vp.get_child(0) if _vp.get_child_count() > 0 else null
	var ruta := str(nivel.get_path_to(_sel)) if nivel and nivel.is_ancestor_of(_sel) else str(_sel.get_path())
	print_rich("[color=#ffe066][Cámara libre][/color] %s  (%s)  ruta: %s  pos: %s" % [_sel.name, _sel.get_class(), ruta, str(hit.position)])
	_mostrar_info()
	_dibujar_caja(_sel)

func _mostrar_info() -> void:
	if not is_instance_valid(_sel):
		return
	var n3 := _sel as Node3D
	var scr: Script = _sel.get_script()
	var lineas := ["▶ %s  (%s)" % [_sel.name, _sel.get_class()]]
	var nivel := _vp.get_child(0) if _vp.get_child_count() > 0 else null
	lineas.append("ruta: " + (str(nivel.get_path_to(_sel)) if nivel and nivel.is_ancestor_of(_sel) else str(_sel.get_path())))
	if n3:
		var p := n3.global_position
		var r := n3.global_rotation_degrees
		lineas.append("posición: (%.2f, %.2f, %.2f)   rotación: (%.0f, %.0f, %.0f)" % [p.x, p.y, p.z, r.x, r.y, r.z])
	if scr:
		lineas.append("script: " + scr.resource_path.get_file())
	if _sel.owner and _sel.owner.scene_file_path != "":
		lineas.append("escena: " + _sel.owner.scene_file_path)
	_info.text = "\n".join(lineas) + "\n[C] copiar posición"

func _dibujar_caja(n: Node) -> void:
	var aabb := _aabb_de(n)
	if aabb.size == Vector3.ZERO:
		aabb = AABB((n as Node3D).global_position - Vector3.ONE * 0.5, Vector3.ONE) if n is Node3D else AABB()
	if not is_instance_valid(_caja):
		_caja = MeshInstance3D.new()
		_caja.top_level = true
		_caja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#ffe066")
		m.no_depth_test = true
		_caja.material_override = m
		_vp.add_child(_caja)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for par in [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		im.surface_add_vertex(aabb.get_endpoint(par[0]))
		im.surface_add_vertex(aabb.get_endpoint(par[1]))
	im.surface_end()
	_caja.mesh = im
	_caja.global_transform = Transform3D.IDENTITY
	_caja.visible = true

func _aabb_de(n: Node) -> AABB:
	var total := AABB()
	var primero := true
	var lista: Array = [n]
	lista.append_array(n.find_children("*", "VisualInstance3D", true, false))
	for v in lista:
		if v is VisualInstance3D and v.is_visible_in_tree():
			var b: AABB = (v as VisualInstance3D).global_transform * (v as VisualInstance3D).get_aabb()
			if b.size == Vector3.ZERO:
				continue
			total = b if primero else total.merge(b)
			primero = false
	return total

func _traer_jugador() -> void:
	var j: Node3D = null
	for g in ["Jugador", "Player", "jugador", "player"]:
		var x := get_tree().get_first_node_in_group(g)
		if x is Node3D:
			j = x
			break
	if j == null:
		_avisar("No encontré al jugador (grupo Jugador / Player)")
		return
	var hit := _rayo(Vector2(_vp.size) * 0.5, false)
	var destino: Vector3 = hit.position + Vector3.UP * 0.1 if not hit.is_empty() else _cam.global_position + -_cam.global_transform.basis.z * 3.0
	j.global_position = destino
	if "velocity" in j:
		j.velocity = Vector3.ZERO
	_avisar("Jugador movido a (%.1f, %.1f, %.1f)" % [destino.x, destino.y, destino.z])

# ================================================================ Captura PS1
## F8 = sin interfaz (solo el render del juego).  F9 = con interfaz (toda la ventana).
## Se guarda con aspecto PS1: baja resolución, pixelado nítido y colores reducidos.
func _capturar(con_interfaz: bool) -> void:
	# Ocultamos el HUD de la cámara libre para que nunca salga en la foto.
	var hud_visible := visible
	visible = false
	# Esperamos dos frames para que el render quede sin el HUD.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var tex: Texture2D = null
	if con_interfaz:
		tex = get_viewport().get_texture()          # ventana completa (con UI)
	elif _vp != null:
		tex = _vp.get_texture()                      # solo el viewport del juego
	else:
		tex = get_viewport().get_texture()

	visible = hud_visible   # restauramos el HUD enseguida

	if tex == null:
		_avisar("No se pudo leer la imagen")
		return
	var img: Image = tex.get_image()
	if img == null:
		_avisar("No se pudo leer la imagen")
		return

	_aplicar_ps1(img)

	DirAccess.make_dir_recursive_absolute(CARPETA_CAPTURAS)
	var tipo := "ui" if con_interfaz else "juego"
	var nombre := "ps1_%s_%s.png" % [tipo, Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")]
	var ruta := CARPETA_CAPTURAS.path_join(nombre)
	var err := img.save_png(ruta)
	if err == OK:
		_avisar("Captura guardada: " + nombre)
		print_rich("[color=#80ffe0][Cámara libre][/color] Captura: %s" % ProjectSettings.globalize_path(ruta))
	else:
		_avisar("Error al guardar la captura (%d)" % err)

## Aplica el look PS1 a una imagen: baja resolución, color reducido, pixeles duros.
func _aplicar_ps1(img: Image) -> void:
	if img.get_width() <= 0 or img.get_height() <= 0:
		return
	# Aseguramos un formato que permite leer/escribir pixeles.
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	# 1. Bajar resolución manteniendo proporción.
	var prop := float(img.get_width()) / float(img.get_height())
	var alto := ALTO_PS1
	var ancho := maxi(1, int(round(alto * prop)))
	img.resize(ancho, alto, Image.INTERPOLATE_BILINEAR)
	# 2. Reducir la paleta de color (bandas tipo PS1).
	_reducir_color(img)
	# 3. Reescalar a lo grande SIN suavizar (pixeles duros).
	img.resize(ancho * 3, alto * 3, Image.INTERPOLATE_NEAREST)

## Cuantiza cada canal de color a NIVELES_COLOR pasos.
func _reducir_color(img: Image) -> void:
	if NIVELES_COLOR >= 256 or NIVELES_COLOR < 2:
		return
	var paso := 255.0 / float(NIVELES_COLOR - 1)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			c.r = round(c.r * 255.0 / paso) * paso / 255.0
			c.g = round(c.g * 255.0 / paso) * paso / 255.0
			c.b = round(c.b * 255.0 / paso) * paso / 255.0
			img.set_pixel(x, y, c)

# ================================================================ HUD
func _actualizar_hud() -> void:
	_hud.text = "CÁMARA LIBRE  [F7 salir]   velocidad %.1f   juego %s\nClic der.: mirar · WASD/flechas · Q/E bajar/subir · Shift rápido · rueda: velocidad\nClic izq.: seleccionar · P: pausa · T: traer jugador · C: copiar posición · R: volver · F8/F9: captura PS1 (sin/con interfaz)" % [_vel, "PAUSADO" if get_tree().paused else "corriendo"]

func _avisar(t: String) -> void:
	_info.text = t
	print_rich("[color=#80ffe0][Cámara libre][/color] " + t)
