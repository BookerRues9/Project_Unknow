@tool
class_name ExportarLP
extends RefCounted
## Convierte un ModeloLP en nodos de Godot: una articulación (Node3D) por pieza
## con su MeshInstance3D, y un AnimationPlayer con las animaciones.

## Construye los nodos. Devuelve {raiz, pivotes: {id: Node3D}, mallas: {id: MeshInstance3D}}.
static func construir(modelo: ModeloLP, gltf: bool = false) -> Dictionary:
	var raiz := Node3D.new()
	raiz.name = _nombre_nodo(modelo.nombre)
	var pivotes := {}
	var mallas := {}
	var mat_modelo = modelo
	if gltf:
		mat_modelo = modelo.duplicate()
		mat_modelo.material = "estandar"
	for p in modelo.partes:
		var piv := Node3D.new()
		piv.name = _nombre_nodo(p.nombre)
		piv.position = p.pos
		piv.rotation_degrees = p.rot
		piv.visible = p.get("visible", true)
		var mi := MeshInstance3D.new()
		mi.name = "malla"
		mi.mesh = MallaLP.malla(p, MallaLP.material(mat_modelo, p))
		piv.add_child(mi)
		pivotes[int(p.id)] = piv
		mallas[int(p.id)] = mi
	for p in modelo.partes:
		var padre: Node = pivotes.get(int(p.padre), raiz)
		padre.add_child(pivotes[int(p.id)])
	return {"raiz": raiz, "pivotes": pivotes, "mallas": mallas}

## Crea el AnimationPlayer con todas las animaciones (y RESET).
static func animaciones(modelo: ModeloLP, raiz: Node3D, pivotes: Dictionary) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "Animaciones"
	raiz.add_child(ap)
	var lib := AnimationLibrary.new()
	var reset := Animation.new()
	reset.length = 0.001
	for p in modelo.partes:
		var ruta := _ruta(raiz, pivotes[int(p.id)])
		var tr := reset.add_track(Animation.TYPE_VALUE)
		reset.track_set_path(tr, ruta + ":rotation")
		reset.track_insert_key(tr, 0.0, Vector3(p.rot) * (PI / 180.0))
		var tp := reset.add_track(Animation.TYPE_VALUE)
		reset.track_set_path(tp, ruta + ":position")
		reset.track_insert_key(tp, 0.0, p.pos)
	lib.add_animation("RESET", reset)
	for a in modelo.animaciones:
		lib.add_animation(a.nombre, _animacion(modelo, a, raiz, pivotes))
	ap.add_animation_library("", lib)
	return ap

static func _animacion(modelo: ModeloLP, a: Dictionary, raiz: Node3D, pivotes: Dictionary) -> Animation:
	var anim := Animation.new()
	var dur := float(a.get("duracion", 1.0))
	anim.length = dur
	anim.loop_mode = Animation.LOOP_LINEAR if a.get("bucle", false) else Animation.LOOP_NONE
	# Piezas que aparecen en alguna clave
	var usadas := {}
	for c in a.get("claves", []):
		for id in c.poses:
			usadas[int(id)] = true
	for id in usadas:
		var p := modelo.buscar(id)
		if p.is_empty() or not pivotes.has(id):
			continue
		var ruta := _ruta(raiz, pivotes[id])
		var tr := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(tr, ruta + ":rotation")
		anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
		var tp := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(tp, ruta + ":position")
		anim.track_set_interpolation_type(tp, Animation.INTERPOLATION_LINEAR)
		var tiempos := []
		for c in a.claves:
			if c.poses.has(id):
				tiempos.append(float(c.t))
		if a.get("bucle", false) and not tiempos.has(dur):
			tiempos.append(dur) # cerrar el bucle con la pose inicial
		if not tiempos.has(0.0):
			tiempos.append(0.0)
		tiempos.sort()
		for t in tiempos:
			var ps := AnimLP.pose(a, id, minf(t, dur - 0.0001) if a.get("bucle", false) and t >= dur else t)
			if a.get("bucle", false) and t >= dur:
				ps = AnimLP.pose(a, id, 0.0)
			anim.track_insert_key(tr, t, (Vector3(p.rot) + ps.rot) * (PI / 180.0))
			anim.track_insert_key(tp, t, Vector3(p.pos) + ps.mov)
	return anim

static func _ruta(raiz: Node, n: Node) -> String:
	return str(raiz.get_path_to(n)) if raiz.is_inside_tree() else _ruta_manual(raiz, n)

static func _ruta_manual(raiz: Node, n: Node) -> String:
	var partes := []
	var x := n
	while x and x != raiz:
		partes.push_front(str(x.name))
		x = x.get_parent()
	return "/".join(partes)

static func _nombre_nodo(s: String) -> String:
	var n := s.validate_node_name().replace(" ", "_")
	return n if n != "" else "pieza"

static func _dueno(n: Node, raiz: Node) -> void:
	for c in n.get_children():
		c.owner = raiz
		_dueno(c, raiz)

## Guarda el modelo como escena .tscn (lista para instanciar en tus niveles).
static func guardar_escena(modelo: ModeloLP, ruta: String) -> Error:
	var r := construir(modelo)
	var raiz: Node3D = r.raiz
	animaciones(modelo, raiz, r.pivotes)
	_dueno(raiz, raiz)
	var ps := PackedScene.new()
	var err := ps.pack(raiz)
	raiz.free()
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
	return ResourceSaver.save(ps, ruta)

## Exporta a .glb (para abrirlo en Blender u otros programas).
static func exportar_glb(modelo: ModeloLP, ruta: String) -> Error:
	var r := construir(modelo, true)
	var raiz: Node3D = r.raiz
	animaciones(modelo, raiz, r.pivotes)
	_dueno(raiz, raiz)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(raiz, st)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
		err = doc.write_to_filesystem(st, ProjectSettings.globalize_path(ruta))
	raiz.free()
	return err
