@tool
extends SubViewportContainer
## Vista 3D del Taller: cámara orbital, selección por rayo, herramientas de
## mover/rotar/escalar/pintar, cuadrícula y contorno de la pieza seleccionada.

signal pieza_clic(id: int)
signal cambio_inicio
signal cambio_fin
signal arrastrando
signal color_tomado(c: Color)

var t # taller.gd
var sv: SubViewport
var cam: Camera3D
var raiz_modelo: Node3D
var pivotes := {}
var mallas := {}
var yaw := 0.6
var pitch := -0.35
var dist := 4.0
var objetivo := Vector3(0, 0.8, 0)
var _contorno: MeshInstance3D
var _marcador: MeshInstance3D
var _alambre: MeshInstance3D
var _rejilla: MeshInstance3D
var _boton := 0
var _env_normal: Environment   # ambiente de trabajo (gris) para poder volver
var _env_bryce: Environment    # ambiente estilo Bryce (se crea al primer uso)
var _we: WorldEnvironment
var _piso_bryce: MeshInstance3D
var _sonda: ReflectionProbe
var _bryce := false
var _arrastre := false
var _movido := false
var _ultimo := Vector2.ZERO
var _acum := Vector2.ZERO

func _init() -> void:
	stretch = true
	focus_mode = Control.FOCUS_ALL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(300, 240)
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_2X
	sv.handle_input_locally = false
	add_child(sv)
	_we = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.21)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.6)
	e.ambient_light_energy = 0.8
	_we.environment = e
	_env_normal = e
	sv.add_child(_we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -30, 0)
	sol.light_energy = 0.9
	sv.add_child(sol)
	var sol2 := DirectionalLight3D.new()
	sol2.rotation_degrees = Vector3(-20, 150, 0)
	sol2.light_energy = 0.3
	sv.add_child(sol2)
	cam = Camera3D.new()
	cam.fov = 45
	cam.near = 0.02
	sv.add_child(cam)
	_rejilla = _linea_mi()
	sv.add_child(_rejilla)
	_dibujar_rejilla()
	_contorno = _linea_mi(true)
	sv.add_child(_contorno)
	_alambre = _linea_mi(false, 1.0)
	_alambre.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sv.add_child(_alambre)
	_marcador = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.radial_segments = 8
	sm.rings = 4
	_marcador.mesh = sm
	_marcador.material_override = _mat_linea(Color(1.0, 0.55, 0.1), true)
	_marcador.visible = false
	sv.add_child(_marcador)
	_camara()

func _linea_mi(encima := false, alpha := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	mi.material_override = _mat_linea(Color(1, 1, 1, alpha), encima)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _mat_linea(c: Color, encima: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.no_depth_test = encima
	m.render_priority = 10 if encima else 0
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _dibujar_rejilla() -> void:
	var im: ImmediateMesh = _rejilla.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-10, 11):
		var c := Color(1, 1, 1, 0.08) if i % 2 != 0 else Color(1, 1, 1, 0.16)
		if i == 0:
			c = Color(0.9, 0.3, 0.3, 0.6)
		im.surface_set_color(c)
		im.surface_add_vertex(Vector3(-5, 0, i * 0.5))
		im.surface_add_vertex(Vector3(5, 0, i * 0.5))
		if i == 0:
			im.surface_set_color(Color(0.3, 0.5, 0.95, 0.6))
		im.surface_add_vertex(Vector3(i * 0.5, 0, -5))
		im.surface_add_vertex(Vector3(i * 0.5, 0, 5))
	# Flecha que marca el frente del modelo (-Z)
	im.surface_set_color(Color(0.3, 0.9, 0.4, 0.8))
	for s in [[Vector3(0, 0.01, -0.3), Vector3(0, 0.01, -0.7)], [Vector3(0, 0.01, -0.7), Vector3(-0.1, 0.01, -0.55)], [Vector3(0, 0.01, -0.7), Vector3(0.1, 0.01, -0.55)]]:
		im.surface_add_vertex(s[0])
		im.surface_add_vertex(s[1])
	im.surface_end()
	_rejilla.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _camara() -> void:
	pitch = clampf(pitch, -1.5, 1.5)
	var dir := Vector3(cos(pitch) * sin(yaw), -sin(pitch), cos(pitch) * cos(yaw))
	var pos := objetivo + dir * dist
	cam.transform = Transform3D(Basis.looking_at(objetivo - pos, Vector3.UP), pos)

func vista(nombre: String) -> void:
	match nombre:
		"frente": yaw = PI; pitch = 0.0
		"lado": yaw = PI * 0.5; pitch = 0.0
		"arriba": yaw = PI; pitch = -1.49
		"tres": yaw = PI + 0.6; pitch = -0.35
	_camara()

## Encuadra todo el modelo.
func encuadrar() -> void:
	var aabb := AABB()
	var primero := true
	for id in mallas:
		var mi: MeshInstance3D = mallas[id]
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b := mi.global_transform * mi.get_aabb()
		aabb = b if primero else aabb.merge(b)
		primero = false
	if primero:
		objetivo = Vector3(0, 0.5, 0)
		dist = 3.0
	else:
		objetivo = aabb.get_center()
		dist = clampf(aabb.size.length() * 1.4, 0.8, 40.0)
	_camara()

# ------------------------------------------------------------------ modelo

func reconstruir(modelo: ModeloLP) -> void:
	if raiz_modelo:
		raiz_modelo.queue_free()
	var r := ExportarLP.construir(modelo)
	raiz_modelo = r.raiz
	pivotes = r.pivotes
	mallas = r.mallas
	sv.add_child(raiz_modelo)

func actualizar_malla(modelo: ModeloLP, p: Dictionary) -> void:
	var mi: MeshInstance3D = mallas.get(int(p.id))
	if mi:
		mi.mesh = MallaLP.malla(p, MallaLP.material(modelo, p))

func dibujar_seleccion(p: Dictionary, alambre_todo: bool, modelo: ModeloLP) -> void:
	var im: ImmediateMesh = _contorno.mesh
	im.clear_surfaces()
	_marcador.visible = false
	if not p.is_empty() and pivotes.has(int(p.id)):
		var piv: Node3D = pivotes[int(p.id)]
		_contorno.global_transform = piv.global_transform
		_lineas(im, p, Color(1.0, 0.7, 0.2))
		_marcador.global_position = piv.global_position
		_marcador.visible = true
	var aw: ImmediateMesh = _alambre.mesh
	aw.clear_surfaces()
	if alambre_todo and modelo:
		_alambre.global_transform = Transform3D.IDENTITY
		var empezado := false
		for q in modelo.partes:
			if not pivotes.has(int(q.id)) or not q.get("visible", true):
				continue
			var tr: Transform3D = pivotes[int(q.id)].global_transform
			for poly in MallaLP.poligonos(q):
				if not empezado:
					aw.surface_begin(Mesh.PRIMITIVE_LINES)
					empezado = true
				aw.surface_set_color(Color(1, 1, 1, 0.45))
				# Un poco hacia afuera para que no parpadee con la cara
				var n: Vector3 = (tr.basis * MallaLP._normal(poly)).normalized() * 0.002
				for i in poly.size():
					aw.surface_add_vertex(tr * poly[i] + n)
					aw.surface_add_vertex(tr * poly[(i + 1) % poly.size()] + n)
		if empezado:
			aw.surface_end()

func _lineas(im: ImmediateMesh, p: Dictionary, c: Color) -> void:
	var polys := MallaLP.poligonos(p)
	if polys.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_set_color(c)
	for poly in polys:
		for i in poly.size():
			im.surface_add_vertex(poly[i])
			im.surface_add_vertex(poly[(i + 1) % poly.size()])
	im.surface_end()

## Pieza bajo el ratón: {id, cara} o {}.
func elegir(pos: Vector2, modelo: ModeloLP) -> Dictionary:
	var origen := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var mejor := {}
	var mejor_d := INF
	for p in modelo.partes:
		var id := int(p.id)
		if not pivotes.has(id) or not pivotes[id].is_visible_in_tree():
			continue
		var tr: Transform3D = pivotes[id].global_transform
		var inv := tr.affine_inverse()
		var o := inv * origen
		var d := inv.basis * dir
		var hit := MallaLP.rayo(p, o, d)
		if hit.is_empty():
			continue
		var punto: Vector3 = tr * (o + d * float(hit.dist))
		var dd: float = punto.distance_to(origen)
		if dd < mejor_d:
			mejor_d = dd
			mejor = {"id": id, "cara": hit.cara}
	return mejor

# ------------------------------------------------------------------ ratón

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.pressed:
			grab_focus()
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if ev.pressed:
					dist = maxf(dist * 0.88, 0.2)
					_camara()
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					dist = minf(dist * 1.12, 80.0)
					_camara()
				accept_event()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				if ev.pressed:
					_boton = ev.button_index
					_ultimo = ev.position
					_acum = Vector2.ZERO
					_movido = false
					_arrastre = false
					if ev.button_index == MOUSE_BUTTON_LEFT:
						_clic_izq(ev)
					elif ev.button_index == MOUSE_BUTTON_RIGHT and t.herramienta == "pintar":
						var h := elegir(ev.position, t.modelo)
						if not h.is_empty():
							var p: Dictionary = t.modelo.buscar(h.id)
							color_tomado.emit(p.caras.get(h.cara, p.color))
				else:
					if _arrastre:
						cambio_fin.emit()
					_arrastre = false
					_boton = 0
				accept_event()
	elif ev is InputEventMouseMotion and _boton != 0:
		var d: Vector2 = ev.position - _ultimo
		_ultimo = ev.position
		_acum += d
		if _acum.length() > 3.0:
			_movido = true
		if _arrastre:
			_herramienta(d, ev)
		elif _boton == MOUSE_BUTTON_MIDDLE and ev.shift_pressed:
			var f := dist * 0.0018
			objetivo += (-cam.global_basis.x * d.x + cam.global_basis.y * d.y) * f
			_camara()
		else:
			yaw -= d.x * 0.008
			pitch += d.y * 0.008
			_camara()
		accept_event()

func _clic_izq(ev: InputEventMouseButton) -> void:
	var h := elegir(ev.position, t.modelo)
	if t.herramienta == "pintar":
		if not h.is_empty():
			cambio_inicio.emit()
			_arrastre = true
			t.pintar(h.id, h.cara)
		return
	if h.is_empty():
		if t.herramienta == "seleccionar":
			pieza_clic.emit(-1)
		return
	pieza_clic.emit(h.id)
	if t.herramienta in ["mover", "rotar", "escalar"]:
		cambio_inicio.emit()
		_arrastre = true

func _herramienta(d: Vector2, ev: InputEventMouseMotion) -> void:
	if t.herramienta == "pintar":
		var h := elegir(ev.position, t.modelo)
		if not h.is_empty():
			t.pintar(h.id, h.cara)
		return
	var p: Dictionary = t.seleccion()
	if p.is_empty():
		return
	var piv: Node3D = pivotes.get(int(p.id))
	if piv == null:
		return
	var padre_b: Basis = piv.get_parent().global_basis if piv.get_parent() is Node3D else Basis.IDENTITY
	match t.herramienta:
		"mover":
			var f := dist * 0.0022
			var w := (cam.global_basis.x * d.x - cam.global_basis.y * d.y) * f
			var local := padre_b.inverse() * w
			local = _eje(local)
			t.mover_seleccion(local)
		"rotar":
			if t.eje == "libre":
				var g := piv.global_basis
				g = Basis(cam.global_basis.y, d.x * 0.012) * Basis(cam.global_basis.x, d.y * 0.012) * g
				var loc := (padre_b.inverse() * g).orthonormalized()
				t.rotar_seleccion_a(loc.get_euler() * (180.0 / PI))
			else:
				var v := Vector3.ZERO
				v[{"x": 0, "y": 1, "z": 2}[t.eje]] = d.x * 0.6
				t.rotar_seleccion(v)
		"escalar":
			var k := 1.0 + (d.x - d.y) * 0.006
			t.escalar_seleccion(k)
	arrastrando.emit()

func _eje(v: Vector3) -> Vector3:
	match t.eje:
		"x": return Vector3(v.x, 0, 0)
		"y": return Vector3(0, v.y, 0)
		"z": return Vector3(0, 0, v.z)
	return v

# ============================================================ modo "Bryce" (preview)

## Alterna el ambiente de previsualización estilo Bryce 3D (cielo degradado,
## neblina, piso reflectante y sonda de reflejos). No cambia tus materiales.
func modo_bryce(on: bool) -> void:
	_bryce = on
	if on:
		if _env_bryce == null:
			_crear_ambiente_bryce()
		_we.environment = _env_bryce
	else:
		_we.environment = _env_normal
	if is_instance_valid(_piso_bryce):
		_piso_bryce.visible = on
	if is_instance_valid(_sonda):
		_sonda.visible = on
	# La rejilla de trabajo estorba en el modo Bryce
	if is_instance_valid(_rejilla):
		_rejilla.visible = not on

func esta_en_bryce() -> bool:
	return _bryce

func _crear_ambiente_bryce() -> void:
	var e := Environment.new()
	# --- Cielo degradado pastel ---
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.25, 0.42, 0.72)
	mat.sky_horizon_color = Color(0.78, 0.80, 0.86)
	mat.ground_horizon_color = Color(0.78, 0.80, 0.86)
	mat.ground_bottom_color = Color(0.55, 0.52, 0.5)
	mat.sun_angle_max = 30.0
	sky.sky_material = mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	# --- Neblina atmosférica (el sello de Bryce) ---
	e.fog_enabled = true
	e.fog_light_color = Color(0.80, 0.83, 0.88)
	e.fog_sun_scatter = 0.1
	e.fog_density = 0.04
	e.fog_aerial_perspective = 1.0
	# Reflejos un poco más realistas si están disponibles
	e.ssr_enabled = true
	e.ssr_max_steps = 32
	_env_bryce = e

	# --- Piso reflectante ---
	_piso_bryce = MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(60, 60)
	_piso_bryce.mesh = plano
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.22, 0.24, 0.28)
	pm.metallic = 0.6
	pm.roughness = 0.08
	_piso_bryce.mesh.surface_set_material(0, pm)
	_piso_bryce.position.y = 0.0
	_piso_bryce.visible = false
	sv.add_child(_piso_bryce)

	# --- Sonda de reflejos (cromo refleja el cielo) ---
	_sonda = ReflectionProbe.new()
	_sonda.size = Vector3(40, 40, 40)
	_sonda.position = Vector3(0, 4, 0)
	_sonda.visible = false
	sv.add_child(_sonda)
