@tool
@icon("res://addons/eventos/icons/eventos.svg")
class_name Eventos
extends Node
## Eventos estilo GameMaker: ponlo como HIJO de cualquier objeto (NPC, enemigo,
## puerta, cofre, zona…) y edita sus eventos en el panel "Eventos" de abajo.
## No hace falta escribir código.

signal llego

const JUEGO_SCRIPT := "res://addons/eventos/runtime/juego.gd"
const Cat = preload("catalogo.gd")

## Los eventos y sus acciones (se editan en el panel "Eventos").
@export_storage var datos: Array = []
## Si está apagado, este objeto no reacciona a nada.
@export var activo := true

@export_group("Movimiento")
## Velocidad por defecto al moverse.
@export var velocidad := 2.0
## Cae con gravedad (solo CharacterBody3D).
@export var gravedad := true
## Gira el modelo hacia donde camina (no aplica a sprites).
@export var girar_al_moverse := true

@export_group("Animaciones (vacío = automático)")
## AnimationPlayer o AnimatedSprite3D/2D. Vacío = lo busca solo.
@export var animador: NodePath
## Animación al estar quieto. Puedes usar {dir} → left/right/up/down.
@export var anim_quieto := ""
## Animación al caminar. Ej: "caminar" o "walk_{dir}".
@export var anim_caminar := ""
## Animación al correr (velocidad 3.5 o más).
@export var anim_correr := ""

var objeto: Node
var J: Node
var _evs: Array = []
var _corriendo := {}
var _modo := "quieto"
var _modo_p := {}
var _destino := Vector3.ZERO
var _tiene_destino := false
var _ruta_i := 0
var _pausa := 0.0
var _casa := Vector3.ZERO
var _frente := Vector3.FORWARD
var _moviendo := false
var _ult_dir := "down"
var _anim_nodo: Node
var _tiempo := 0.0

# ================================================================ Inicio
func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		set_physics_process(false)
		return
	objeto = get_parent()
	J = obtener_juego(get_tree())
	if objeto == null:
		return
	if J.hecho(clave_de(objeto, "destruido")):
		objeto.queue_free.call_deferred()
		return
	_casa = _pos(objeto)
	if objeto is Node3D:
		_frente = -(objeto as Node3D).global_transform.basis.z
	_anim_nodo = _buscar_animador(objeto) if animador.is_empty() else get_node_or_null(animador)
	J.mensaje.connect(_al_mensaje)
	J.variable_cambiada.connect(_al_variable)
	for i in datos.size():
		_preparar(i)
	_restaurar_destruidos.call_deferred()

static func obtener_juego(tree: SceneTree) -> Node:
	var j := tree.root.get_node_or_null("Juego")
	if j == null:
		j = load(JUEGO_SCRIPT).new()
		tree.root.add_child.call_deferred(j)
	return j

func _preparar(i: int) -> void:
	var ev: Dictionary = datos[i]
	var p: Dictionary = ev.get("p", {})
	var st := {"i": i, "id": ev.get("e", ""), "p": p, "arbol": compilar(ev.get("acciones", [])),
		"una_vez": ev.get("una_vez", false), "t": 0.0, "dentro": false, "viendo": false, "visto": false, "sin_ver": 0.0, "aviso": null}
	_evs.append(st)
	match st.id:
		"inicio":
			_disparar.call_deferred(st)
		"cada":
			st.t = float(p.get("seg", 2.0))
		"tocar", "dejar_tocar":
			_crear_area(st)
		"variable":
			_al_variable.call_deferred(str(p.get("var", "")), null)
		"interactuar":
			if str(p.get("aviso", "")) != "" and objeto is Node3D:
				var l := Label3D.new()
				l.text = str(p.aviso)
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.no_depth_test = true
				l.font_size = 64
				l.outline_size = 14
				l.pixel_size = 0.005
				l.modulate = Color("#ffe066")
				l.position = Vector3(0, float(p.get("altura", 1.6)), 0)
				l.visible = false
				objeto.add_child.call_deferred(l)
				st.aviso = l

func _restaurar_destruidos() -> void:
	for ev in datos:
		for ac in ev.get("acciones", []):
			if ac.get("a") == "destruir" and ac.p.get("recordar", true) and str(ac.p.get("nodo", "")) != "":
				var n := _nodo(ac.p.nodo)
				if n and J.hecho(clave_de(n, "destruido")):
					n.queue_free()

# ================================================================ Claves (para recordar)
## Clave única de un nodo dentro de su nivel (para "una vez" y "destruido").
static func clave_de(n: Node, que: String) -> String:
	var raiz := n
	while raiz.get_parent() and not raiz.get_parent() is Viewport:
		raiz = raiz.get_parent()
	return "%s:%s:%s" % [raiz.scene_file_path.get_file().get_basename(), str(raiz.get_path_to(n)), que]

# ================================================================ Disparadores
func _al_mensaje(nombre: String) -> void:
	for st in _evs:
		if st.id == "mensaje" and str(st.p.get("nombre", "")) == nombre:
			_disparar(st)

func _al_variable(nombre: String, _v) -> void:
	for st in _evs:
		if st.id == "variable" and str(st.p.get("var", "")) == nombre:
			var ok: bool = J.comparar(J.valor(nombre), str(st.p.get("comp", "=")), st.p.get("valor", "0"))
			if ok and not st.dentro:
				_disparar(st)
			st.dentro = ok

func _crear_area(st: Dictionary) -> void:
	var area: Node = null
	var radio := float(st.p.get("radio", 0.8))
	if objeto is Area3D or objeto is Area2D:
		area = objeto
	elif objeto is Node3D:
		var a := Area3D.new()
		a.name = "ZonaEventos"
		a.collision_layer = 0
		a.collision_mask = 0xFFFFFFFF
		a.monitorable = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = radio
		cs.shape = sh
		cs.position.y = 0.5
		a.add_child(cs)
		objeto.add_child.call_deferred(a)
		area = a
	elif objeto is Node2D:
		var a2 := Area2D.new()
		a2.collision_layer = 0
		a2.collision_mask = 0xFFFFFFFF
		var cs2 := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = radio * 32.0 if radio < 8.0 else radio
		cs2.shape = c
		a2.add_child(cs2)
		objeto.add_child.call_deferred(a2)
		area = a2
	if area == null:
		return
	if st.id == "tocar":
		area.body_entered.connect(func(b): if J.es_jugador(b): _disparar(st))
	else:
		area.body_exited.connect(func(b): if J.es_jugador(b): _disparar(st))

func _pulsado(accion: String) -> bool:
	return InputMap.has_action(accion) and Input.is_action_just_pressed(accion)

func _physics_process(delta: float) -> void:
	if objeto == null or not is_instance_valid(objeto):
		return
	_tiempo += delta
	if activo:
		_revisar_eventos(delta)
	_mover(delta)

func _revisar_eventos(delta: float) -> void:
	var j: Node = J.jugador()
	var d := INF
	if j and j is Node and j.is_inside_tree():
		d = _pos(objeto).distance_to(_pos(j))
	for st in _evs:
		var p: Dictionary = st.p
		match st.id:
			"cada":
				st.t -= delta
				if st.t <= 0.0:
					st.t = float(p.get("seg", 2.0)) + randf_range(0.0, float(p.get("azar", 0.0)))
					_disparar(st)
			"interactuar":
				var cerca := d <= float(p.get("dist", 1.6))
				var libre: bool = not J.ocupado() and not J.jugador_bloqueado() and not _corriendo.has(st.i) and not _ya_hecho(st)
				if st.aviso:
					st.aviso.visible = cerca and libre
					st.aviso.position.y = float(p.get("altura", 1.6)) + sin(_tiempo * 5.0) * 0.06
				if cerca and libre and _pulsado(str(p.get("accion", "action_z"))):
					_disparar(st)
			"cerca":
				var c := d <= float(p.get("dist", 4.0))
				if c and not st.dentro:
					_disparar(st)
				st.dentro = c
			"lejos":
				var c2 := d <= float(p.get("dist", 4.0))
				if not c2 and st.dentro:
					_disparar(st)
				st.dentro = c2
			"pulsar":
				if not J.ocupado() and _pulsado(str(p.get("accion", "action_z"))):
					_disparar(st)
			"ver":
				var v := puede_ver(float(p.get("dist", 8.0)), float(p.get("angulo", 120.0)), bool(p.get("muros", true)))
				if v and not st.viendo:
					_disparar(st)
				st.viendo = v
			"perder":
				var ver_p := _params_vision()
				var v2 := puede_ver(ver_p[0], ver_p[1], ver_p[2])
				if v2:
					st.visto = true
					st.sin_ver = 0.0
				elif st.visto:
					st.sin_ver += delta
					if st.sin_ver >= float(p.get("seg", 2.0)):
						st.visto = false
						_disparar(st)

func _params_vision() -> Array:
	for st in _evs:
		if st.id == "ver":
			return [float(st.p.get("dist", 8.0)), float(st.p.get("angulo", 120.0)), bool(st.p.get("muros", true))]
	return [8.0, 120.0, true]

func _ya_hecho(st: Dictionary) -> bool:
	return st.una_vez and J.hecho(clave_de(objeto, "ev%d" % st.i))

## Lanza un evento a mano (por número), útil desde código.
func lanzar(indice: int) -> void:
	for st in _evs:
		if st.i == indice:
			_disparar(st)

func _disparar(st: Dictionary) -> void:
	if not activo or not is_inside_tree() or objeto == null or not is_instance_valid(objeto):
		return
	if _corriendo.has(st.i) or _ya_hecho(st):
		return
	if st.una_vez:
		J.marcar(clave_de(objeto, "ev%d" % st.i))
	_corriendo[st.i] = true
	var ctx := {"parar": false}
	await _bloque(st.arbol, ctx)
	_corriendo.erase(st.i)

# ================================================================ Intérprete
## Convierte la lista plana (con Si / Si no / Fin) en un árbol.
static func compilar(lista: Array) -> Array:
	var pos := [0]
	return _comp(lista, pos, 0)

static func _comp(lista: Array, pos: Array, nivel: int) -> Array:
	var out := []
	while pos[0] < lista.size():
		var ac: Dictionary = lista[pos[0]]
		var id: String = ac.get("a", "")
		if id == "fin_si" or id == "si_no":
			if nivel > 0:
				return out
			pos[0] += 1
			continue
		pos[0] += 1
		if Cat.abre_bloque(id):
			var n := {"a": id, "p": ac.get("p", {}), "si": _comp(lista, pos, nivel + 1), "no": []}
			if pos[0] < lista.size() and lista[pos[0]].get("a") == "si_no":
				pos[0] += 1
				n.no = _comp(lista, pos, nivel + 1)
			if pos[0] < lista.size() and lista[pos[0]].get("a") == "fin_si":
				pos[0] += 1
			out.append(n)
		elif id != "comentario":
			out.append({"a": id, "p": ac.get("p", {})})
	return out

func _vivo() -> bool:
	return is_instance_valid(self) and is_inside_tree() and is_instance_valid(objeto)

func _bloque(arbol: Array, ctx: Dictionary) -> void:
	for n in arbol:
		if ctx.parar or not _vivo():
			return
		if n.has("si"):
			if n.a == "repetir":
				var veces := int(n.p.get("veces", 3))
				var k := 0
				while (veces <= 0 or k < veces) and not ctx.parar and _vivo():
					await _bloque(n.si, ctx)
					k += 1
					if veces <= 0 and _vivo():
						await get_tree().process_frame
			elif condicion(n.a, n.p):
				await _bloque(n.si, ctx)
			else:
				await _bloque(n.no, ctx)
		else:
			await _accion(n.a, n.p, ctx)

func condicion(id: String, p: Dictionary) -> bool:
	var no := bool(p.get("no", false))
	match id:
		"si_var":
			return J.comparar(J.valor(str(p.get("var", ""))), str(p.get("comp", "=")), p.get("valor", "1"))
		"si_obj":
			return J.tiene(str(p.get("obj", "")), int(p.get("cant", 1))) != no
		"si_cerca":
			var j: Node = J.jugador()
			var c := j != null and _pos(objeto).distance_to(_pos(j)) <= float(p.get("dist", 3.0))
			return c != no
		"si_ve":
			return puede_ver(float(p.get("dist", 8.0)), 140.0, true) != no
		"si_azar":
			return randf() * 100.0 < float(p.get("prob", 50.0))
	return false

func _nodo(ruta) -> Node:
	var s := str(ruta)
	if s == "" or s == ".":
		return objeto
	if s == "@jugador":
		return J.jugador()
	return get_node_or_null(NodePath(s))

func _esperar(seg: float) -> void:
	if seg > 0.0:
		await get_tree().create_timer(seg).timeout

func _accion(id: String, p: Dictionary, ctx: Dictionary) -> void:
	match id:
		# ---------------- Historia
		"dialogo":
			var lineas := str(p.get("texto", "")).split("\n", false)
			if p.get("esperar", true):
				await J.dialogo(Array(lineas))
			else:
				J.dialogo(Array(lineas))
		"elegir":
			var r: int = await J.elegir(str(p.get("pregunta", "")), Array(str(p.get("opciones", "Sí|No")).split("|", false)))
			J.poner(str(p.get("var", "respuesta")), r)
		"texto":
			J.texto_pantalla(str(p.get("texto", "")), float(p.get("seg", 2.5)), str(p.get("pos", "Centro")))
			if p.get("esperar", false):
				await _esperar(float(p.get("seg", 2.5)))
		"esperar":
			await _esperar(float(p.get("seg", 1.0)))
		"esperar_boton":
			await get_tree().process_frame
			while _vivo() and not _pulsado(str(p.get("accion", "action_z"))):
				await get_tree().process_frame
		# ---------------- Jugador
		"bloquear":
			J.bloquear_jugador(bool(p.get("si", true)))
		"tp_jugador":
			var j: Node = J.jugador()
			var dest := _nodo(p.get("destino", ""))
			if j and dest:
				_set_pos(j, _pos(dest))
				if "velocity" in j:
					j.velocity = j.velocity * 0.0
		"mover_jugador":
			await _mover_jugador(_nodo(p.get("destino", "")))
		"anim_jugador":
			var j2: Node = J.jugador()
			if j2:
				_reproducir(_buscar_animador(j2), str(p.get("anim", "")))
		# ---------------- Movimiento
		"comportamiento":
			var tipos := {"Quedarse quieto": "quieto", "Perseguir al jugador": "perseguir", "Huir del jugador": "huir",
				"Patrullar": "patrullar", "Deambular": "deambular", "Seguir al jugador (de lejos)": "seguir"}
			_modo = tipos.get(str(p.get("tipo", "")), "quieto")
			_modo_p = p.duplicate()
			_tiene_destino = false
			_pausa = 0.0
			_ruta_i = _punto_mas_cercano() if _modo == "patrullar" else 0
		"ir_a":
			var dest2 := _nodo(p.get("destino", ""))
			if dest2 == null or dest2 == objeto:
				return
			_destino = _pos(dest2)
			_modo = "ir"
			_modo_p = {"vel": p.get("vel", velocidad)}
			if p.get("esperar", true):
				var limite := _pos(objeto).distance_to(_destino) / maxf(0.1, float(_modo_p.vel)) * 3.0 + 2.0
				var t := 0.0
				while _vivo() and _modo == "ir" and t < limite:
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
		"mirar":
			var obj: Node = _nodo(p.get("a", "")) if str(p.get("a", "")) != "" else J.jugador()
			if obj:
				_mirar_hacia(_pos(obj))
		"detener":
			_modo = "quieto"
		"teletransportar":
			var dest3 := _nodo(p.get("destino", ""))
			if dest3:
				_set_pos(objeto, _pos(dest3))
		"saltar":
			if objeto is CharacterBody3D:
				objeto.velocity.y = float(p.get("fuerza", 4.5))
			elif objeto is CharacterBody2D:
				objeto.velocity.y = -float(p.get("fuerza", 4.5)) * 60.0
		# ---------------- Condiciones
		"salir":
			ctx.parar = true
		# ---------------- Variables y objetos
		"var":
			J.operar(str(p.get("var", "")), str(p.get("op", "=")), p.get("valor", "0"))
		"dar":
			J.dar(str(p.get("obj", "")), int(p.get("cant", 1)))
			if p.get("aviso", true):
				var c := int(p.get("cant", 1))
				J.aviso("Obtuviste: %s%s" % [str(p.get("obj", "")), (" ×%d" % c) if c > 1 else ""])
		"quitar":
			J.quitar(str(p.get("obj", "")), int(p.get("cant", 1)))
		"mensaje":
			J.enviar(str(p.get("nombre", "")))
		"guardar":
			J.guardar(int(p.get("ranura", 1)))
		"cargar":
			J.cargar(int(p.get("ranura", 1)))
		# ---------------- Escena y objetos
		"escena":
			J.cambiar_escena(str(p.get("ruta", "")), int(p.get("corrupcion", 0)))
		"mostrar":
			var n := _nodo(p.get("nodo", ""))
			if n and "visible" in n:
				n.visible = bool(p.get("si", false))
		"activar":
			var n2 := _nodo(p.get("nodo", ""))
			if n2:
				var si := bool(p.get("si", false))
				n2.process_mode = Node.PROCESS_MODE_INHERIT if si else Node.PROCESS_MODE_DISABLED
				if "visible" in n2:
					n2.visible = si
		"destruir":
			var n3 := _nodo(p.get("nodo", ""))
			if n3:
				if p.get("recordar", true):
					J.marcar(clave_de(n3, "destruido"))
				if n3 == objeto or n3.is_ancestor_of(self):
					ctx.parar = true
				n3.queue_free()
		"crear":
			var ruta := str(p.get("escena", ""))
			if ResourceLoader.exists(ruta):
				var inst: Node = load(ruta).instantiate()
				var donde := _nodo(p.get("en", ""))
				objeto.get_parent().add_child(inst)
				if donde:
					_set_pos(inst, _pos(donde))
		"mover_nodo", "rotar_nodo":
			var n4 := _nodo(p.get("nodo", ""))
			if n4 == null:
				return
			var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			var seg := maxf(0.01, float(p.get("seg", 1.0)))
			if id == "mover_nodo":
				var m: Vector3 = p.get("mov", Vector3.ZERO)
				if n4 is Node3D:
					tw.tween_property(n4, "position", n4.position + m, seg)
				elif "position" in n4:
					tw.tween_property(n4, "position", n4.position + Vector2(m.x, m.y), seg)
			else:
				var r2: Vector3 = p.get("rot", Vector3.ZERO)
				if n4 is Node3D:
					tw.tween_property(n4, "rotation_degrees", n4.rotation_degrees + r2, seg)
				elif "rotation_degrees" in n4:
					tw.tween_property(n4, "rotation_degrees", n4.rotation_degrees + r2.z, seg)
			if p.get("esperar", true):
				await tw.finished
		"zona":
			var nz := _nodo(p.get("nodo", ""))
			var metodo_z := "romper" if str(p.get("que", "Romper")) == "Romper" else "aparecer"
			if nz and nz.has_method(metodo_z):
				if p.get("esperar", true):
					await nz.call(metodo_z, float(p.get("seg", 1.2)))
				else:
					nz.call(metodo_z, float(p.get("seg", 1.2)))
			else:
				push_warning("Eventos: %s no es una ZonaCorrupta3D ni CorrupcionMalla3D" % str(nz))
		"animacion":
			var n5 := _nodo(p.get("nodo", ""))
			var an: Node = _buscar_animador(n5) if n5 else null
			var nombre := str(p.get("anim", ""))
			if _reproducir(an, nombre) and p.get("esperar", false):
				if an is AnimationPlayer and an.get_animation(nombre).loop_mode == Animation.LOOP_NONE:
					await an.animation_finished
				elif (an is AnimatedSprite3D or an is AnimatedSprite2D) and not an.sprite_frames.get_animation_loop(nombre):
					await an.animation_finished
		# ---------------- Cámara y pantalla
		"camara":
			var cam := _nodo(p.get("cam", ""))
			if cam is Camera3D:
				await J.camara_a(cam, float(p.get("seg", 0.0)))
		"camara_volver":
			J.camara_volver()
		"temblor":
			J.temblor(objeto, float(p.get("fuerza", 0.15)), float(p.get("seg", 0.4)))
		"fundido":
			var colores := {"Negro": Color.BLACK, "Blanco": Color.WHITE, "Rojo": Color(0.6, 0, 0)}
			await J.fundido(str(p.get("tipo", "A negro")) == "A negro", float(p.get("seg", 0.6)), colores.get(str(p.get("color", "Negro")), Color.BLACK))
		"efecto":
			J.efecto_pantalla(str(p.get("shader", "")), float(p.get("seg", 1.0)))
		"quitar_efectos":
			J.quitar_efectos()
		# ---------------- Sonido
		"sonido":
			var ruta_s := str(p.get("sonido", ""))
			J.sonido(ruta_s, float(p.get("volumen", 0.0)), objeto if p.get("en_objeto", false) else null)
			if p.get("esperar", false) and ResourceLoader.exists(ruta_s):
				await _esperar((load(ruta_s) as AudioStream).get_length())
		"musica":
			J.musica(str(p.get("sonido", "")), float(p.get("volumen", -6.0)), float(p.get("fundido", 1.0)))
		"eco":
			J.efecto_sonido(str(p.get("preset", "")))
		# ---------------- Avanzado
		"llamar":
			var n6 := _nodo(p.get("nodo", ""))
			var metodo := str(p.get("metodo", ""))
			if n6 and n6.has_method(metodo):
				var args := []
				for a in str(p.get("args", "")).split(",", false):
					args.append(J.interpretar(a))
				await n6.callv(metodo, args)
			else:
				push_warning("Eventos: %s no tiene la función %s" % [str(n6), metodo])
		"propiedad":
			var n7 := _nodo(p.get("nodo", ""))
			if n7:
				n7.set(str(p.get("prop", "")), J.interpretar(p.get("valor", "")))
		"imprimir":
			print("[Eventos] ", objeto.name, ": ", J.rellenar(str(p.get("texto", ""))))

# ================================================================ Movimiento
func _pos(n: Node) -> Vector3:
	if n is Node3D:
		return n.global_position
	if n is Node2D:
		return Vector3(n.global_position.x, 0, n.global_position.y)
	return Vector3.ZERO

func _set_pos(n: Node, v: Vector3) -> void:
	if n is Node3D:
		n.global_position = v
	elif n is Node2D:
		n.global_position = Vector2(v.x, v.z)

static func _plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func _puntos_ruta() -> Array:
	var r: Node = _nodo(_modo_p.get("ruta", "")) if str(_modo_p.get("ruta", "")) != "" else null
	var out := []
	if r and r != objeto:
		for c in r.get_children():
			if c is Node3D or c is Node2D:
				out.append(_pos(c))
		if out.is_empty():
			out.append(_pos(r))
	return out

func _punto_mas_cercano() -> int:
	var pts := _puntos_ruta()
	var mejor := 0
	for k in pts.size():
		if _pos(objeto).distance_to(pts[k]) < _pos(objeto).distance_to(pts[mejor]):
			mejor = k
	return mejor

func _mover(delta: float) -> void:
	var aqui := _pos(objeto)
	var vel := float(_modo_p.get("vel", velocidad))
	var objetivo = null
	var j: Node = J.jugador() if J else null
	var pj := _pos(j) if j else aqui
	var dj := _plano(pj - aqui).length()
	if _pausa > 0.0:
		_pausa -= delta
	else:
		match _modo:
			"perseguir":
				if j and dj > 0.7:
					objetivo = pj
			"seguir":
				if j and dj > float(_modo_p.get("radio", 4.0)):
					objetivo = pj
			"huir":
				if j and dj < 14.0:
					objetivo = aqui + _plano(aqui - pj).normalized() * 2.0
			"patrullar":
				var pts := _puntos_ruta()
				if not pts.is_empty():
					_ruta_i = _ruta_i % pts.size()
					objetivo = pts[_ruta_i]
					if _plano(pts[_ruta_i] - aqui).length() < maxf(0.2, vel * delta * 2.0):
						_ruta_i = (_ruta_i + 1) % pts.size()
						_pausa = 0.6
						objetivo = null
			"deambular":
				if not _tiene_destino:
					var r := float(_modo_p.get("radio", 4.0))
					var ang := randf() * TAU
					_destino = _casa + Vector3(cos(ang), 0, sin(ang)) * randf_range(r * 0.3, r)
					_tiene_destino = true
				objetivo = _destino
				if _plano(_destino - aqui).length() < maxf(0.2, vel * delta * 2.0) or (_moviendo and objeto is CharacterBody3D and objeto.get_real_velocity().length() < 0.05 and _tiempo > 1.0):
					_tiene_destino = false
					_pausa = randf_range(1.0, 2.5)
					objetivo = null
			"ir":
				objetivo = _destino
				if _plano(_destino - aqui).length() < maxf(0.15, vel * delta * 1.5):
					_set_pos(objeto, Vector3(_destino.x, aqui.y, _destino.z) if objeto is Node3D else _destino)
					_modo = "quieto"
					objetivo = null
					llego.emit()
					for st in _evs:
						if st.id == "llegar":
							_disparar(st)
	var dir := Vector3.ZERO
	if objetivo != null:
		dir = _direccion(aqui, objetivo)
	var v := dir * vel
	_aplicar(v, delta)
	_animar(dir != Vector3.ZERO, dir, vel)

func _direccion(aqui: Vector3, objetivo: Vector3) -> Vector3:
	var agente: NavigationAgent3D = null
	for c in objeto.get_children():
		if c is NavigationAgent3D:
			agente = c
	if agente:
		agente.target_position = objetivo
		var sig := agente.get_next_path_position()
		var d := _plano(sig - aqui)
		if d.length() > 0.01:
			return d.normalized()
	var d2 := _plano(objetivo - aqui)
	return d2.normalized() if d2.length() > 0.001 else Vector3.ZERO

func _aplicar(v: Vector3, delta: float) -> void:
	var tiene_script := objeto.get_script() != null
	if objeto is CharacterBody3D:
		if _modo == "quieto" and not _moviendo and tiene_script:
			return
		var cb: CharacterBody3D = objeto
		cb.velocity.x = v.x
		cb.velocity.z = v.z
		if gravedad and not cb.is_on_floor():
			cb.velocity += cb.get_gravity() * delta
		cb.move_and_slide()
	elif objeto is CharacterBody2D:
		if v == Vector3.ZERO and tiene_script:
			return
		objeto.velocity = Vector2(v.x, v.z) * 1.0
		objeto.move_and_slide()
	elif v != Vector3.ZERO:
		_set_pos(objeto, _pos(objeto) + v * delta)
	if v.length() > 0.01:
		_frente = v.normalized()
		if girar_al_moverse and objeto is Node3D and not _es_sprite():
			var yaw := atan2(-v.x, -v.z)
			objeto.rotation.y = lerp_angle(objeto.rotation.y, yaw, minf(1.0, 12.0 * delta))

func _mirar_hacia(pos: Vector3) -> void:
	var d := _plano(pos - _pos(objeto))
	if d.length() < 0.01:
		return
	_frente = d.normalized()
	if objeto is Node3D and not _es_sprite():
		objeto.rotation.y = atan2(-d.x, -d.z)
	_ult_dir = _dir_nombre(d)
	var an := _anim_nodo
	if an is AnimatedSprite3D or an is AnimatedSprite2D:
		var nombre := _primera([anim_quieto] if anim_quieto != "" else ["idle_{dir}", "quieto_{dir}", "walk_{dir}", "caminar_{dir}"], an)
		if nombre != "":
			an.animation = nombre
			an.frame = 0
			an.stop()

## ¿Ve al jugador? (distancia, ángulo de visión y paredes)
func puede_ver(dist: float, angulo: float, muros: bool) -> bool:
	var j: Node = J.jugador()
	if j == null or not j.is_inside_tree() or objeto == null:
		return false
	var a := _pos(objeto)
	var b := _pos(j)
	if a.distance_to(b) > dist:
		return false
	var hacia := _plano(b - a)
	if angulo < 359.0 and hacia.length() > 0.05:
		if _plano(_frente).angle_to(hacia) > deg_to_rad(angulo * 0.5):
			return false
	if muros and objeto is Node3D:
		var espacio := (objeto as Node3D).get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.8, b + Vector3.UP * 0.6)
		var excl: Array[RID] = []
		if objeto is CollisionObject3D:
			excl.append(objeto.get_rid())
		q.exclude = excl
		var hit := espacio.intersect_ray(q)
		if not hit.is_empty() and hit.collider != j:
			return false
	return true

# ================================================================ Mover al jugador (cinemáticas)
func _mover_jugador(dest: Node) -> void:
	var j: Node = J.jugador()
	if j == null or dest == null:
		return
	var estaba: bool = J.jugador_bloqueado()
	J.bloquear_jugador(false)
	var acc := {"l": "move_left", "r": "move_right", "u": "move_up", "d": "move_down"}
	if not InputMap.has_action("move_left"):
		acc = {"l": "ui_left", "r": "ui_right", "u": "ui_up", "d": "ui_down"}
	var t := 0.0
	var ultima := _pos(j)
	var quieto := 0.0
	var recorrido := 0.0
	while _vivo() and is_instance_valid(j) and is_instance_valid(dest) and j.is_inside_tree() and dest.is_inside_tree() and t < 20.0:
		var d := _plano(_pos(dest) - _pos(j))
		if d.length() < 0.25:
			break
		var local := d.normalized()
		if j is Node3D:
			local = (j as Node3D).global_transform.basis.inverse() * local
		Input.action_press(acc.r, clampf(local.x, 0, 1))
		Input.action_press(acc.l, clampf(-local.x, 0, 1))
		Input.action_press(acc.d, clampf(local.z, 0, 1))
		Input.action_press(acc.u, clampf(-local.z, 0, 1))
		await get_tree().physics_frame
		if not is_instance_valid(j) or not j.is_inside_tree():
			break
		var dt := get_physics_process_delta_time()
		t += dt
		var paso := _pos(j).distance_to(ultima)
		recorrido += paso
		if paso < 0.002:
			quieto += dt
			if recorrido < 0.05 and quieto > 0.4:
				# el jugador no responde a los controles: lo movemos nosotros
				_set_pos(j, _pos(j) + d.normalized() * minf(d.length(), velocidad * dt))
				recorrido = 0.0
			elif recorrido >= 0.05 and quieto > 0.5:
				break  # chocó con algo (p. ej. el propio destino): ya llegó
		else:
			quieto = 0.0
		ultima = _pos(j)
	for a in acc.values():
		Input.action_release(a)
	if estaba:
		J.bloquear_jugador(true)

# ================================================================ Animaciones
func _es_sprite() -> bool:
	return _anim_nodo is AnimatedSprite3D or _anim_nodo is AnimatedSprite2D or objeto is Sprite3D or objeto is AnimatedSprite3D

static func _buscar_animador(n: Node) -> Node:
	if n == null:
		return null
	if n is AnimationPlayer or n is AnimatedSprite3D or n is AnimatedSprite2D:
		return n
	var ap := n.find_child("Animaciones", true, false)
	if ap is AnimationPlayer:
		return ap
	for tipo in ["AnimationPlayer", "AnimatedSprite3D", "AnimatedSprite2D"]:
		var lista := n.find_children("*", tipo, true, false)
		if not lista.is_empty():
			return lista[0]
	return null

static func _tiene(an: Node, nombre: String) -> bool:
	if nombre == "" or an == null:
		return false
	if an is AnimationPlayer:
		return an.has_animation(nombre)
	if an is AnimatedSprite3D or an is AnimatedSprite2D:
		return an.sprite_frames != null and an.sprite_frames.has_animation(nombre)
	return false

static func _reproducir(an: Node, nombre: String) -> bool:
	if not _tiene(an, nombre):
		if an != null and nombre != "":
			push_warning("Eventos: no existe la animación \"%s\" en %s" % [nombre, an.name])
		return false
	an.play(nombre)
	return true

func _dir_nombre(d: Vector3) -> String:
	if absf(d.x) > absf(d.z):
		return "right" if d.x > 0 else "left"
	return "down" if d.z > 0 else "up"

func _primera(cands: Array, an: Node) -> String:
	const ES := {"left": "izquierda", "right": "derecha", "up": "arriba", "down": "abajo"}
	for c in cands:
		var s := str(c)
		if s == "":
			continue
		for nombre in [s.replace("{dir}", _ult_dir), s.replace("{dir}", ES[_ult_dir])]:
			if _tiene(an, nombre):
				return nombre
	return ""

func _animar(moviendo: bool, dir: Vector3, vel: float) -> void:
	var an := _anim_nodo
	if moviendo:
		_ult_dir = _dir_nombre(dir)
	if an == null or not is_instance_valid(an):
		_moviendo = moviendo
		return
	if not moviendo and not _moviendo:
		return  # quieto: no tocar (así puedes poner tus propias animaciones)
	var nombre := ""
	if moviendo:
		var cands := []
		if vel >= 3.5:
			cands += [anim_correr] if anim_correr != "" else ["correr", "run", "correr_{dir}", "run_{dir}"]
		cands += [anim_caminar] if anim_caminar != "" else ["caminar", "walk", "caminar_{dir}", "walk_{dir}", "andar", "reptar", "aletear", "flotar", "move", "move_{dir}"]
		nombre = _primera(cands, an)
	else:
		nombre = _primera([anim_quieto] if anim_quieto != "" else ["quieto", "idle", "quieto_{dir}", "idle_{dir}", "reposo"], an)
	if nombre != "":
		var actual: String = an.current_animation if an is AnimationPlayer else str(an.animation)
		if actual != nombre or not an.is_playing():
			an.play(nombre)
	elif not moviendo:
		if an is AnimationPlayer:
			if an.has_animation("RESET"):
				an.play("RESET")
			else:
				an.stop()
		else:
			an.frame = 0
			an.stop()
	_moviendo = moviendo
