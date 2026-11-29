@tool
extends VBoxContainer
## Panel "Eventos" (abajo): lista de eventos a la izquierda y sus acciones a la derecha.

const Cat = preload("../runtime/catalogo.gd")
const EvScript = preload("../runtime/eventos.gd")
const Plantillas = preload("plantillas.gd")

const ICONOS_EV := {"inicio": "Play", "cada": "Timer", "interactuar": "InputEventKey", "tocar": "Area3D",
	"dejar_tocar": "Area3D", "cerca": "Marker3D", "lejos": "Marker3D", "ver": "GuiVisibilityVisible",
	"perder": "GuiVisibilityHidden", "llegar": "Marker3D", "pulsar": "InputEventJoypadButton",
	"mensaje": "Signal", "variable": "int"}
const ICONOS_CAT := {"Historia": "RichTextLabel", "Jugador": "CharacterBody3D", "Movimiento": "NavigationAgent3D",
	"Condiciones": "VisualShaderNodeIf", "Variables y objetos": "Variant", "Escena y objetos": "PackedScene",
	"Cámara y pantalla": "Camera3D", "Sonido": "AudioStreamPlayer", "Avanzado": "Script"}

var plugin: EditorPlugin
var nodo: Node            # el nodo Eventos que se edita
var _candidato: Node      # nodo seleccionado que aún no tiene Eventos
var _ev_sel := -1
var _clip: Array = []

var _titulo: Label
var _btn_anadir: Button
var _plantillas: MenuButton
var _cuerpo: HSplitContainer
var _lista_ev: ItemList
var _lista_ac: ItemList
var _una_vez: CheckBox
var _menu_ev: MenuButton
var _menu_ac: MenuButton
var _ayuda: Label
var _vacio: Label
var _dlg: ConfirmationDialog
var _dlg_caja: VBoxContainer
var _al_ok: Callable
var _archivos: EditorFileDialog
var _archivo_cb: Callable
var _botones_ev: Array[Button] = []
var _botones_ac: Array[Button] = []
var _claves_ev: Array = []
var _claves_ac: Array = []

func _ready() -> void:
	custom_minimum_size.y = 260
	_construir()
	_refrescar()

func _icono(nombre: String) -> Texture2D:
	var th := EditorInterface.get_editor_theme()
	if th.has_icon(nombre, "EditorIcons"):
		return th.get_icon(nombre, "EditorIcons")
	return th.get_icon("Node", "EditorIcons")

func _boton(texto: String, icono: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	if icono != "":
		b.icon = _icono(icono)
	b.tooltip_text = tip
	b.flat = false
	b.pressed.connect(cb)
	return b

# ================================================================ Construcción
func _construir() -> void:
	var barra := HBoxContainer.new()
	add_child(barra)
	var ic := TextureRect.new()
	ic.texture = load("res://addons/eventos/icons/eventos.svg")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	barra.add_child(ic)
	_titulo = Label.new()
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titulo.clip_text = true
	barra.add_child(_titulo)
	_btn_anadir = _boton("Añadir Eventos", "Add", "Crea un nodo Eventos dentro del nodo seleccionado", _anadir_eventos)
	barra.add_child(_btn_anadir)
	_plantillas = MenuButton.new()
	_plantillas.text = "Plantillas"
	_plantillas.icon = _icono("Load")
	_plantillas.flat = false
	_plantillas.tooltip_text = "Comportamientos listos: NPC, cofre, puerta, enemigo, cinemática…"
	barra.add_child(_plantillas)
	_llenar_plantillas()

	_vacio = Label.new()
	_vacio.text = "Selecciona un objeto de tu escena (NPC, enemigo, puerta, cofre, zona…) y pulsa «Añadir Eventos» o elige una Plantilla."
	_vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vacio.modulate = Color(1, 1, 1, 0.7)
	add_child(_vacio)

	_cuerpo = HSplitContainer.new()
	_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cuerpo.split_offset = 80
	add_child(_cuerpo)

	# ---- Eventos
	var izq := VBoxContainer.new()
	izq.custom_minimum_size.x = 300
	_cuerpo.add_child(izq)
	var t1 := Label.new()
	t1.text = "CUÁNDO… (eventos)"
	t1.add_theme_color_override("font_color", Color("#ffca5f"))
	izq.add_child(t1)
	_lista_ev = ItemList.new()
	_lista_ev.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista_ev.item_selected.connect(func(i): _ev_sel = i; _refrescar_acciones())
	_lista_ev.item_activated.connect(func(_i): _editar_evento())
	_lista_ev.gui_input.connect(_teclas_ev)
	izq.add_child(_lista_ev)
	_una_vez = CheckBox.new()
	_una_vez.text = "Solo una vez (se recuerda al guardar)"
	_una_vez.toggled.connect(_cambiar_una_vez)
	izq.add_child(_una_vez)
	var bev := HFlowContainer.new()
	izq.add_child(bev)
	_menu_ev = MenuButton.new()
	_menu_ev.text = "Evento"
	_menu_ev.icon = _icono("Add")
	_menu_ev.flat = false
	bev.add_child(_menu_ev)
	_llenar_menu_eventos()
	_botones_ev = [
		_boton("", "Edit", "Editar (doble clic)", _editar_evento),
		_boton("", "Duplicate", "Duplicar evento", _duplicar_evento),
		_boton("", "MoveUp", "Subir", _mover_evento.bind(-1)),
		_boton("", "MoveDown", "Bajar", _mover_evento.bind(1)),
		_boton("", "Remove", "Borrar evento (Supr)", _borrar_evento)]
	for b in _botones_ev:
		bev.add_child(b)

	# ---- Acciones
	var der := VBoxContainer.new()
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cuerpo.add_child(der)
	var t2 := Label.new()
	t2.text = "HACER… (acciones, de arriba a abajo)"
	t2.add_theme_color_override("font_color", Color("#7fd1ff"))
	der.add_child(t2)
	_lista_ac = ItemList.new()
	_lista_ac.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista_ac.select_mode = ItemList.SELECT_SINGLE
	_lista_ac.item_activated.connect(func(_i): _editar_accion())
	_lista_ac.gui_input.connect(_teclas_ac)
	der.add_child(_lista_ac)
	var bac := HFlowContainer.new()
	der.add_child(bac)
	_menu_ac = MenuButton.new()
	_menu_ac.text = "Acción"
	_menu_ac.icon = _icono("Add")
	_menu_ac.flat = false
	bac.add_child(_menu_ac)
	_llenar_menu_acciones()
	_botones_ac = [
		_boton("", "Edit", "Editar (doble clic)", _editar_accion),
		_boton("", "Duplicate", "Duplicar (Ctrl+D)", _duplicar_accion),
		_boton("", "MoveUp", "Subir", _mover_accion.bind(-1)),
		_boton("", "MoveDown", "Bajar", _mover_accion.bind(1)),
		_boton("", "Remove", "Borrar (Supr)", _borrar_accion),
		_boton("Copiar", "ActionCopy", "Copiar acción (con su bloque) — Ctrl+C", _copiar),
		_boton("Pegar", "ActionPaste", "Pegar debajo de la seleccionada — Ctrl+V", _pegar)]
	for b in _botones_ac:
		bac.add_child(b)

	_ayuda = Label.new()
	_ayuda.text = "Doble clic = editar · Las acciones «Si…» abren un bloque que termina en «Fin» · Variables en textos: {monedas}"
	_ayuda.modulate = Color(1, 1, 1, 0.55)
	_ayuda.clip_text = true
	add_child(_ayuda)

	_dlg = ConfirmationDialog.new()
	_dlg.ok_button_text = "Aceptar"
	_dlg.cancel_button_text = "Cancelar"
	_dlg.min_size = Vector2i(560, 200)
	_dlg.confirmed.connect(func(): if _al_ok.is_valid(): _al_ok.call())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(540, 120)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dlg.add_child(sc)
	_dlg_caja = VBoxContainer.new()
	_dlg_caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_dlg_caja)
	add_child(_dlg)

	_archivos = EditorFileDialog.new()
	_archivos.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_archivos.access = EditorFileDialog.ACCESS_RESOURCES
	_archivos.file_selected.connect(func(f): if _archivo_cb.is_valid(): _archivo_cb.call(f))
	add_child(_archivos)

func _llenar_menu_eventos() -> void:
	var pm := _menu_ev.get_popup()
	pm.clear()
	_claves_ev = Cat.EVENTOS.keys()
	var cats := ["Jugador", "Enemigos", "Básicos"]
	for c in cats:
		pm.add_separator(c)
		for k in _claves_ev.size():
			var d: Dictionary = Cat.EVENTOS[_claves_ev[k]]
			if d.cat == c:
				pm.add_icon_item(_icono(ICONOS_EV.get(_claves_ev[k], "Node")), d.n, k)
	if not pm.id_pressed.is_connected(_nuevo_evento):
		pm.id_pressed.connect(_nuevo_evento)

func _llenar_menu_acciones() -> void:
	var pm := _menu_ac.get_popup()
	pm.clear()
	for c in pm.get_children():
		if c is PopupMenu:
			c.queue_free()
	_claves_ac = Cat.ACCIONES.keys()
	for c in Cat.CATS_ACCIONES:
		var sub := PopupMenu.new()
		sub.name = "sub_" + c.to_snake_case()
		for k in _claves_ac.size():
			var d: Dictionary = Cat.ACCIONES[_claves_ac[k]]
			if d.cat == c:
				sub.add_item(d.n, k)
		sub.id_pressed.connect(_nueva_accion)
		pm.add_submenu_node_item(c, sub)
		pm.set_item_icon(pm.item_count - 1, _icono(ICONOS_CAT.get(c, "Node")))

func _llenar_plantillas() -> void:
	var pm := _plantillas.get_popup()
	pm.clear()
	var cat := ""
	var i := 0
	for t in Plantillas.lista():
		if t[0] != cat:
			cat = t[0]
			pm.add_separator(cat)
		pm.add_item(t[1], i)
		pm.set_item_tooltip(pm.item_count - 1, t[2])
		i += 1
	if not pm.id_pressed.is_connected(_aplicar_plantilla):
		pm.id_pressed.connect(_aplicar_plantilla)

# ================================================================ Selección
func es_eventos(n: Object) -> bool:
	return n is Node and n.get_script() == EvScript

func seleccion_cambiada() -> bool:
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var antes := nodo
	nodo = null
	_candidato = null
	if sel.size() == 1:
		var n: Node = sel[0]
		if es_eventos(n):
			nodo = n
		else:
			for c in n.get_children():
				if es_eventos(c):
					nodo = c
					break
			if nodo == null:
				_candidato = n
	if nodo != antes:
		_ev_sel = 0
	_refrescar()
	return nodo != null and nodo != antes

func _objeto() -> Node:
	return nodo.get_parent() if nodo else _candidato

# ================================================================ Refrescar
func _refrescar() -> void:
	if _titulo == null:
		return
	var hay := nodo != null and is_instance_valid(nodo)
	_cuerpo.visible = hay
	_vacio.visible = not hay
	_btn_anadir.visible = not hay and _candidato != null
	_plantillas.disabled = not hay and _candidato == null
	if hay:
		var o := nodo.get_parent()
		_titulo.text = "  %s  (%s)" % [o.name if o else "?", o.get_class() if o else ""]
		_lista_ev.clear()
		for i in nodo.datos.size():
			var ev: Dictionary = nodo.datos[i]
			var idx := _lista_ev.add_item(Cat.resumen_evento(ev), _icono(ICONOS_EV.get(ev.get("e", ""), "Node")))
			_lista_ev.set_item_tooltip(idx, Cat.EVENTOS.get(ev.get("e", ""), {}).get("n", ""))
		_ev_sel = clampi(_ev_sel, -1, nodo.datos.size() - 1)
		if _ev_sel < 0 and nodo.datos.size() > 0:
			_ev_sel = 0
		if _ev_sel >= 0:
			_lista_ev.select(_ev_sel)
		_refrescar_acciones()
	elif _candidato:
		_titulo.text = "  %s — sin eventos" % _candidato.name
		_btn_anadir.text = "Añadir Eventos a «%s»" % _candidato.name
	else:
		_titulo.text = "  Eventos"

func _refrescar_acciones(sel_ac: int = -1) -> void:
	var hay_ev: bool = nodo != null and _ev_sel >= 0 and _ev_sel < nodo.datos.size()
	_lista_ac.clear()
	_una_vez.disabled = not hay_ev
	for b in _botones_ev:
		b.disabled = not hay_ev
	_menu_ac.disabled = not hay_ev
	for b in _botones_ac:
		b.disabled = not hay_ev
	if not hay_ev:
		_una_vez.set_pressed_no_signal(false)
		return
	var ev: Dictionary = nodo.datos[_ev_sel]
	_una_vez.set_pressed_no_signal(ev.get("una_vez", false))
	var acs: Array = ev.get("acciones", [])
	var sang := Cat.sangrias(acs)
	for i in acs.size():
		var id: String = acs[i].get("a", "")
		var def: Dictionary = Cat.ACCIONES.get(id, {})
		var pre := ""
		for k in sang[i]:
			pre += "│    "
		var idx := _lista_ac.add_item(pre + Cat.resumen_accion(acs[i]), _icono(ICONOS_CAT.get(def.get("cat", ""), "Node")))
		_lista_ac.set_item_custom_fg_color(idx, def.get("col", Color.WHITE))
		_lista_ac.set_item_tooltip(idx, def.get("n", ""))
	if acs.is_empty():
		var idx2 := _lista_ac.add_item("(sin acciones — pulsa «+ Acción»)")
		_lista_ac.set_item_disabled(idx2, true)
		_lista_ac.set_item_selectable(idx2, false)
	elif sel_ac >= 0 and sel_ac < acs.size():
		_lista_ac.select(sel_ac)
		_lista_ac.ensure_current_is_visible()

# ================================================================ Deshacer / rehacer
func _cambiar(nuevos: Array, nombre: String, sel_ev: int = -2, sel_ac: int = -1) -> void:
	var ur := plugin.get_undo_redo()
	ur.create_action("Eventos: " + nombre, UndoRedo.MERGE_DISABLE, nodo)
	ur.add_do_property(nodo, "datos", nuevos)
	ur.add_undo_property(nodo, "datos", nodo.datos.duplicate(true))
	ur.add_do_method(self, "_tras_cambio", sel_ev if sel_ev != -2 else _ev_sel, sel_ac)
	ur.add_undo_method(self, "_tras_cambio", _ev_sel, _accion_sel())
	ur.commit_action()

func _tras_cambio(sel_ev: int, sel_ac: int) -> void:
	_ev_sel = sel_ev
	_refrescar()
	_refrescar_acciones(sel_ac)

func _copia() -> Array:
	return nodo.datos.duplicate(true)

func _accion_sel() -> int:
	var s := _lista_ac.get_selected_items()
	if s.is_empty() or nodo == null or _ev_sel < 0 or _ev_sel >= nodo.datos.size():
		return -1
	return s[0] if s[0] < nodo.datos[_ev_sel].get("acciones", []).size() else -1

# ================================================================ Añadir Eventos / plantillas
func _anadir_eventos(datos: Array = [], ruta := false) -> void:
	var obj := _candidato
	if obj == null:
		return
	var raiz := EditorInterface.get_edited_scene_root()
	var ev: Node = EvScript.new()
	ev.name = "Eventos"
	var ruta_nodo: Node3D = null
	if ruta and obj is Node3D:
		ruta_nodo = _crear_ruta(obj)
		datos = _poner_ruta(datos, ("../" if obj == raiz else "../../") + ruta_nodo.name)
	ev.datos = datos
	var ur := plugin.get_undo_redo()
	ur.create_action("Añadir Eventos a " + obj.name)
	ur.add_do_method(obj, "add_child", ev, true)
	ur.add_do_property(ev, "owner", raiz)
	ur.add_do_reference(ev)
	ur.add_undo_method(obj, "remove_child", ev)
	if ruta_nodo:
		_ur_ruta(ur, obj, ruta_nodo, raiz)
	ur.add_do_method(self, "_seleccionar", ev)
	ur.add_undo_method(self, "_seleccionar", obj)
	ur.commit_action()

func _seleccionar(n: Node) -> void:
	if not is_instance_valid(n):
		return
	var s := EditorInterface.get_selection()
	s.clear()
	s.add_node(n)
	seleccion_cambiada.call_deferred()

func _crear_ruta(obj: Node3D) -> Node3D:
	var r := Node3D.new()
	r.name = "Ruta_" + str(obj.name)
	var base := obj.global_position if obj.is_inside_tree() else obj.position
	r.position = base
	var pts := [Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(4, 0, 4), Vector3(0, 0, 4)]
	for i in pts.size():
		var m := Marker3D.new()
		m.name = "Punto%d" % (i + 1)
		m.position = pts[i]
		m.gizmo_extents = 0.5
		r.add_child(m)
	return r

func _ur_ruta(ur: EditorUndoRedoManager, obj: Node, r: Node3D, raiz: Node) -> void:
	var padre := obj.get_parent() if obj != raiz else obj
	ur.add_do_method(padre, "add_child", r, true)
	ur.add_do_property(r, "owner", raiz)
	for m in r.get_children():
		ur.add_do_property(m, "owner", raiz)
	ur.add_do_reference(r)
	ur.add_undo_method(padre, "remove_child", r)

func _poner_ruta(datos: Array, ruta: String) -> Array:
	for ev in datos:
		for ac in ev.acciones:
			if ac.p.get("ruta", "") == "__RUTA__":
				ac.p.ruta = ruta
	return datos

func _aplicar_plantilla(id: int) -> void:
	var t: Array = Plantillas.lista()[id]
	var obj := _objeto()
	if obj == null:
		return
	var res := Plantillas.crear(t[1], str(obj.name))
	var datos: Array = res.datos
	if nodo == null:
		_anadir_eventos(datos, res.get("ruta", false))
		return
	var raiz := EditorInterface.get_edited_scene_root()
	var ruta_nodo: Node3D = null
	if res.get("ruta", false) and obj is Node3D:
		ruta_nodo = _crear_ruta(obj)
		datos = _poner_ruta(datos, ("../" if obj == raiz else "../../") + ruta_nodo.name)
	var nuevos := _copia()
	nuevos.append_array(datos)
	if ruta_nodo:
		var ur := plugin.get_undo_redo()
		ur.create_action("Eventos: plantilla " + t[1], UndoRedo.MERGE_DISABLE, nodo)
		ur.add_do_property(nodo, "datos", nuevos)
		ur.add_undo_property(nodo, "datos", _copia())
		_ur_ruta(ur, obj, ruta_nodo, raiz)
		ur.add_do_method(self, "_tras_cambio", nodo.datos.size(), -1)
		ur.add_undo_method(self, "_tras_cambio", _ev_sel, -1)
		ur.commit_action()
	else:
		_cambiar(nuevos, "plantilla " + t[1], nodo.datos.size())

# ================================================================ Eventos
func _nuevo_evento(k: int) -> void:
	if nodo == null:
		return
	var id: String = _claves_ev[k]
	var ev := Cat.nuevo_evento(id)
	var crear := func():
		var n := _copia()
		n.append(ev)
		_cambiar(n, "nuevo evento", n.size() - 1)
	if Cat.EVENTOS[id].p.is_empty():
		crear.call()
	else:
		_dialogo(Cat.EVENTOS[id], ev.p, crear)

func _editar_evento() -> void:
	if nodo == null or _ev_sel < 0:
		return
	var n := _copia()
	var ev: Dictionary = n[_ev_sel]
	var def: Dictionary = Cat.EVENTOS.get(ev.e, {})
	if def.is_empty() or def.p.is_empty():
		return
	_dialogo(def, ev.p, func(): _cambiar(n, "editar evento"))

func _duplicar_evento() -> void:
	if nodo == null or _ev_sel < 0:
		return
	var n := _copia()
	n.insert(_ev_sel + 1, n[_ev_sel].duplicate(true))
	_cambiar(n, "duplicar evento", _ev_sel + 1)

func _mover_evento(d: int) -> void:
	var j := _ev_sel + d
	if nodo == null or _ev_sel < 0 or j < 0 or j >= nodo.datos.size():
		return
	var n := _copia()
	var x = n[_ev_sel]
	n[_ev_sel] = n[j]
	n[j] = x
	_cambiar(n, "mover evento", j)

func _borrar_evento() -> void:
	if nodo == null or _ev_sel < 0:
		return
	var n := _copia()
	n.remove_at(_ev_sel)
	_cambiar(n, "borrar evento", mini(_ev_sel, n.size() - 1))

func _cambiar_una_vez(v: bool) -> void:
	if nodo == null or _ev_sel < 0:
		return
	var n := _copia()
	n[_ev_sel].una_vez = v
	_cambiar(n, "una vez")

# ================================================================ Acciones
## Índice del "Fin" que cierra el bloque que empieza en i (o i si no es bloque).
func _fin_de(acs: Array, i: int) -> int:
	if not Cat.abre_bloque(acs[i].get("a", "")):
		return i
	var nivel := 0
	for k in range(i, acs.size()):
		var id: String = acs[k].get("a", "")
		if Cat.abre_bloque(id):
			nivel += 1
		elif id == "fin_si":
			nivel -= 1
			if nivel == 0:
				return k
	return acs.size() - 1

func _nueva_accion(k: int) -> void:
	if nodo == null or _ev_sel < 0:
		return
	var id: String = _claves_ac[k]
	var ac := Cat.nueva_accion(id)
	var pos := _accion_sel()
	var crear := func():
		var n := _copia()
		var acs: Array = n[_ev_sel].acciones
		var en := acs.size() if pos < 0 else pos + 1
		acs.insert(en, ac)
		if Cat.abre_bloque(id):
			acs.insert(en + 1, Cat.nueva_accion("fin_si"))
		_cambiar(n, "nueva acción", _ev_sel, en)
	if Cat.ACCIONES[id].p.is_empty():
		crear.call()
	else:
		_dialogo(Cat.ACCIONES[id], ac.p, crear)

func _editar_accion() -> void:
	var i := _accion_sel()
	if i < 0:
		return
	var n := _copia()
	var ac: Dictionary = n[_ev_sel].acciones[i]
	var def: Dictionary = Cat.ACCIONES.get(ac.a, {})
	if def.is_empty() or def.p.is_empty():
		return
	_dialogo(def, ac.p, func(): _cambiar(n, "editar acción", _ev_sel, i))

func _duplicar_accion() -> void:
	var i := _accion_sel()
	if i < 0:
		return
	var n := _copia()
	var acs: Array = n[_ev_sel].acciones
	var f := _fin_de(acs, i)
	var trozo := acs.slice(i, f + 1).duplicate(true)
	for k in trozo.size():
		acs.insert(f + 1 + k, trozo[k])
	_cambiar(n, "duplicar acción", _ev_sel, f + 1)

func _mover_accion(d: int) -> void:
	var i := _accion_sel()
	if i < 0:
		return
	var n := _copia()
	var acs: Array = n[_ev_sel].acciones
	var j := i + d
	if j < 0 or j >= acs.size():
		return
	var x = acs[i]
	acs[i] = acs[j]
	acs[j] = x
	_cambiar(n, "mover acción", _ev_sel, j)

func _borrar_accion() -> void:
	var i := _accion_sel()
	if i < 0:
		return
	var n := _copia()
	var acs: Array = n[_ev_sel].acciones
	var id: String = acs[i].a
	if Cat.abre_bloque(id):
		# borra el Si / Repetir con su "Si no" y su "Fin" (lo de dentro se queda)
		var f := _fin_de(acs, i)
		var nivel := 0
		var quitar := [i]
		for k in range(i + 1, f + 1):
			var idk: String = acs[k].a
			if Cat.abre_bloque(idk):
				nivel += 1
			elif idk == "fin_si":
				if nivel == 0:
					quitar.append(k)
				nivel -= 1
			elif idk == "si_no" and nivel == 0:
				quitar.append(k)
		quitar.reverse()
		for k in quitar:
			acs.remove_at(k)
	else:
		acs.remove_at(i)
	_cambiar(n, "borrar acción", _ev_sel, mini(i, acs.size() - 1))

func _copiar() -> void:
	var i := _accion_sel()
	if i < 0:
		return
	var acs: Array = nodo.datos[_ev_sel].acciones
	_clip = acs.slice(i, _fin_de(acs, i) + 1).duplicate(true)

func _pegar() -> void:
	if _clip.is_empty() or nodo == null or _ev_sel < 0:
		return
	var n := _copia()
	var acs: Array = n[_ev_sel].acciones
	var pos := _accion_sel()
	var en := acs.size() if pos < 0 else pos + 1
	for k in _clip.size():
		acs.insert(en + k, _clip[k].duplicate(true))
	_cambiar(n, "pegar acciones", _ev_sel, en)

func _teclas_ev(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_DELETE:
		_borrar_evento()
		accept_event()

func _teclas_ac(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: InputEventKey = e
	if k.keycode == KEY_DELETE:
		_borrar_accion()
	elif k.ctrl_pressed and k.keycode == KEY_C:
		_copiar()
	elif k.ctrl_pressed and k.keycode == KEY_V:
		_pegar()
	elif k.ctrl_pressed and k.keycode == KEY_D:
		_duplicar_accion()
	else:
		return
	accept_event()

# ================================================================ Formulario de parámetros
func _dialogo(def: Dictionary, p: Dictionary, al_ok: Callable) -> void:
	for c in _dlg_caja.get_children():
		c.queue_free()
	_dlg.title = def.n
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	_dlg_caja.add_child(grid)
	var lectores := {}
	for prm in def.p:
		var l := Label.new()
		l.text = prm[1]
		l.custom_minimum_size.x = 190
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(l)
		var ctrl := _control(prm, p.get(prm[0], prm[3]), lectores)
		ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(ctrl)
	_al_ok = func():
		for k in lectores:
			p[k] = lectores[k].call()
		al_ok.call()
	var alto: int = 90 + def.p.size() * 40
	for prm in def.p:
		if prm[2] == "largo":
			alto += 100
	_dlg.popup_centered(Vector2i(620, mini(alto, 620)))

func _control(prm: Array, v, lectores: Dictionary) -> Control:
	var clave: String = prm[0]
	var tipo: String = prm[2]
	match tipo:
		"largo":
			var te := TextEdit.new()
			te.text = str(v)
			te.custom_minimum_size = Vector2(320, 120)
			te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			lectores[clave] = func(): return te.text
			return te
		"num", "int":
			var sb := SpinBox.new()
			sb.min_value = -100000
			sb.max_value = 100000
			sb.step = 1 if tipo == "int" else 0.05
			sb.rounded = tipo == "int"
			sb.value = float(v)
			sb.select_all_on_focus = true
			lectores[clave] = func(): return int(sb.value) if tipo == "int" else snappedf(sb.value, 0.001)
			return sb
		"bool":
			var cb := CheckBox.new()
			cb.button_pressed = bool(v)
			cb.text = "Sí"
			cb.toggled.connect(func(x): cb.text = "Sí" if x else "No")
			cb.text = "Sí" if bool(v) else "No"
			lectores[clave] = func(): return cb.button_pressed
			return cb
		"opc":
			var ob := OptionButton.new()
			var ops: Array = prm[4]
			for o in ops:
				ob.add_item(str(o))
			ob.select(maxi(0, ops.find(v)))
			lectores[clave] = func(): return ops[ob.selected]
			return ob
		"accion":
			var ob2 := OptionButton.new()
			var acciones := _acciones_proyecto()
			if not str(v) in acciones:
				acciones.push_front(str(v))
			for a in acciones:
				ob2.add_item(a)
			ob2.select(acciones.find(str(v)))
			lectores[clave] = func(): return acciones[ob2.selected]
			return ob2
		"vec3":
			var hb := HBoxContainer.new()
			var sbs := []
			var vv: Vector3 = v if v is Vector3 else Vector3.ZERO
			for k in 3:
				var s := SpinBox.new()
				s.min_value = -100000
				s.max_value = 100000
				s.step = 0.05
				s.value = vv[k]
				s.prefix = ["x", "y", "z"][k]
				s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				s.select_all_on_focus = true
				hb.add_child(s)
				sbs.append(s)
			lectores[clave] = func(): return Vector3(sbs[0].value, sbs[1].value, sbs[2].value)
			return hb
		"nodo":
			var hb2 := HBoxContainer.new()
			var le := LineEdit.new()
			le.text = str(v)
			le.placeholder_text = "(este objeto)"
			le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb2.add_child(le)
			var b := Button.new()
			b.text = "Elegir…"
			b.icon = _icono("NodePath") if EditorInterface.get_editor_theme().has_icon("NodePath", "EditorIcons") else null
			b.pressed.connect(func(): _elegir_nodo(le))
			hb2.add_child(b)
			var bj := Button.new()
			bj.text = "Jugador"
			bj.tooltip_text = "El jugador (grupo Jugador / Player)"
			bj.pressed.connect(func(): le.text = "@jugador")
			hb2.add_child(bj)
			lectores[clave] = func(): return le.text.strip_edges()
			return hb2
		"escena", "sonido", "recurso":
			var hb3 := HBoxContainer.new()
			var le3 := LineEdit.new()
			le3.text = str(v)
			le3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb3.add_child(le3)
			var b3 := Button.new()
			b3.icon = _icono("Folder")
			b3.tooltip_text = "Buscar archivo"
			var filtros: PackedStringArray
			match tipo:
				"escena": filtros = ["*.tscn, *.scn ; Escenas"]
				"sonido": filtros = ["*.wav, *.ogg, *.mp3 ; Sonidos"]
				_: filtros = ["*.%s" % prm[4]]
			b3.pressed.connect(func():
				_archivos.filters = filtros
				_archivo_cb = func(f): le3.text = f
				_archivos.popup_file_dialog())
			hb3.add_child(b3)
			lectores[clave] = func(): return le3.text.strip_edges()
			return hb3
		"var", "obj":
			var hb4 := HBoxContainer.new()
			var le4 := LineEdit.new()
			le4.text = str(v)
			le4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb4.add_child(le4)
			var mb := MenuButton.new()
			mb.icon = _icono("GuiOptionArrow") if EditorInterface.get_editor_theme().has_icon("GuiOptionArrow", "EditorIcons") else null
			mb.text = "" if mb.icon else "▾"
			mb.tooltip_text = "Nombres ya usados en esta escena"
			var usados := _nombres_usados(tipo)
			for u in usados:
				mb.get_popup().add_item(u)
			mb.disabled = usados.is_empty()
			mb.get_popup().index_pressed.connect(func(i): le4.text = usados[i])
			hb4.add_child(mb)
			lectores[clave] = func(): return le4.text.strip_edges().replace(" ", "_")
			return hb4
	var le5 := LineEdit.new()
	le5.text = str(v)
	lectores[clave] = func(): return le5.text
	return le5

func _acciones_proyecto() -> Array:
	var out := []
	for p in ProjectSettings.get_property_list():
		var n: String = p.name
		if n.begins_with("input/"):
			out.append(n.substr(6))
	for a in ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right"]:
		if not a in out:
			out.append(a)
	return out

func _nombres_usados(tipo: String) -> Array:
	var raiz := EditorInterface.get_edited_scene_root()
	var out := []
	if raiz == null:
		return out
	var todos := raiz.find_children("*", "Node", true, false)
	todos.append(raiz)
	for n in todos:
		if es_eventos(n):
			for ev in n.datos:
				if tipo == "var" and ev.get("e") == "variable":
					_anadir_unico(out, ev.p.get("var", ""))
				for ac in ev.get("acciones", []):
					_anadir_unico(out, ac.p.get(tipo, ""))
	out.sort()
	return out

func _anadir_unico(a: Array, v) -> void:
	var s := str(v)
	if s != "" and not s in a:
		a.append(s)

func _elegir_nodo(le: LineEdit) -> void:
	EditorInterface.popup_node_selector(func(ruta: NodePath):
		if ruta.is_empty() or nodo == null:
			return
		var raiz := EditorInterface.get_edited_scene_root()
		var n: Node = raiz.get_node_or_null(ruta)
		if n == null and raiz.get_parent():
			n = raiz.get_parent().get_node_or_null(ruta)
		if n == null:
			return
		le.text = "" if n == nodo.get_parent() else str(nodo.get_path_to(n)))
