@tool
extends EditorPlugin
## Botón "Cámaras" en la barra del visor 3D.

const PUNTO := preload("runtime/punto_camara_3d.gd")
const DIRECTOR := preload("runtime/camara_juego_3d.gd")
const ZONA := preload("runtime/zona_camara_3d.gd")

var _menu: MenuButton

func _enter_tree() -> void:
	_menu = MenuButton.new()
	_menu.text = "Cámaras"
	_menu.icon = load("res://addons/camaras/icons/punto.svg")
	_menu.flat = true
	var pm := _menu.get_popup()
	pm.add_item("Nuevo punto de cámara desde esta vista", 0)
	pm.add_item("Mover el punto seleccionado a esta vista", 1)
	pm.add_separator()
	pm.add_item("Añadir CamaraJuego3D (desde esta vista)", 2)
	pm.add_item("Añadir ZonaCamara3D (trigger) con su punto", 3)
	pm.id_pressed.connect(_al_elegir)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, _menu)

func _exit_tree() -> void:
	if _menu:
		remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, _menu)
		_menu.queue_free()

func _vista() -> Transform3D:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	var cam := vp.get_camera_3d() if vp else null
	return cam.global_transform if cam else Transform3D.IDENTITY

func _padre() -> Node:
	var raiz := EditorInterface.get_edited_scene_root()
	var sel := EditorInterface.get_selection().get_selected_nodes()
	if sel.size() == 1 and sel[0] != raiz and not sel[0] is Camera3D and sel[0] is Node3D and not sel[0].get_script() == ZONA:
		return sel[0].get_parent()
	return raiz

func _nombre(padre: Node, base: String) -> String:
	var n := base
	var i := 2
	while padre.has_node(NodePath(n)):
		n = "%s%d" % [base, i]
		i += 1
	return n

func _crear(nodo: Node, padre: Node, xf: Transform3D, accion: String) -> void:
	var raiz := EditorInterface.get_edited_scene_root()
	var ur := get_undo_redo()
	ur.create_action(accion)
	ur.add_do_method(padre, "add_child", nodo, true)
	ur.add_do_property(nodo, "owner", raiz)
	for c in nodo.get_children():
		ur.add_do_property(c, "owner", raiz)
	ur.add_do_property(nodo, "global_transform", xf)
	ur.add_do_reference(nodo)
	ur.add_undo_method(padre, "remove_child", nodo)
	ur.add_do_method(self, "_seleccionar", nodo)
	ur.commit_action()

func _seleccionar(n: Node) -> void:
	var s := EditorInterface.get_selection()
	s.clear()
	s.add_node(n)

func _al_elegir(id: int) -> void:
	var raiz := EditorInterface.get_edited_scene_root()
	if raiz == null:
		return
	var vista := _vista()
	match id:
		0:
			var p: Camera3D = PUNTO.new()
			var padre := _padre()
			p.name = _nombre(padre, "PuntoCamara")
			_crear(p, padre, vista, "Nuevo punto de cámara")
		1:
			var sel := EditorInterface.get_selection().get_selected_nodes()
			if sel.size() == 1 and sel[0] is Node3D:
				var ur := get_undo_redo()
				ur.create_action("Mover punto a la vista")
				ur.add_do_property(sel[0], "global_transform", vista)
				ur.add_undo_property(sel[0], "global_transform", sel[0].global_transform)
				ur.commit_action()
		2:
			var d: Camera3D = DIRECTOR.new()
			d.name = _nombre(raiz, "CamaraJuego")
			_crear(d, raiz, vista, "Añadir CamaraJuego3D")
		3:
			var z: Area3D = ZONA.new()
			var padre2 := _padre()
			z.name = _nombre(padre2, "ZonaCamara")
			var p2: Camera3D = PUNTO.new()
			p2.name = "Punto"
			p2.activacion = 2
			z.add_child(p2)
			# la zona va delante de la vista, en el suelo; el punto, donde está la vista
			var delante := vista.origin - vista.basis.z * 5.0
			delante.y = 1.0 if delante.y > 1.0 else delante.y
			var zx := Transform3D(Basis(), delante)
			p2.transform = zx.affine_inverse() * vista
			_crear(z, padre2, zx, "Añadir ZonaCamara3D")

func _mensaje(t: String) -> void:
	var d := AcceptDialog.new()
	d.title = "Cámaras"
	d.dialog_text = t
	EditorInterface.get_base_control().add_child(d)
	d.popup_centered()
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
