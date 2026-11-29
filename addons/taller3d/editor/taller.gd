@tool
extends VBoxContainer
## Pestaña "Modelos": modelar con piezas low-poly y animarlas.

const Vista = preload("vista.gd")
const DIR := "res://assets/modelos"

var modelo: ModeloLP
var ruta := ""
var sel := -1
var modo := "modelar"
var herramienta := "mover"
var eje := "libre"
var iman := false
var anim_actual := ""
var tiempo := 0.0
var reproduciendo := false
var color_pintura := Color(0.9, 0.2, 0.2)
var sucio := false

var vista: Vista
var _arbol: Tree
var _props: VBoxContainer
var _props_cola := false
var _tri_label: Label
var _tri_barra: ProgressBar
var _obj_pick: OptionButton
var _plantilla: OptionButton
var _barra_anim: VBoxContainer
var _anim_pick: OptionButton
var _anim_dur: SpinBox
var _anim_bucle: CheckBox
var _linea: Control
var _t_slider: HSlider
var _t_label: Label
var _btn_play: Button
var _btn_modo := {}
var _btn_herr := {}
var _btn_eje := {}
var _alambre: CheckBox
var _pintura: ColorPickerButton
var _estado: Label
var _undo: Array[String] = []
var _redo: Array[String] = []
var _ultimo_cambio := ""
var _ultimo_t := 0.0
var _dlg: EditorFileDialog
var _dlg_cb: Callable
var _sync := []

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_construir_ui()
	nuevo("humanoide_ps1")

func _process(delta: float) -> void:
	if reproduciendo and modo == "animar":
		var a := _anim()
		if a.is_empty():
			reproduciendo = false
			return
		tiempo += delta
		if tiempo > a.duracion:
			if a.bucle:
				tiempo = fmod(tiempo, a.duracion)
			else:
				tiempo = a.duracion
				reproduciendo = false
				_btn_play.text = "▶"
		_aplicar_pose()
		_t_slider.set_value_no_signal(tiempo)
		_t_label.text = "%.2f s" % tiempo
		_linea.queue_redraw()

# ================================================================== interfaz

func _ico(n: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(n, "EditorIcons")

func _btn(texto: String, icono: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = texto
	if icono != "":
		b.icon = _ico(icono)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b

func _lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _seccion(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	return l

func _pista(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	l.modulate = Color(1, 1, 1, 0.6)
	box.add_child(l)

func _construir_ui() -> void:
	# --- barra superior
	var barra := HFlowContainer.new()
	add_child(barra)
	barra.add_child(_btn("Nuevo", "New", func(): nuevo(_plantilla_clave()), "Crea un modelo desde la plantilla elegida"))
	_plantilla = OptionButton.new()
	var cat := ""
	for e in PlantillasLP.LISTA:
		if e[0] != cat:
			cat = e[0]
			_plantilla.add_separator(cat)
		_plantilla.add_item(e[2])
		_plantilla.set_item_metadata(_plantilla.item_count - 1, e[1])
	_plantilla.select(1)
	_plantilla.tooltip_text = "Plantilla para \"Nuevo\""
	barra.add_child(_plantilla)
	barra.add_child(_btn("Abrir", "Load", func(): _elegir_archivo(EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.tres"], abrir)))
	barra.add_child(_btn("Guardar", "Save", guardar, "Ctrl+S. Guarda el modelo editable (.tres)"))
	barra.add_child(_btn("Exportar escena", "PackedScene", exportar, "Crea/actualiza la escena .tscn con AnimationPlayer para usar en tu juego"))
	barra.add_child(_btn(".glb", "", exportar_glb, "Exporta a .glb (Blender y otros programas)"))
	barra.add_child(_btn("Poner en la escena abierta", "Add", instanciar, "Exporta y agrega el modelo a la escena que tienes abierta"))
	barra.add_child(VSeparator.new())
	barra.add_child(_btn("", "UndoRedo", deshacer, "Deshacer (Ctrl+Z)"))
	barra.add_child(_btn("", "Reload", rehacer, "Rehacer (Ctrl+Y)"))

	var barra2 := HFlowContainer.new()
	add_child(barra2)
	for m in [["modelar", "Modelar", "MeshInstance3D"], ["animar", "Animar", "Animation"]]:
		var b := _btn(m[1], m[2], func(): cambiar_modo(m[0]))
		b.toggle_mode = true
		_btn_modo[m[0]] = b
		barra2.add_child(b)
	barra2.add_child(VSeparator.new())
	for h in [["seleccionar", "Elegir", "ToolSelect", "Q"], ["mover", "Mover", "ToolMove", "W"], ["rotar", "Rotar", "ToolRotate", "E"], ["escalar", "Escalar", "ToolScale", "R"], ["pintar", "Pintar", "Paint", "P"]]:
		var b := _btn(h[1], h[2], func(): elegir_herramienta(h[0]), "Atajo: %s" % h[3])
		b.toggle_mode = true
		_btn_herr[h[0]] = b
		barra2.add_child(b)
	_pintura = ColorPickerButton.new()
	_pintura.color = color_pintura
	_pintura.custom_minimum_size = Vector2(40, 0)
	_pintura.tooltip_text = "Color para pintar caras (clic derecho en una cara toma su color)"
	_pintura.color_changed.connect(func(c): color_pintura = c)
	barra2.add_child(_pintura)
	barra2.add_child(VSeparator.new())
	barra2.add_child(_lbl("Eje:"))
	for e in ["libre", "x", "y", "z"]:
		var b := _btn(e.capitalize() if e == "libre" else e.to_upper(), "", func(): elegir_eje(e), "Limita mover/rotar/escalar a un eje (teclas X, Y, Z)")
		b.toggle_mode = true
		_btn_eje[e] = b
		barra2.add_child(b)
	var im := CheckBox.new()
	im.text = "Imán"
	im.tooltip_text = "Ajusta a pasos de 5 cm y 15°"
	im.toggled.connect(func(v): iman = v)
	barra2.add_child(im)
	_alambre = CheckBox.new()
	_alambre.text = "Ver polígonos"
	_alambre.toggled.connect(func(_v): _dibujar_sel())
	barra2.add_child(_alambre)
	barra2.add_child(VSeparator.new())
	for v in [["Frente", "frente"], ["Lado", "lado"], ["Arriba", "arriba"], ["3/4", "tres"]]:
		barra2.add_child(_btn(v[0], "", func(): vista.vista(v[1])))
	barra2.add_child(_btn("Encuadrar", "Zoom", func(): vista.encuadrar(), "F"))
	barra2.add_child(VSeparator.new())
	var bryce := CheckButton.new()
	bryce.text = "Bryce"
	bryce.tooltip_text = "Previsualizar con ambiente estilo Bryce 3D (cielo, neblina, piso reflectante y reflejos). Solo visual, no cambia tus materiales."
	bryce.toggled.connect(func(v): vista.modo_bryce(v))
	barra2.add_child(bryce)

	# --- cuerpo
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var izq := VBoxContainer.new()
	izq.custom_minimum_size.x = 220
	split.add_child(izq)
	izq.add_child(_seccion("Agregar pieza"))
	var formas := GridContainer.new()
	formas.columns = 2
	for f in MallaLP.FORMAS:
		var b := _btn(MallaLP.NOMBRES[f], "", func(): agregar_pieza(f), "Se agrega como hija de la pieza seleccionada")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		formas.add_child(b)
	izq.add_child(formas)
	izq.add_child(_seccion("Piezas"))
	_arbol = Tree.new()
	_arbol.hide_root = true
	_arbol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arbol.columns = 2
	_arbol.set_column_expand(1, false)
	_arbol.set_column_custom_minimum_width(1, 50)
	_arbol.item_selected.connect(func(): seleccionar(_arbol.get_selected().get_metadata(0)))
	izq.add_child(_arbol)

	var centro := VBoxContainer.new()
	centro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var split2 := HSplitContainer.new()
	split2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(split2)
	split2.add_child(centro)
	vista = Vista.new()
	vista.t = self
	vista.pieza_clic.connect(seleccionar)
	vista.cambio_inicio.connect(func(): _guardar_undo("arrastre_%d" % Time.get_ticks_msec()))
	vista.cambio_fin.connect(func(): _refrescar_props(); _refrescar_arbol())
	vista.arrastrando.connect(func(): _sync_props())
	vista.color_tomado.connect(func(c): color_pintura = c; _pintura.color = c)
	vista.gui_input.connect(_atajos)
	centro.add_child(vista)
	var tri := HBoxContainer.new()
	_tri_label = _lbl("")
	tri.add_child(_tri_label)
	_tri_barra = ProgressBar.new()
	_tri_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_barra.show_percentage = false
	_tri_barra.custom_minimum_size.y = 14
	tri.add_child(_tri_barra)
	_obj_pick = OptionButton.new()
	for k in ModeloLP.OBJETIVOS:
		_obj_pick.add_item("%s (%d)" % ModeloLP.OBJETIVOS[k])
		_obj_pick.set_item_metadata(_obj_pick.item_count - 1, k)
	_obj_pick.item_selected.connect(func(i): modelo.objetivo = _obj_pick.get_item_metadata(i); _contar())
	_obj_pick.tooltip_text = "Presupuesto de triángulos de referencia"
	tri.add_child(_obj_pick)
	centro.add_child(tri)
	_construir_linea_tiempo(centro)
	_estado = _lbl("")
	_estado.clip_text = true
	_estado.modulate = Color(1, 1, 1, 0.7)
	centro.add_child(_estado)

	var ps := ScrollContainer.new()
	ps.custom_minimum_size.x = 320
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split2.add_child(ps)
	_props = VBoxContainer.new()
	_props.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ps.add_child(_props)

	_dlg = EditorFileDialog.new()
	_dlg.access = EditorFileDialog.ACCESS_RESOURCES
	_dlg.file_selected.connect(func(p): if _dlg_cb.is_valid(): _dlg_cb.call(p))
	add_child(_dlg)
	_marcar_botones()

func _construir_linea_tiempo(padre: Control) -> void:
	_barra_anim = VBoxContainer.new()
	padre.add_child(_barra_anim)
	var h := HBoxContainer.new()
	_barra_anim.add_child(h)
	h.add_child(_lbl("Animación:"))
	_anim_pick = OptionButton.new()
	_anim_pick.custom_minimum_size.x = 140
	_anim_pick.item_selected.connect(func(i): elegir_anim(_anim_pick.get_item_text(i)))
	h.add_child(_anim_pick)
	var mas := MenuButton.new()
	mas.text = "+ Automática"
	mas.flat = false
	mas.tooltip_text = "Crea una animación automática según el tipo de modelo (puedes editarla después)"
	mas.about_to_popup.connect(func():
		var pm := mas.get_popup()
		pm.clear()
		for k in AnimLP.POR_TIPO.get(modelo.tipo, []):
			pm.add_item(AnimLP.NOMBRES.get(k, k))
			pm.set_item_metadata(pm.item_count - 1, k)
		pm.add_separator("Otros tipos")
		for k in AnimLP.NOMBRES:
			if not k in AnimLP.POR_TIPO.get(modelo.tipo, []):
				pm.add_item(AnimLP.NOMBRES[k])
				pm.set_item_metadata(pm.item_count - 1, k))
	mas.get_popup().index_pressed.connect(func(i): anim_automatica(mas.get_popup().get_item_metadata(i)))
	h.add_child(mas)
	h.add_child(_btn("+ Vacía", "Add", func(): anim_nueva("nueva")))
	h.add_child(_btn("", "Edit", _renombrar_anim, "Renombrar"))
	h.add_child(_btn("", "Remove", _borrar_anim, "Borrar animación"))
	h.add_child(_lbl("Duración"))
	_anim_dur = SpinBox.new()
	_anim_dur.min_value = 0.1
	_anim_dur.max_value = 30
	_anim_dur.step = 0.05
	_anim_dur.suffix = "s"
	_anim_dur.value_changed.connect(func(v):
		var a := _anim()
		if a.is_empty() or is_equal_approx(a.duracion, v): return
		_guardar_undo("dur")
		var k: float = v / a.duracion
		for c in a.claves:
			c.t = snappedf(c.t * k, 0.01)
		a.duracion = v
		_t_slider.max_value = v
		_linea.queue_redraw())
	h.add_child(_anim_dur)
	_anim_bucle = CheckBox.new()
	_anim_bucle.text = "Repetir"
	_anim_bucle.toggled.connect(func(v):
		var a := _anim()
		if not a.is_empty(): a.bucle = v)
	h.add_child(_anim_bucle)
	var h2 := HBoxContainer.new()
	_barra_anim.add_child(h2)
	_btn_play = _btn("▶", "", func(): reproducir(not reproduciendo), "Reproducir / pausar (Espacio)")
	h2.add_child(_btn_play)
	h2.add_child(_btn("", "PagePrevious", func(): _saltar_clave(-1), "Clave anterior"))
	h2.add_child(_btn("", "PageNext", func(): _saltar_clave(1), "Clave siguiente"))
	var tl := VBoxContainer.new()
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_linea = Control.new()
	_linea.custom_minimum_size.y = 14
	_linea.draw.connect(_dibujar_linea)
	tl.add_child(_linea)
	_t_slider = HSlider.new()
	_t_slider.step = 0.01
	_t_slider.value_changed.connect(func(v):
		tiempo = v
		_t_label.text = "%.2f s" % v
		_aplicar_pose()
		_refrescar_props())
	tl.add_child(_t_slider)
	h2.add_child(tl)
	_t_label = _lbl("0.00 s")
	_t_label.custom_minimum_size.x = 56
	h2.add_child(_t_label)
	h2.add_child(_btn("Clave", "Key", func(): poner_clave(), "Guarda la pose de todas las piezas en este momento (K)"))
	h2.add_child(_btn("", "Remove", borrar_clave, "Borrar la clave de este momento"))

func _dibujar_linea() -> void:
	var a := _anim()
	var w := _linea.size.x
	_linea.draw_rect(Rect2(Vector2.ZERO, _linea.size), Color(0, 0, 0, 0.25))
	if a.is_empty() or a.duracion <= 0.0:
		return
	var margen := 8.0
	for c in a.claves:
		var x: float = margen + (w - margen * 2) * c.t / a.duracion
		var tiene_sel: bool = c.poses.has(sel)
		var col := Color(1.0, 0.75, 0.2) if tiene_sel else Color(0.7, 0.7, 0.75)
		_linea.draw_colored_polygon(PackedVector2Array([Vector2(x, 1), Vector2(x + 5, 7), Vector2(x, 13), Vector2(x - 5, 7)]), col)
	var xt: float = margen + (w - margen * 2) * tiempo / a.duracion
	_linea.draw_line(Vector2(xt, 0), Vector2(xt, 14), Color(0.3, 0.8, 1.0), 2.0)

func _marcar_botones() -> void:
	for k in _btn_modo:
		_btn_modo[k].set_pressed_no_signal(k == modo)
	for k in _btn_herr:
		_btn_herr[k].set_pressed_no_signal(k == herramienta)
		_btn_herr[k].disabled = modo == "animar" and k in ["escalar", "pintar"]
	for k in _btn_eje:
		_btn_eje[k].set_pressed_no_signal(k == eje)
	_pintura.visible = herramienta == "pintar"
	_barra_anim.visible = modo == "animar"
	if modo == "animar":
		_estado.text = "ANIMAR: elige una pieza y rótala (o muévela). Se guarda en la clave del momento actual. Arrastra en vacío para girar la cámara."
	else:
		_estado.text = "Clic en una pieza para elegirla y arrastra para %s. Arrastrar en vacío o clic derecho: girar cámara · rueda: zoom · Mayús+medio: desplazar" % {"seleccionar": "girar la cámara", "mover": "moverla", "rotar": "rotarla", "escalar": "cambiar su tamaño", "pintar": "pintar caras"}[herramienta]

# ================================================================== archivos / modelo

func _plantilla_clave() -> String:
	return _plantilla.get_item_metadata(_plantilla.selected)

func nuevo(clave: String) -> void:
	if modelo:
		_guardar_undo("nuevo")
	modelo = PlantillasLP.crear(clave)
	if modelo.tipo != "libre":
		for k in AnimLP.POR_TIPO.get(modelo.tipo, []).slice(0, 2):
			var a := AnimLP.generar(modelo, k)
			if not a.claves.is_empty():
				modelo.animaciones.append(a)
	ruta = ""
	sel = -1
	anim_actual = modelo.animaciones[0].nombre if modelo.animaciones.size() > 0 else ""
	tiempo = 0.0
	_todo()
	vista.vista("tres")
	vista.encuadrar()

func abrir(p: String) -> void:
	var m = load(p)
	if not m is ModeloLP:
		_aviso("Ese archivo no es un modelo del Taller.")
		return
	modelo = m.duplicate(true)
	ruta = p
	sel = -1
	_undo.clear()
	_redo.clear()
	anim_actual = modelo.animaciones[0].nombre if modelo.animaciones.size() > 0 else ""
	_todo()
	vista.encuadrar()

func guardar() -> void:
	if ruta == "":
		var base := DIR.path_join(_carpeta()).path_join(modelo.nombre.to_snake_case() + ".tres")
		ruta = base
	DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
	var copia: ModeloLP = modelo.duplicate(true)
	var err := ResourceSaver.save(copia, ruta)
	EditorInterface.get_resource_filesystem().update_file(ruta)
	sucio = false
	_aviso("Guardado: %s" % ruta if err == OK else "No se pudo guardar (%s)" % error_string(err))

func _carpeta() -> String:
	return modelo.nombre.to_snake_case()

func _ruta_escena() -> String:
	if modelo.escena_exportada != "":
		return modelo.escena_exportada
	return DIR.path_join(_carpeta()).path_join(modelo.nombre.to_snake_case() + ".tscn")

func exportar() -> void:
	guardar()
	var r := _ruta_escena()
	modelo.escena_exportada = r
	var err := ExportarLP.guardar_escena(modelo, r)
	ResourceSaver.save(modelo.duplicate(true), ruta)
	EditorInterface.get_resource_filesystem().update_file(r)
	EditorInterface.get_resource_filesystem().scan()
	if ResourceLoader.has_cached(r):
		var ps: PackedScene = load(r)
		ps.take_over_path(r)
	_aviso("Escena exportada: %s  (anims: %s)" % [r, ", ".join(modelo.animaciones.map(func(a): return a.nombre))] if err == OK else "Error al exportar (%s)" % error_string(err))

func exportar_glb() -> void:
	guardar()
	var r := _ruta_escena().get_basename() + ".glb"
	var err := ExportarLP.exportar_glb(modelo, r)
	EditorInterface.get_resource_filesystem().scan()
	_aviso("Exportado: %s" % r if err == OK else "Error al exportar .glb (%s)" % error_string(err))

func instanciar() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_aviso("Abre primero la escena (nivel) donde quieres el modelo.")
		return
	exportar()
	await get_tree().create_timer(0.3).timeout
	var ps = load(_ruta_escena())
	if not ps is PackedScene:
		return
	var inst: Node = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Agregar modelo " + modelo.nombre)
	ur.add_do_method(root, "add_child", inst, true)
	ur.add_do_method(inst, "set_owner", root)
	ur.add_do_reference(inst)
	ur.add_undo_method(root, "remove_child", inst)
	ur.commit_action()
	_aviso("Agregado \"%s\" a %s. Usa $%s/Animaciones.play(\"caminar\")" % [inst.name, root.name, inst.name])

func _elegir_archivo(modo_dlg: int, filtros: Array, cb: Callable) -> void:
	_dlg.file_mode = modo_dlg
	_dlg.clear_filters()
	for f in filtros:
		_dlg.add_filter(f)
	_dlg.current_dir = DIR
	_dlg_cb = cb
	_dlg.popup_file_dialog()

func _aviso(t: String) -> void:
	print("Taller 3D: ", t)
	_estado.text = t
	if EditorInterface.has_method("get_editor_toaster"):
		EditorInterface.call("get_editor_toaster").push_toast(t)

# ================================================================== deshacer

func _foto() -> String:
	return var_to_str([modelo.nombre, modelo.tipo, modelo.partes, modelo.animaciones, modelo.material, modelo.jitter, modelo.objetivo])

func _restaurar(s: String) -> void:
	var d = str_to_var(s)
	modelo = ModeloLP.new() if modelo == null else modelo
	modelo.nombre = d[0]
	modelo.tipo = d[1]
	modelo.partes = d[2]
	modelo.animaciones = d[3]
	modelo.material = d[4]
	modelo.jitter = d[5]
	modelo.objetivo = d[6]
	if modelo.buscar(sel).is_empty():
		sel = -1
	if modelo.animacion(anim_actual).is_empty():
		anim_actual = modelo.animaciones[0].nombre if modelo.animaciones.size() > 0 else ""
	_todo()

## Guarda el estado antes de un cambio. Cambios seguidos del mismo control
## (mover una barra) se agrupan en un solo deshacer.
func _guardar_undo(clave: String) -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	if clave == _ultimo_cambio and ahora - _ultimo_t < 0.8:
		_ultimo_t = ahora
		return
	_ultimo_cambio = clave
	_ultimo_t = ahora
	_undo.append(_foto())
	if _undo.size() > 100:
		_undo.pop_front()
	_redo.clear()
	sucio = true

func deshacer() -> void:
	if _undo.is_empty():
		return
	_redo.append(_foto())
	_restaurar(_undo.pop_back())
	_ultimo_cambio = ""

func rehacer() -> void:
	if _redo.is_empty():
		return
	_undo.append(_foto())
	_restaurar(_redo.pop_back())
	_ultimo_cambio = ""

# ================================================================== refrescar

func _todo() -> void:
	vista.reconstruir(modelo)
	for i in _obj_pick.item_count:
		if _obj_pick.get_item_metadata(i) == modelo.objetivo:
			_obj_pick.select(i)
	_refrescar_anims()
	_aplicar_pose()
	_refrescar_arbol()
	_refrescar_props()
	_contar()
	_marcar_botones()

func _contar() -> void:
	var tri := modelo.triangulos()
	var obj: Array = ModeloLP.OBJETIVOS.get(modelo.objetivo, ["", 800])
	_tri_label.text = "Triángulos: %d / %d  (%s)" % [tri, obj[1], obj[0]]
	_tri_barra.max_value = obj[1]
	_tri_barra.value = min(tri, obj[1])
	var c := Color(0.35, 0.8, 0.4)
	if tri > obj[1]:
		c = Color(0.95, 0.3, 0.3)
	elif tri > obj[1] * 0.8:
		c = Color(0.95, 0.75, 0.25)
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	_tri_barra.add_theme_stylebox_override("fill", sb)

func _refrescar_arbol() -> void:
	_arbol.clear()
	var root := _arbol.create_item()
	var items := {}
	var pendientes := modelo.partes.duplicate()
	var guard := 0
	while not pendientes.is_empty() and guard < 1000:
		guard += 1
		var p: Dictionary = pendientes.pop_front()
		var padre_id := int(p.padre)
		if padre_id != -1 and not items.has(padre_id) and not modelo.buscar(padre_id).is_empty():
			pendientes.append(p)
			continue
		var it := _arbol.create_item(items.get(padre_id, root))
		it.set_text(0, p.nombre)
		it.set_text(1, str(MallaLP.contar_triangulos(p)))
		it.set_tooltip_text(1, "triángulos")
		it.set_metadata(0, int(p.id))
		it.set_custom_color(1, Color(1, 1, 1, 0.5))
		if not p.get("visible", true):
			it.set_custom_color(0, Color(1, 1, 1, 0.4))
		if int(p.id) == sel:
			it.select(0)
		items[int(p.id)] = it

func _dibujar_sel() -> void:
	vista.dibujar_seleccion(seleccion(), _alambre.button_pressed, modelo)

func seleccion() -> Dictionary:
	return modelo.buscar(sel) if sel >= 0 else {}

func seleccionar(id: int) -> void:
	sel = id
	_dibujar_sel()
	if _arbol.get_selected() == null or _arbol.get_selected().get_metadata(0) != id:
		_refrescar_arbol()
	_refrescar_props()
	_linea.queue_redraw()

# ================================================================== modos

func cambiar_modo(m: String) -> void:
	modo = m
	reproducir(false)
	if modo == "animar":
		if herramienta in ["escalar", "pintar", "mover"]:
			herramienta = "rotar"
		if modelo.animaciones.is_empty():
			var lista: Array = AnimLP.POR_TIPO.get(modelo.tipo, [])
			if lista.size() > 0:
				anim_automatica(lista[0])
			else:
				anim_nueva("nueva")
		_refrescar_anims()
	_aplicar_pose()
	_marcar_botones()
	_refrescar_props()

func elegir_herramienta(h: String) -> void:
	if modo == "animar" and h in ["escalar", "pintar"]:
		return
	herramienta = h
	_marcar_botones()

func elegir_eje(e: String) -> void:
	eje = e
	_marcar_botones()

func _atajos(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var ctrl: bool = ev.ctrl_pressed or ev.meta_pressed
	if ctrl:
		match ev.keycode:
			KEY_Z:
				if ev.shift_pressed: rehacer()
				else: deshacer()
			KEY_Y: rehacer()
			KEY_S: guardar()
			KEY_D: duplicar()
			_: return
		vista.accept_event()
		return
	match ev.keycode:
		KEY_Q: elegir_herramienta("seleccionar")
		KEY_W: elegir_herramienta("mover")
		KEY_E: elegir_herramienta("rotar")
		KEY_R: elegir_herramienta("escalar")
		KEY_P: elegir_herramienta("pintar")
		KEY_X: elegir_eje("libre" if eje == "x" else "x")
		KEY_Y: elegir_eje("libre" if eje == "y" else "y")
		KEY_Z: elegir_eje("libre" if eje == "z" else "z")
		KEY_F: vista.encuadrar()
		KEY_DELETE: borrar_pieza()
		KEY_SPACE: reproducir(not reproduciendo)
		KEY_K: poner_clave()
		_: return
	vista.accept_event()

# ================================================================== edición de piezas

func agregar_pieza(forma: String) -> void:
	_guardar_undo("agregar")
	var p := ModeloLP.pieza_nueva(modelo.siguiente_id(), forma)
	p.nombre = modelo.nombre_unico(MallaLP.NOMBRES[forma].to_lower().split(" ")[0])
	p.padre = sel
	if forma == "plano":
		p.tam = Vector3(1, 0, 1)
		p.doble_cara = true
	if forma == "texto":
		p["texto"] = "TEXTO"
		p["profundidad"] = 0.3
		p.tam = Vector3(1, 1, 1)
	if sel < 0:
		p.pos = Vector3(0, 0, 0)
		p.offset = Vector3(0, p.tam.y * 0.5, 0)
	else:
		var padre := seleccion()
		p.pos = Vector3(0, float(padre.tam.y) * 0.5, 0) + Vector3(padre.offset)
		p.color = padre.color.lightened(0.15)
		# Tamaño proporcional a la pieza padre
		var base: float = clampf(Vector3(padre.tam).length() * 0.3, 0.03, 1.0)
		p.tam = Vector3(base, base, base) if forma != "plano" else Vector3(base * 2.0, 0, base * 2.0)
		p.offset = Vector3(0, p.tam.y * 0.5, 0)
	modelo.partes.append(p)
	sel = p.id
	_todo()

func duplicar() -> void:
	var p := seleccion()
	if p.is_empty():
		return
	_guardar_undo("duplicar")
	var nuevos := _copiar_subarbol(int(p.id), int(p.padre), false)
	var raiz: Dictionary = nuevos[0]
	raiz.pos = Vector3(raiz.pos) + Vector3(0.1, 0, 0)
	sel = raiz.id
	_todo()

func espejo() -> void:
	var p := seleccion()
	if p.is_empty():
		return
	_guardar_undo("espejo")
	var nuevos := _copiar_subarbol(int(p.id), int(p.padre), true)
	sel = nuevos[0].id
	_todo()
	_aviso("Copia en espejo: %s" % nuevos[0].nombre)

## Copia una pieza y sus hijas. espejo: refleja en X y cambia izq↔der.
func _copiar_subarbol(id: int, nuevo_padre: int, espejo_x: bool) -> Array:
	var ids := modelo.subarbol(id)
	var mapa := {}
	var out := []
	for old in ids:
		var src := modelo.buscar(old)
		var c: Dictionary = src.duplicate(true)
		c.id = modelo.siguiente_id()
		mapa[old] = c.id
		c.padre = nuevo_padre if old == id else mapa.get(int(src.padre), -1)
		if espejo_x:
			c.pos = Vector3(-c.pos.x, c.pos.y, c.pos.z)
			c.rot = Vector3(c.rot.x, -c.rot.y, -c.rot.z)
			c.offset = Vector3(-c.offset.x, c.offset.y, c.offset.z)
			c.inclinar = Vector2(-c.inclinar.x, c.inclinar.y)
			c.torcer = -float(c.torcer)
			c.nombre = _lado_opuesto(c.nombre)
			c.rol = _lado_opuesto(c.rol)
		c.nombre = modelo.nombre_unico(c.nombre)
		modelo.partes.append(c)
		out.append(c)
	# Copiar también sus animaciones (reflejadas)
	if espejo_x:
		for a in modelo.animaciones:
			for k in a.claves:
				for old in mapa:
					if k.poses.has(old) and not k.poses.has(mapa[old]):
						var ps: Dictionary = k.poses[old]
						k.poses[mapa[old]] = {"rot": Vector3(ps.rot.x, -ps.rot.y, -ps.rot.z), "mov": Vector3(-ps.mov.x, ps.mov.y, ps.mov.z)}
	return out

static func _lado_opuesto(s: String) -> String:
	for par in [["izq", "§1"], ["der", "izq"], ["§1", "der"], ["_l", "§2"], ["_r", "_l"], ["§2", "_r"]]:
		s = s.replace(par[0], par[1])
	return s

func borrar_pieza() -> void:
	var p := seleccion()
	if p.is_empty():
		return
	_guardar_undo("borrar")
	var ids := modelo.subarbol(int(p.id))
	modelo.partes = modelo.partes.filter(func(q): return not int(q.id) in ids)
	for a in modelo.animaciones:
		for k in a.claves:
			for i in ids:
				k.poses.erase(i)
	sel = int(p.padre) if int(p.padre) >= 0 else -1
	_todo()

func pintar(id: int, cara: int) -> void:
	var p := modelo.buscar(id)
	if p.is_empty():
		return
	if Color(p.caras.get(cara, p.color)) == color_pintura:
		return
	p.caras[cara] = color_pintura
	vista.actualizar_malla(modelo, p)

## Cambia una propiedad de la pieza seleccionada.
func cambiar(clave: String, valor, malla: bool = true, arbol: bool = false) -> void:
	var p := seleccion()
	if p.is_empty():
		return
	_guardar_undo("prop_%s_%d" % [clave, sel])
	p[clave] = valor
	if malla:
		vista.actualizar_malla(modelo, p)
	_aplicar_pose()
	_dibujar_sel()
	_contar()
	if arbol:
		_refrescar_arbol()

func mover_seleccion(d: Vector3) -> void:
	var p := seleccion()
	if modo == "animar":
		var ps := _pose_sel()
		_poner_pose(_paso(ps.rot, 15.0), _redondear(ps.mov + d))
	else:
		p.pos = _redondear(Vector3(p.pos) + d) if not iman else _acumular_pos(p, d)
		_aplicar_pose()
	_dibujar_sel()

var _resto := Vector3.ZERO
func _acumular_pos(p: Dictionary, d: Vector3) -> Vector3:
	_resto += d
	var paso := (_resto / 0.05).round() * 0.05
	_resto -= paso
	return (Vector3(p.pos) + paso).snapped(Vector3.ONE * 0.05)

func rotar_seleccion(d: Vector3) -> void:
	var p := seleccion()
	if modo == "animar":
		var ps := _pose_sel()
		_poner_pose(_paso(ps.rot + d, 15.0), ps.mov)
	else:
		p.rot = _paso(Vector3(p.rot) + d, 15.0)
		_aplicar_pose()
	_dibujar_sel()

## Rotación absoluta (euler en grados) desde la herramienta libre.
func rotar_seleccion_a(r: Vector3) -> void:
	var p := seleccion()
	if modo == "animar":
		_poner_pose(_paso(r - Vector3(p.rot), 15.0), _pose_sel().mov)
	else:
		p.rot = _paso(r, 15.0)
		_aplicar_pose()
	_dibujar_sel()

func escalar_seleccion(k: float) -> void:
	var p := seleccion()
	var t: Vector3 = p.tam
	match eje:
		"x": t.x *= k
		"y": t.y *= k
		"z": t.z *= k
		_: t *= k
	p.tam = t.max(Vector3.ONE * 0.005)
	vista.actualizar_malla(modelo, p)
	_dibujar_sel()
	_contar()

func _paso(v: Vector3, grados: float) -> Vector3:
	return v.snapped(Vector3.ONE * grados) if iman else _redondear(v)

static func _redondear(v: Vector3) -> Vector3:
	return v.snapped(Vector3.ONE * 0.001)

# ================================================================== animación

func _anim() -> Dictionary:
	return modelo.animacion(anim_actual) if modelo else {}

func _refrescar_anims() -> void:
	_anim_pick.clear()
	for a in modelo.animaciones:
		_anim_pick.add_item(a.nombre)
		if a.nombre == anim_actual:
			_anim_pick.select(_anim_pick.item_count - 1)
	var a := _anim()
	_anim_dur.set_value_no_signal(a.get("duracion", 1.0))
	_anim_bucle.set_pressed_no_signal(a.get("bucle", true))
	_t_slider.max_value = a.get("duracion", 1.0)
	tiempo = clampf(tiempo, 0.0, _t_slider.max_value)
	_t_slider.set_value_no_signal(tiempo)
	_linea.queue_redraw()

func elegir_anim(n: String) -> void:
	anim_actual = n
	tiempo = 0.0
	_refrescar_anims()
	_aplicar_pose()
	_refrescar_props()

func anim_automatica(clave: String) -> void:
	var a := AnimLP.generar(modelo, clave)
	if a.claves.is_empty():
		_aviso("\"%s\" necesita piezas con otros roles (p. ej. tapa, hoja, brazo_sup_der...). Usa \"+ Vacía\" y anímala a mano." % AnimLP.NOMBRES.get(clave, clave))
		return
	_guardar_undo("anim_auto")
	a.nombre = _nombre_anim(clave)
	modelo.animaciones.append(a)
	if modo != "animar":
		modo = "animar"
		_marcar_botones()
	elegir_anim(a.nombre)
	reproducir(true)
	_aviso("Animación \"%s\" creada. Ajusta poses arrastrando piezas en cualquier momento." % a.nombre)

func anim_nueva(base: String) -> void:
	_guardar_undo("anim_nueva")
	var a := AnimLP.nueva(_nombre_anim(base), 1.0, true)
	modelo.animaciones.append(a)
	elegir_anim(a.nombre)

func _nombre_anim(base: String) -> String:
	var n := base
	var k := 2
	while not modelo.animacion(n).is_empty():
		n = "%s_%d" % [base, k]
		k += 1
	return n

func _renombrar_anim() -> void:
	var a := _anim()
	if a.is_empty():
		return
	var d := ConfirmationDialog.new()
	d.title = "Renombrar animación"
	var le := LineEdit.new()
	le.text = a.nombre
	d.add_child(le)
	d.confirmed.connect(func():
		var n := le.text.strip_edges().to_snake_case()
		if n != "" and modelo.animacion(n).is_empty():
			_guardar_undo("renombrar")
			a.nombre = n
			anim_actual = n
			_refrescar_anims()
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered(Vector2i(320, 80))
	le.grab_focus()

func _borrar_anim() -> void:
	var a := _anim()
	if a.is_empty():
		return
	_guardar_undo("borrar_anim")
	modelo.animaciones.erase(a)
	anim_actual = modelo.animaciones[0].nombre if modelo.animaciones.size() > 0 else ""
	_refrescar_anims()
	_aplicar_pose()

func reproducir(on: bool) -> void:
	reproduciendo = on and modo == "animar" and not _anim().is_empty()
	if reproduciendo and not _anim().bucle and tiempo >= _anim().duracion - 0.01:
		tiempo = 0.0
	_btn_play.text = "❚❚" if reproduciendo else "▶"

func _aplicar_pose() -> void:
	if vista == null or modelo == null:
		return
	var a := _anim() if modo == "animar" else {}
	for p in modelo.partes:
		var piv: Node3D = vista.pivotes.get(int(p.id))
		if piv == null:
			continue
		var ps := AnimLP.pose(a, int(p.id), tiempo) if not a.is_empty() else {"rot": Vector3.ZERO, "mov": Vector3.ZERO}
		piv.position = Vector3(p.pos) + ps.mov
		piv.rotation_degrees = Vector3(p.rot) + ps.rot
		piv.visible = p.get("visible", true)
	_dibujar_sel()

func _pose_sel() -> Dictionary:
	var a := _anim()
	if a.is_empty() or sel < 0:
		return {"rot": Vector3.ZERO, "mov": Vector3.ZERO}
	return AnimLP.pose(a, sel, tiempo)

func _poner_pose(rot: Vector3, mov: Vector3) -> void:
	var a := _anim()
	if a.is_empty() or sel < 0:
		return
	AnimLP.fijar(a, sel, tiempo, rot, mov)
	_aplicar_pose()
	_linea.queue_redraw()

func poner_clave() -> void:
	var a := _anim()
	if a.is_empty():
		return
	_guardar_undo("clave")
	for p in modelo.partes:
		var ps := AnimLP.pose(a, int(p.id), tiempo)
		AnimLP.fijar(a, int(p.id), tiempo, ps.rot, ps.mov)
	_linea.queue_redraw()
	_aviso("Clave en %.2f s" % tiempo)

func borrar_clave() -> void:
	var a := _anim()
	var c := AnimLP.clave_en(a, tiempo)
	if c.is_empty():
		return
	_guardar_undo("borrar_clave")
	a.claves.erase(c)
	_aplicar_pose()
	_linea.queue_redraw()

func _saltar_clave(dir: int) -> void:
	var a := _anim()
	if a.is_empty() or a.claves.is_empty():
		return
	var tiempos: Array = a.claves.map(func(c): return float(c.t))
	tiempos.sort()
	var dest := tiempo
	if dir > 0:
		dest = tiempos[0]
		for x in tiempos:
			if x > tiempo + 0.015:
				dest = x
				break
	else:
		dest = tiempos[-1]
		for i in range(tiempos.size() - 1, -1, -1):
			if tiempos[i] < tiempo - 0.015:
				dest = tiempos[i]
				break
	tiempo = dest
	_t_slider.value = dest

# ================================================================== panel de propiedades

func _refrescar_props() -> void:
	if _props_cola:
		return
	_props_cola = true
	_construir_props.call_deferred()

func _sync_props() -> void:
	for f in _sync:
		f.call()

func _construir_props() -> void:
	_props_cola = false
	for c in _props.get_children():
		_props.remove_child(c)
		c.queue_free()
	_sync.clear()
	var p := seleccion()
	if p.is_empty():
		_props_modelo()
	elif modo == "animar":
		_props_pose(p)
	else:
		_props_pieza(p)

func _fila(texto: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := _lbl(texto)
	l.custom_minimum_size.x = 112
	l.clip_text = true
	l.tooltip_text = texto
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(c)
	_props.add_child(h)

func _spin(v: float, mn: float, mx: float, paso: float, cb: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = mn
	s.max_value = mx
	s.step = paso
	s.allow_greater = true
	s.allow_lesser = true
	s.value = v
	s.custom_minimum_size.x = 64
	s.value_changed.connect(cb)
	return s

func _vec3(v: Vector3, paso: float, cb: Callable, sync_fn: Callable = Callable()) -> HBoxContainer:
	var h := HBoxContainer.new()
	var spins := []
	for i in 3:
		var s := _spin(v[i], -1000, 1000, paso, func(_x):
			cb.call(Vector3(spins[0].value, spins[1].value, spins[2].value)))
		s.prefix = ["x", "y", "z"][i]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spins.append(s)
		h.add_child(s)
	if sync_fn.is_valid():
		_sync.append(func():
			var nv: Vector3 = sync_fn.call()
			for i in 3:
				spins[i].set_value_no_signal(nv[i]))
	return h

func _props_modelo() -> void:
	_props.add_child(_seccion("Modelo"))
	var n := LineEdit.new()
	n.text = modelo.nombre
	n.text_submitted.connect(func(t): _guardar_undo("nombre"); modelo.nombre = t.strip_edges().to_snake_case())
	n.focus_exited.connect(func(): if n.text != modelo.nombre: _guardar_undo("nombre"); modelo.nombre = n.text.strip_edges().to_snake_case())
	_fila("Nombre", n)
	var tp := OptionButton.new()
	for k in AnimLP.POR_TIPO:
		tp.add_item(k.capitalize())
		tp.set_item_metadata(tp.item_count - 1, k)
		if k == modelo.tipo:
			tp.select(tp.item_count - 1)
	tp.item_selected.connect(func(i): _guardar_undo("tipo"); modelo.tipo = tp.get_item_metadata(i))
	tp.tooltip_text = "Define qué animaciones automáticas se ofrecen"
	_fila("Tipo", tp)
	var mt := OptionButton.new()
	mt.add_item("PSX (vértices que tiemblan)")
	mt.add_item("Estándar de Godot")
	mt.select(0 if modelo.material == "psx" else 1)
	mt.item_selected.connect(func(i):
		_guardar_undo("material")
		modelo.material = "psx" if i == 0 else "estandar"
		_todo())
	_fila("Material", mt)
	_fila("Temblor PSX", _spin(modelo.jitter, 0, 640, 10, func(v):
		_guardar_undo("jitter")
		modelo.jitter = v
		for p in modelo.partes:
			vista.actualizar_malla(modelo, p)))
	_pista(_props, "Temblor: resolución a la que se \"pegan\" los vértices (160 = muy PS1, 0 = sin temblor).")
	_props.add_child(_seccion("Cómo empezar"))
	_pista(_props, "1. Elige una plantilla arriba y pulsa Nuevo (o empieza vacío y agrega piezas).\n2. Clic en una pieza para editarla: tamaño, forma, color, deformar.\n3. Pestaña Animar: \"+ Automática\" crea caminar, correr, atacar… Luego ajusta poses arrastrando piezas.\n4. Exportar escena: queda en res://assets/modelos/ lista para tu juego.")
	_props.add_child(_seccion("Piezas"))
	_pista(_props, "Cada pieza gira sobre su articulación (punto naranja). Las hijas se mueven con su padre: así se anima fácil, como en PS1.")

func _props_pieza(p: Dictionary) -> void:
	_props.add_child(_seccion("Pieza"))
	var n := LineEdit.new()
	n.text = p.nombre
	var renombrar := func(t: String):
		t = t.strip_edges().to_snake_case()
		if t == "" or t == p.nombre: return
		_guardar_undo("renombrar")
		p.nombre = modelo.nombre_unico(t, int(p.id))
		_todo()
	n.text_submitted.connect(renombrar)
	n.focus_exited.connect(func(): renombrar.call(n.text))
	_fila("Nombre", n)
	var padre := OptionButton.new()
	padre.add_item("(ninguno: raíz)")
	padre.set_item_metadata(0, -1)
	var excluir := modelo.subarbol(int(p.id))
	for q in modelo.partes:
		if int(q.id) in excluir:
			continue
		padre.add_item(q.nombre)
		padre.set_item_metadata(padre.item_count - 1, int(q.id))
		if int(q.id) == int(p.padre):
			padre.select(padre.item_count - 1)
	padre.item_selected.connect(func(i):
		_guardar_undo("padre")
		p.padre = padre.get_item_metadata(i)
		_todo())
	_fila("Padre", padre)
	var rol := LineEdit.new()
	rol.text = p.get("rol", "")
	rol.placeholder_text = "ej. brazo_sup_der"
	rol.tooltip_text = "Las animaciones automáticas mueven las piezas por su rol"
	rol.text_submitted.connect(func(t): cambiar("rol", t.strip_edges(), false))
	rol.focus_exited.connect(func(): if rol.text != p.get("rol", ""): cambiar("rol", rol.text.strip_edges(), false))
	_fila("Rol (animación)", rol)

	_props.add_child(_seccion("Forma"))
	var fo := OptionButton.new()
	for i in MallaLP.FORMAS.size():
		fo.add_item(MallaLP.NOMBRES[MallaLP.FORMAS[i]])
		if MallaLP.FORMAS[i] == p.forma:
			fo.select(i)
	fo.item_selected.connect(func(i): cambiar("forma", MallaLP.FORMAS[i], true, true); _refrescar_props())
	_fila("Forma", fo)
	if p.forma in MallaLP.CON_SEG:
		_fila("Lados", _spin(p.seg, 3, 64, 1, func(v): cambiar("seg", int(v), true, true)))
	if p.forma in MallaLP.CON_ANILLOS:
		_fila("Anillos", _spin(p.anillos, 2, 48, 1, func(v): cambiar("anillos", int(v), true, true)))
	if p.forma == "texto":
		var te := LineEdit.new()
		te.text = p.get("texto", "TEXTO")
		te.placeholder_text = "ej. ERROR"
		te.tooltip_text = "La palabra que se convierte en 3D"
		te.text_submitted.connect(func(t): cambiar("texto", t, true, true))
		te.focus_exited.connect(func(): if te.text != p.get("texto", ""): cambiar("texto", te.text, true, true))
		_fila("Texto", te)
		_fila("Profundidad", _spin(p.get("profundidad", 0.3), 0.0, 2.0, 0.05, func(v): cambiar("profundidad", v, true, true)))
		_pista(_props, "Escribe la palabra y pulsa Enter. Usa el Color de abajo para pintarla. Si ves caras oscuras, activa \"Doble cara\".")
	_pista(_props, "Menos lados = más PS1. Mira el contador de triángulos abajo.")
	_fila("Tamaño (m)", _vec3(p.tam, 0.01, func(v): cambiar("tam", v.max(Vector3.ONE * 0.001)), func(): return seleccion().get("tam", Vector3.ZERO)))

	_props.add_child(_seccion("Posición"))
	_fila("Articulación", _vec3(p.pos, 0.01, func(v): cambiar("pos", v, false), func(): return seleccion().get("pos", Vector3.ZERO)))
	_fila("Rotación (°)", _vec3(p.rot, 1, func(v): cambiar("rot", v, false), func(): return seleccion().get("rot", Vector3.ZERO)))
	_fila("Centro de pieza", _vec3(p.offset, 0.01, func(v): cambiar("offset", v), func(): return seleccion().get("offset", Vector3.ZERO)))
	var ofs := HBoxContainer.new()
	for o in [["Colgar", -0.5, "La articulación queda arriba (brazos, piernas)"], ["Centro", 0.0, "La articulación en el centro"], ["Apoyar", 0.5, "La articulación queda abajo (cabeza, torso, objetos)"]]:
		var b := _btn(o[0], "", func():
			var off := Vector3(seleccion().offset)
			off.y = float(seleccion().tam.y) * o[1]
			cambiar("offset", off)
			_refrescar_props(), o[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ofs.add_child(b)
	_props.add_child(ofs)
	_pista(_props, "La articulación (punto naranja) es donde gira la pieza: hombro, cadera, bisagra de una puerta…")

	_props.add_child(_seccion("Deformar"))
	_fila("Afinar arriba", _spin(p.afinar_arriba, 0, 4, 0.05, func(v): cambiar("afinar_arriba", v)))
	_fila("Afinar abajo", _spin(p.afinar_abajo, 0, 4, 0.05, func(v): cambiar("afinar_abajo", v)))
	_fila("Inclinar arriba", _vec2(p.inclinar, func(v): cambiar("inclinar", v)))
	_fila("Torcer (°)", _spin(p.torcer, -360, 360, 5, func(v): cambiar("torcer", v)))
	_fila("Irregular", _spin(p.ruido, 0, 1, 0.05, func(v): cambiar("ruido", v)))
	_fila("Semilla", _spin(p.semilla, 0, 9999, 1, func(v): cambiar("semilla", int(v))))

	_props.add_child(_seccion("Apariencia"))
	var col := ColorPickerButton.new()
	col.color = p.color
	col.custom_minimum_size.y = 26
	col.color_changed.connect(func(c): cambiar("color", c))
	_fila("Color", col)
	_fila("Textura", _campo_textura(p))
	_fila("Escala textura", _spin(p.tex_escala, 0.05, 50, 0.05, func(v): cambiar("tex_escala", v)))
	var ch := HFlowContainer.new()
	for k in [["doble_cara", "Doble cara"], ["brilla", "Brilla (luz propia)"], ["visible", "Visible"]]:
		var cb := CheckBox.new()
		cb.text = k[1]
		cb.button_pressed = p.get(k[0], k[0] == "visible")
		cb.toggled.connect(func(v): cambiar(k[0], v, true, k[0] == "visible"))
		ch.add_child(cb)
	_props.add_child(ch)
	if not p.caras.is_empty():
		_props.add_child(_btn("Quitar pintura de caras (%d)" % p.caras.size(), "Clear", func(): cambiar("caras", {})))

	_props.add_child(_seccion("Acciones"))
	var ac := HFlowContainer.new()
	ac.add_child(_btn("Duplicar", "Duplicate", duplicar, "Ctrl+D"))
	ac.add_child(_btn("Espejo (izq↔der)", "MirrorX", espejo, "Copia la pieza (y sus hijas) al otro lado, reflejada"))
	ac.add_child(_btn("Borrar", "Remove", borrar_pieza, "Supr. Borra también sus hijas"))
	_props.add_child(ac)

func _vec2(v: Vector2, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var a := _spin(v.x, -4, 4, 0.05, func(_x): pass)
	var b := _spin(v.y, -4, 4, 0.05, func(_x): pass)
	a.prefix = "x"
	b.prefix = "z"
	a.value_changed.connect(func(_x): cb.call(Vector2(a.value, b.value)))
	b.value_changed.connect(func(_x): cb.call(Vector2(a.value, b.value)))
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(b)
	return h

func _campo_textura(p: Dictionary) -> HBoxContainer:
	var h := HBoxContainer.new()
	var b := Button.new()
	b.text = p.textura.get_file() if p.textura != "" else "(ninguna: arrastra una imagen)"
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): _elegir_archivo(EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.png", "*.jpg", "*.webp", "*.bmp", "*.tga"], func(r): cambiar("textura", r); _refrescar_props()))
	b.set_drag_forwarding(Callable(), func(_q, d): return d is Dictionary and d.get("type") == "files",
		func(_q, d): cambiar("textura", d.files[0]); _refrescar_props())
	h.add_child(b)
	var x := Button.new()
	x.icon = _ico("Remove")
	x.pressed.connect(func(): cambiar("textura", ""); _refrescar_props())
	h.add_child(x)
	return h

func _props_pose(p: Dictionary) -> void:
	_props.add_child(_seccion("Pose de \"%s\"" % p.nombre))
	var a := _anim()
	if a.is_empty():
		_pista(_props, "Crea una animación abajo (+ Automática o + Vacía).")
		return
	var ps := _pose_sel()
	_fila("Rotación extra (°)", _vec3(ps.rot, 1, func(v):
		_guardar_undo("pose_rot_%d" % sel)
		_poner_pose(v, _pose_sel().mov), func(): return _pose_sel().rot))
	_fila("Movimiento extra", _vec3(ps.mov, 0.01, func(v):
		_guardar_undo("pose_mov_%d" % sel)
		_poner_pose(_pose_sel().rot, v), func(): return _pose_sel().mov))
	_props.add_child(_btn("Pose de reposo en esta clave", "Reload", func():
		_guardar_undo("pose_cero")
		_poner_pose(Vector3.ZERO, Vector3.ZERO)
		_refrescar_props()))
	var c := AnimLP.clave_en(a, tiempo)
	_pista(_props, ("Hay una clave en %.2f s." % tiempo) if not c.is_empty() else "No hay clave aquí: al mover la pieza se crea una.")
	_props.add_child(_seccion("Consejos"))
	_pista(_props, "• Rotar (E) y arrastra sobre la pieza. Con eje X/Y/Z giras solo en ese eje.\n• Mover (W) solo para la raíz (cadera/cuerpo): saltos, caídas.\n• Pon una pose al inicio, otra a la mitad y otra al final: la animación se rellena sola entre claves.\n• Repetir = bucle (caminar). Sin repetir = una vez (atacar, morir).\n• Clave (K) guarda la pose de todo el modelo en este momento.")
