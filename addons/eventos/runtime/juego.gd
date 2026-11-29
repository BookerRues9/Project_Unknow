extends Node
## Autoload "Juego": la memoria del juego para los Eventos.
## Variables, objetos (inventario), mensajes, guardado, diálogos, fundidos,
## textos en pantalla, música y cámara. Lo puedes usar también desde código:
##   Juego.poner("monedas", 5)      Juego.valor("monedas")
##   Juego.dar("llave")             Juego.tiene("llave")
##   Juego.enviar("abrir_puerta")   await Juego.dialogo(["Hola", "Adiós"])

signal mensaje(nombre: String)
signal variable_cambiada(nombre: String, valor)
signal inventario_cambiado(objeto: String, cantidad: int)
signal partida_cargada

const GRUPOS_JUGADOR := ["Jugador", "Player", "jugador", "player"]

var vars := {}
var inventario := {}
var hechos := {}  # eventos de "una vez" y objetos destruidos

var _capa: CanvasLayer
var _fundido: ColorRect
var _texto: Label
var _aviso: Label
var _caja: PanelContainer
var _caja_txt: Label
var _menu: PanelContainer
var _menu_lista: VBoxContainer
var _menu_preg: Label
var _musica: AudioStreamPlayer
var _ultimo_cierre := -100
var _ultimo_cierre_ms := -1000
var _dialogo_propio := false
var _eleccion_activa := false
var _camaras_previas: Array = []
var _efectos: Array = []
var _tw_texto: Tween
var _tw_aviso: Tween
var _avisos: Array[String] = []

func _init() -> void:
	name = "Juego"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_ui()
	# Si el proyecto no tiene el botón de interactuar, lo crea (Z / Enter / Espacio)
	if not Engine.is_editor_hint() and not InputMap.has_action("action_z"):
		InputMap.add_action("action_z")
		for k in [KEY_Z, KEY_ENTER, KEY_SPACE]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event("action_z", e)
		var jb := InputEventJoypadButton.new()
		jb.button_index = JOY_BUTTON_A
		InputMap.action_add_event("action_z", jb)

func _process(_d: float) -> void:
	if dialogo_abierto() or _eleccion_activa:
		_marcar_cierre()

func _marcar_cierre() -> void:
	_ultimo_cierre = Engine.get_process_frames()
	_ultimo_cierre_ms = Time.get_ticks_msec()

# =========================================================== Variables
func poner(nombre: String, valor) -> void:
	vars[nombre] = valor
	variable_cambiada.emit(nombre, valor)

func valor(nombre: String, por_defecto = 0):
	return vars.get(nombre, por_defecto)

func operar(nombre: String, op: String, v) -> void:
	var actual = valor(nombre)
	var n = interpretar(v)
	if actual is int and n is int:
		match op:
			"+": poner(nombre, actual + n); return
			"-": poner(nombre, actual - n); return
			"×", "*": poner(nombre, actual * n); return
	match op:
		"+": poner(nombre, _num(actual) + _num(n))
		"-": poner(nombre, _num(actual) - _num(n))
		"×", "*": poner(nombre, _num(actual) * _num(n))
		_: poner(nombre, n)

func comparar(a, comp: String, b) -> bool:
	b = interpretar(b)
	if (a is int or a is float) and (b is int or b is float):
		match comp:
			"=": return is_equal_approx(float(a), float(b))
			"≠", "!=": return not is_equal_approx(float(a), float(b))
			">": return a > b
			"<": return a < b
			"≥", ">=": return a >= b
			"≤", "<=": return a <= b
	match comp:
		"=": return str(a) == str(b)
		"≠", "!=": return str(a) != str(b)
	return false

## "3" -> 3, "2.5" -> 2.5, "sí"/"true" -> true, otro texto -> texto.
func interpretar(v):
	if not v is String:
		return v
	var s := (v as String).strip_edges()
	if s.is_valid_int():
		return s.to_int()
	if s.is_valid_float():
		return s.to_float()
	match s.to_lower():
		"true", "sí", "si", "verdadero": return true
		"false", "no", "falso": return false
	if s.begins_with("{") and s.ends_with("}") and s.count("{") == 1:
		return valor(s.substr(1, s.length() - 2))
	return s

func _num(v) -> float:
	if v is bool:
		return 1.0 if v else 0.0
	if v is int or v is float:
		return float(v)
	return str(v).to_float()

## Reemplaza {variable} y {obj:nombre} en un texto.
func rellenar(t: String) -> String:
	if not "{" in t:
		return t
	for k in vars:
		t = t.replace("{%s}" % k, _txt(vars[k]))
	for k in inventario:
		t = t.replace("{obj:%s}" % k, str(inventario[k]))
	return t

func _txt(v) -> String:
	if v is float and is_equal_approx(v, roundf(v)):
		return str(int(v))
	return str(v)

# =========================================================== Inventario
func dar(objeto: String, cantidad: int = 1) -> void:
	inventario[objeto] = int(inventario.get(objeto, 0)) + cantidad
	inventario_cambiado.emit(objeto, inventario[objeto])

func quitar(objeto: String, cantidad: int = 1) -> void:
	inventario[objeto] = maxi(0, int(inventario.get(objeto, 0)) - cantidad)
	if inventario[objeto] == 0:
		inventario.erase(objeto)
	inventario_cambiado.emit(objeto, int(inventario.get(objeto, 0)))

func tiene(objeto: String, cantidad: int = 1) -> bool:
	return int(inventario.get(objeto, 0)) >= cantidad

func cantidad(objeto: String) -> int:
	return int(inventario.get(objeto, 0))

# =========================================================== Mensajes
func enviar(nombre: String) -> void:
	mensaje.emit(nombre)

# =========================================================== Jugador
func jugador() -> Node:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("buscar_nodo_en_juego"):
		for g in GRUPOS_JUGADOR:
			var j = gm.buscar_nodo_en_juego(g)
			if j:
				return j
	for g in GRUPOS_JUGADOR:
		var j := get_tree().get_first_node_in_group(g)
		if j:
			return j
	return null

func es_jugador(n: Node) -> bool:
	if n == null:
		return false
	for g in GRUPOS_JUGADOR:
		if n.is_in_group(g):
			return true
	return false

func bloquear_jugador(si: bool) -> void:
	var j := jugador()
	if j == null:
		return
	if j.has_method("bloquear_jugador"):
		j.bloquear_jugador(si)
	elif "can_move" in j:
		j.can_move = not si
	elif "puede_moverse" in j:
		j.puede_moverse = not si
	else:
		j.set_physics_process(not si)
		if si and "velocity" in j:
			j.velocity = j.velocity * 0.0

func jugador_bloqueado() -> bool:
	var j := jugador()
	if j == null:
		return false
	if "can_move" in j:
		return not j.can_move
	if "puede_moverse" in j:
		return not j.puede_moverse
	return false

## true mientras hay un diálogo / pregunta abierta (o se acaba de cerrar).
func ocupado() -> bool:
	return dialogo_abierto() or _eleccion_activa or Engine.get_process_frames() - _ultimo_cierre < 3 or Time.get_ticks_msec() - _ultimo_cierre_ms < 150

# =========================================================== Diálogos
func _dialogo_usuario() -> Node:
	var d := get_node_or_null("/root/Dialogue")
	if d and d.has_method("iniciar"):
		return d
	return null

func dialogo_abierto() -> bool:
	var d := _dialogo_usuario()
	if d and "visible" in d and d.visible:
		return true
	return _dialogo_propio

## Muestra un diálogo y espera a que se cierre. Usa tu caja "Dialogue" si existe.
func dialogo(lineas: Array) -> void:
	var l: Array = []
	for x in lineas:
		var s := rellenar(str(x))
		if s.strip_edges() != "":
			l.append(s)
	if l.is_empty():
		return
	var d := _dialogo_usuario()
	if d:
		d.iniciar(l)
		await get_tree().process_frame
		while is_instance_valid(d) and d.visible:
			await get_tree().process_frame
	else:
		await _dialogo_interno(l)
	_marcar_cierre()

func _dialogo_interno(l: Array) -> void:
	while _dialogo_propio:
		await get_tree().process_frame
	_dialogo_propio = true
	bloquear_jugador(true)
	_caja.show()
	for linea in l:
		_caja_txt.text = linea
		_caja_txt.visible_ratio = 0.0
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_property(_caja_txt, "visible_ratio", 1.0, maxf(0.15, linea.length() * 0.03))
		await get_tree().process_frame
		while true:
			await get_tree().process_frame
			if _boton_aceptar():
				if _caja_txt.visible_ratio < 1.0:
					tw.kill()
					_caja_txt.visible_ratio = 1.0
				else:
					break
	_caja.hide()
	_dialogo_propio = false
	await get_tree().process_frame
	bloquear_jugador(false)

func _boton_aceptar() -> bool:
	for a in ["action_z", "ui_accept", "interactuar", "interact"]:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			return true
	return false

func _boton(a: String) -> bool:
	return InputMap.has_action(a) and Input.is_action_just_pressed(a)

## Pregunta con opciones. Devuelve 1, 2, 3… según la opción elegida.
func elegir(pregunta: String, opciones: Array) -> int:
	while ocupado():
		await get_tree().process_frame
	_eleccion_activa = true
	var estaba := jugador_bloqueado()
	bloquear_jugador(true)
	_menu_preg.text = rellenar(pregunta)
	_menu_preg.visible = pregunta != ""
	for c in _menu_lista.get_children():
		c.queue_free()
	var botones: Array[Button] = []
	var elegido := [0]
	for i in opciones.size():
		var b := Button.new()
		b.text = rellenar(str(opciones[i]).strip_edges())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func(): elegido[0] = i + 1)
		_menu_lista.add_child(b)
		botones.append(b)
	_menu.show()
	var sel := 0
	await get_tree().process_frame
	await get_tree().process_frame
	while elegido[0] == 0:
		if _boton("ui_down") or _boton("move_down"):
			sel = (sel + 1) % botones.size()
		elif _boton("ui_up") or _boton("move_up"):
			sel = (sel - 1 + botones.size()) % botones.size()
		elif _boton_aceptar():
			elegido[0] = sel + 1
		for i in botones.size():
			botones[i].text = ("> " if i == sel else "   ") + rellenar(str(opciones[i]).strip_edges())
		await get_tree().process_frame
	_menu.hide()
	_eleccion_activa = false
	_marcar_cierre()
	await get_tree().process_frame
	if not estaba:
		bloquear_jugador(false)
	return elegido[0]

# =========================================================== Pantalla
func texto_pantalla(t: String, seg: float = 2.5, pos: String = "Centro") -> void:
	_texto.text = rellenar(t)
	match pos:
		"Arriba": _texto.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _texto.position.y = 40
		"Abajo": _texto.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _texto.position.y -= 120
		_: _texto.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_texto.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if _tw_texto:
		_tw_texto.kill()
	_texto.modulate.a = 0.0
	_texto.show()
	_tw_texto = create_tween().set_ignore_time_scale(true)
	_tw_texto.tween_property(_texto, "modulate:a", 1.0, 0.3)
	_tw_texto.tween_interval(maxf(0.0, seg - 0.6))
	_tw_texto.tween_property(_texto, "modulate:a", 0.0, 0.3)
	_tw_texto.tween_callback(_texto.hide)

## Aviso pequeño arriba (p. ej. "Obtuviste: llave").
func aviso(t: String) -> void:
	_avisos.append(t)
	if _avisos.size() == 1:
		_siguiente_aviso()

func _siguiente_aviso() -> void:
	if _avisos.is_empty():
		return
	_aviso.text = _avisos[0]
	_aviso.modulate.a = 0.0
	_aviso.show()
	_tw_aviso = create_tween().set_ignore_time_scale(true)
	_tw_aviso.tween_property(_aviso, "modulate:a", 1.0, 0.2)
	_tw_aviso.tween_interval(1.6)
	_tw_aviso.tween_property(_aviso, "modulate:a", 0.0, 0.3)
	_tw_aviso.tween_callback(func():
		_aviso.hide()
		_avisos.pop_front()
		_siguiente_aviso())

func fundido(a_negro: bool, seg: float = 0.6, color: Color = Color.BLACK) -> void:
	_fundido.color = Color(color, _fundido.color.a)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_fundido, "color:a", 1.0 if a_negro else 0.0, maxf(0.01, seg))
	await tw.finished

func temblor(desde: Node, fuerza: float = 0.15, seg: float = 0.4) -> void:
	var cam: Camera3D = desde.get_viewport().get_camera_3d() if desde and desde.is_inside_tree() else null
	if cam == null:
		return
	var t := 0.0
	while t < seg and is_instance_valid(cam):
		var f := fuerza * (1.0 - t / seg)
		cam.h_offset = randf_range(-f, f)
		cam.v_offset = randf_range(-f, f)
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(cam):
		cam.h_offset = 0.0
		cam.v_offset = 0.0

func _director(en: Node) -> Node:
	for d in get_tree().get_nodes_in_group("camara_juego"):
		if d.get_viewport() == en.get_viewport():
			return d
	return null

func camara_a(cam: Camera3D, seg: float = 0.0) -> void:
	if cam == null:
		return
	# PuntoCamara3D (addon Cámaras): se lo pedimos a la CamaraJuego3D del nivel
	if cam.has_method("es_punto_camara"):
		var d := _director(cam)
		if d:
			d.forzar(cam, seg)
			if seg > 0.0:
				await get_tree().create_timer(seg).timeout
			return
	var actual := cam.get_viewport().get_camera_3d()
	if actual == cam:
		return
	_camaras_previas.append(actual)
	if seg > 0.0 and actual:
		var destino := cam.global_transform
		var fov := cam.fov
		cam.global_transform = actual.global_transform
		cam.fov = actual.fov
		cam.make_current()
		var tw := create_tween()
		tw.set_parallel()
		tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "global_transform", destino, seg)
		tw.tween_property(cam, "fov", fov, seg)
		await tw.finished
	else:
		cam.make_current()

func camara_volver() -> void:
	for d in get_tree().get_nodes_in_group("camara_juego"):
		d.liberar()
	while not _camaras_previas.is_empty():
		var c = _camaras_previas.pop_back()
		if is_instance_valid(c):
			c.make_current()
			if c.has_method("return_to_follow"):
				c.return_to_follow()
			return

# =========================================================== FX Lab (opcional)
func efecto_pantalla(shader_ruta: String, seg: float = 1.0) -> void:
	var sfx := _screen_fx()
	if sfx == null or not ResourceLoader.exists(shader_ruta):
		push_warning("Eventos: no se encontró FX Lab o el shader " + shader_ruta)
		return
	var m = sfx.add(shader_ruta)
	if m == null:
		return
	_efectos.append(m)
	if seg > 0.0:
		await get_tree().create_timer(seg).timeout
		if is_instance_valid(sfx):
			sfx.remove(m)
		_efectos.erase(m)

func quitar_efectos() -> void:
	var sfx := _screen_fx()
	if sfx:
		for m in _efectos:
			sfx.remove(m)
	_efectos.clear()

func _screen_fx() -> Node:
	const R := "res://addons/fx_lab/runtime/screen_fx.gd"
	if not ResourceLoader.exists(R):
		return null
	var s = load(R)
	return s.get_or_create(get_tree())

func efecto_sonido(preset_ruta: String) -> void:
	const R := "res://addons/fx_lab/runtime/audio_fx.gd"
	if not ResourceLoader.exists(R):
		push_warning("Eventos: FX Lab no está instalado")
		return
	var a = load(R)
	if preset_ruta == "" or not ResourceLoader.exists(preset_ruta):
		a.clear(a.world_bus())
	else:
		a.apply(a.world_bus(), load(preset_ruta))

# =========================================================== Sonido
func sonido(ruta: String, volumen: float = 0.0, en: Node = null) -> AudioStreamPlayer3D:
	if not ResourceLoader.exists(ruta):
		return null
	var st: AudioStream = load(ruta)
	if en is Node3D and en.is_inside_tree():
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = st
		p3.volume_db = volumen
		en.get_parent().add_child(p3)
		p3.global_position = en.global_position
		p3.finished.connect(p3.queue_free)
		p3.play()
		return p3
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = volumen
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return null

func musica(ruta: String, volumen: float = -6.0, fundido_seg: float = 1.0) -> void:
	if _musica and _musica.playing and _musica.stream and _musica.stream.resource_path == ruta:
		return
	var vieja := _musica
	if vieja:
		var tw := create_tween()
		tw.tween_property(vieja, "volume_db", -60.0, maxf(0.01, fundido_seg))
		tw.tween_callback(vieja.queue_free)
		_musica = null
	if ruta == "" or not ResourceLoader.exists(ruta):
		return
	_musica = AudioStreamPlayer.new()
	_musica.stream = load(ruta)
	if _musica.stream is AudioStreamWAV:
		pass
	elif "loop" in _musica.stream:
		_musica.stream.loop = true
	_musica.volume_db = -60.0 if fundido_seg > 0.0 else volumen
	add_child(_musica)
	_musica.play()
	if fundido_seg > 0.0:
		create_tween().tween_property(_musica, "volume_db", volumen, fundido_seg)

# =========================================================== Escenas
func cambiar_escena(ruta: String, corrupcion: int = 0) -> void:
	if ruta == "":
		ruta = escena_actual()
	if ruta == "" or not ResourceLoader.exists(ruta):
		push_warning("Eventos: no existe la escena " + ruta)
		return
	_camaras_previas.clear()
	_eleccion_activa = false
	var st := get_node_or_null("/root/SceneTransition")
	if st and st.has_method("change_scene"):
		st.change_scene(ruta, corrupcion)
		await get_tree().create_timer(0.85 + 0.3 * corrupcion, true, false, true).timeout
	else:
		get_tree().change_scene_to_file.call_deferred(ruta)
		await get_tree().create_timer(0.05, true, false, true).timeout
	# quitar el fundido propio (si lo había) al llegar a la escena nueva
	if _fundido.color.a > 0.0:
		fundido(false, 0.4)

func escena_actual() -> String:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("obtener_ruta_escena_actual"):
		var r = gm.obtener_ruta_escena_actual()
		if r is String and r != "":
			return r
	var cs := get_tree().current_scene
	return cs.scene_file_path if cs else ""

# =========================================================== Guardado
func marcar(clave: String) -> void:
	hechos[clave] = true

func hecho(clave: String) -> bool:
	return hechos.has(clave)

func guardar(ranura: int = 1) -> void:
	var datos := {"vars": vars, "inventario": inventario, "hechos": hechos, "escena": escena_actual()}
	var f := FileAccess.open("user://partida_%d.sav" % ranura, FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(datos))
		aviso("Partida guardada")

func existe_partida(ranura: int = 1) -> bool:
	return FileAccess.file_exists("user://partida_%d.sav" % ranura)

func cargar(ranura: int = 1, ir_a_escena: bool = true) -> bool:
	var ruta := "user://partida_%d.sav" % ranura
	if not FileAccess.file_exists(ruta):
		return false
	var datos = str_to_var(FileAccess.get_file_as_string(ruta))
	if not datos is Dictionary:
		return false
	vars = datos.get("vars", {})
	inventario = datos.get("inventario", {})
	hechos = datos.get("hechos", {})
	partida_cargada.emit()
	var esc: String = datos.get("escena", "")
	if ir_a_escena and esc != "" and esc != escena_actual():
		cambiar_escena(esc)
	return true

func nueva_partida() -> void:
	vars.clear()
	inventario.clear()
	hechos.clear()

# =========================================================== UI propia
func _crear_ui() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 120
	add_child(_capa)
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(raiz)

	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 0)
	_fundido.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(_fundido)

	_texto = Label.new()
	_texto.add_theme_font_size_override("font_size", 40)
	_texto.add_theme_constant_override("outline_size", 10)
	_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.hide()
	raiz.add_child(_texto)

	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 22)
	_aviso.add_theme_constant_override("outline_size", 8)
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.add_theme_color_override("font_color", Color("#ffe066"))
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aviso.position.y = 24
	_aviso.hide()
	raiz.add_child(_aviso)

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.03, 0.03, 0.06, 0.92)
	estilo.border_color = Color(1, 1, 1, 0.85)
	estilo.set_border_width_all(3)
	estilo.set_content_margin_all(18)

	_caja = PanelContainer.new()
	_caja.add_theme_stylebox_override("panel", estilo)
	_caja.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_caja.anchor_left = 0.08
	_caja.anchor_right = 0.92
	_caja.anchor_top = 0.72
	_caja.anchor_bottom = 0.95
	_caja.offset_left = 0; _caja.offset_right = 0; _caja.offset_top = 0; _caja.offset_bottom = 0
	_caja.hide()
	raiz.add_child(_caja)
	_caja_txt = Label.new()
	_caja_txt.add_theme_font_size_override("font_size", 24)
	_caja_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caja_txt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_caja.add_child(_caja_txt)

	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", estilo)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.custom_minimum_size = Vector2(360, 0)
	_menu.hide()
	raiz.add_child(_menu)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_menu.add_child(vb)
	_menu_preg = Label.new()
	_menu_preg.add_theme_font_size_override("font_size", 24)
	_menu_preg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_menu_preg)
	_menu_lista = VBoxContainer.new()
	vb.add_child(_menu_lista)
