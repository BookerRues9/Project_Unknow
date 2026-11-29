@tool
@icon("res://addons/camaras/icons/zona.svg")
class_name ZonaCamara3D
extends Area3D
## Trigger multiuso. Cuando el jugador entra (o entra y pulsa un botón) puede:
##  - cambiar la cámara a un PuntoCamara3D (el que tenga como hijo o el que elijas)
##  - cambiar de escena (puerta / pasar de habitación) y aparecer en un PuntoEntrada3D
##  - mostrar un diálogo, sonar un sonido, enviar un mensaje a Eventos
## y emite las señales jugador_entro / jugador_salio / activado.

signal jugador_entro(jugador: Node3D)
signal jugador_salio(jugador: Node3D)
signal activado(jugador: Node3D)

## Nombre del PuntoEntrada3D donde aparecerá el jugador en la escena siguiente.
static var entrada_pendiente := ""
static var _cargada_ms := 0

enum AccionCamara { NADA, USAR_PUNTO, VOLVER_A_NORMAL }
enum Activar { AL_TOCAR, TOCAR_Y_BOTON }

## Al tocar: en cuanto el jugador entra. Tocar y botón: tiene que estar dentro y pulsar el botón.
@export var activar: Activar = Activar.AL_TOCAR
## Botón (acción del Mapa de entrada) para «Tocar y botón».
@export var boton := "action_z"
## Texto que aparece encima cuando puedes pulsar el botón (vacío = nada).
@export var aviso := "!"

@export_group("Cámara")
## Qué hace con la cámara al entrar.
@export var accion_camara: AccionCamara = AccionCamara.USAR_PUNTO
## PuntoCamara3D a usar. Vacío = el primero que tenga como hijo.
@export var punto_camara: NodePath
## Al salir, la cámara vuelve a elegir sola.
@export var al_salir_volver := true
## Segundos de transición (-1 = la del punto / la cámara).
@export_range(-1.0, 10.0, 0.05) var transicion := -1.0

@export_group("Zona")
## Tamaño de la caja (cambia la colisión y la caja de color).
@export var tamano := Vector3(2, 2, 2):
	set(v): tamano = v.max(Vector3(0.05, 0.05, 0.05)); _aplicar_tamano()
## Color de la caja en el editor.
@export var color_editor := Color(1.0, 0.45, 0.1, 0.3):
	set(v): color_editor = v; _aplicar_tamano()
## Mostrar la caja también en el juego (para depurar).
@export var mostrar_en_juego := false
## Solo funciona la primera vez.
@export var una_vez := false

@export_group("Cambiar de escena")
## Escena a la que lleva (vacío = no cambia de escena). Útil para puertas.
@export_file("*.tscn", "*.scn") var escena := ""
## Nombre del PuntoEntrada3D de la otra escena donde aparecerá el jugador.
@export var entrada := ""
## Nivel de corrupción de tu SceneTransition.
@export_range(0, 10) var corrupcion := 0

@export_group("Diálogo y sonido")
## Diálogo al activarse (cada línea es una página). Usa tu caja Dialogue.
@export_multiline var dialogo := ""
## Sonido al activarse.
@export var sonido: AudioStream

@export_group("Mensajes (Eventos)")
## Mensaje para «Al recibir un mensaje» de Eventos al entrar / salir.
@export var mensaje_al_entrar := ""
@export var mensaje_al_salir := ""

var jugador_dentro := false
var _jugador: Node3D
var _activado_dentro := false
var _aviso_lbl: Label3D
var _usada := false
var _cam_previa: Camera3D
var _caja: MeshInstance3D

func _ready() -> void:
	# si ya tiene una caja de colisión, el tamaño empieza siendo el de esa caja
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			tamano = c.shape.size
			break
	_aplicar_tamano()
	if Engine.is_editor_hint():
		set_process(false)
		return
	monitoring = true
	body_entered.connect(_entro)
	body_exited.connect(_salio)
	if _caja:
		_caja.visible = mostrar_en_juego

static func es_jugador(n: Node) -> bool:
	for g in ["Jugador", "Player", "jugador", "player"]:
		if n.is_in_group(g):
			return true
	return false

func _entro(b: Node3D) -> void:
	if not es_jugador(b):
		return
	# recién cargada la escena (p. ej. aparecimos encima de la puerta): no activar
	if Time.get_ticks_msec() - _cargada_ms < 400 and escena != "":
		return
	jugador_dentro = true
	_jugador = b
	jugador_entro.emit(b)
	_enviar(mensaje_al_entrar)
	if activar == Activar.AL_TOCAR:
		_activar(b)

func _salio(b: Node3D) -> void:
	if not es_jugador(b) or not jugador_dentro:
		return
	jugador_dentro = false
	_mostrar_aviso(false)
	if _activado_dentro:
		_activado_dentro = false
		_al_salir(b)
	jugador_salio.emit(b)
	_enviar(mensaje_al_salir)

func _process(_d: float) -> void:
	if Engine.is_editor_hint() or activar != Activar.TOCAR_Y_BOTON or not jugador_dentro:
		return
	var ocupado := _dialogo_abierto()
	_mostrar_aviso(not ocupado and not (una_vez and _usada))
	if not ocupado and InputMap.has_action(boton) and Input.is_action_just_pressed(boton):
		_activar(_jugador)

## Ejecuta todo lo que hace el trigger (también lo puedes llamar desde código).
func _activar(b: Node3D) -> void:
	if una_vez and _usada:
		return
	_usada = true
	_activado_dentro = true
	_mostrar_aviso(false)
	if sonido:
		var pl := AudioStreamPlayer.new()
		pl.stream = sonido
		add_child(pl)
		pl.finished.connect(pl.queue_free)
		pl.play()
	if escena == "":
		_al_entrar(b)
	activado.emit(b)
	if dialogo.strip_edges() != "":
		await _decir(Array(dialogo.split("\n", false)))
	if escena != "":
		cambiar_escena()

## Puedes sobrescribirlas en un script que herede de este (llama a super()).
func _al_entrar(_b: Node3D) -> void:
	match accion_camara:
		AccionCamara.USAR_PUNTO:
			var p := _punto()
			if p:
				usar_punto(p)
		AccionCamara.VOLVER_A_NORMAL:
			volver_camara()

func _al_salir(_b: Node3D) -> void:
	if accion_camara == AccionCamara.USAR_PUNTO and al_salir_volver:
		volver_camara()

func _punto() -> Camera3D:
	if not punto_camara.is_empty():
		return get_node_or_null(punto_camara) as Camera3D
	for c in get_children():
		if c is Camera3D:
			return c
	return null

func _director() -> Node:
	for d in get_tree().get_nodes_in_group("camara_juego"):
		if d.get_viewport() == get_viewport():
			return d
	return null

func usar_punto(p: Camera3D) -> void:
	var d := _director()
	if d and p.has_method("es_punto_camara"):
		d.forzar(p, transicion)
	else:
		# sin CamaraJuego3D: usamos el punto como cámara directamente
		var actual := get_viewport().get_camera_3d()
		if actual != p:
			_cam_previa = actual
		p.make_current()

func volver_camara() -> void:
	var d := _director()
	if d:
		d.liberar(transicion)
	elif is_instance_valid(_cam_previa):
		_cam_previa.make_current()
		_cam_previa = null

func _enviar(m: String) -> void:
	if m == "":
		return
	var j := get_node_or_null("/root/Juego")
	if j and j.has_method("enviar"):
		j.enviar(m)

# ------------------------------------------------------------ tamaño y caja visible
func _aplicar_tamano() -> void:
	if not is_inside_tree():
		return
	var cs: CollisionShape3D = null
	for c in get_children():
		if c is CollisionShape3D:
			cs = c
			break
	if cs == null:
		cs = CollisionShape3D.new()
		add_child(cs, false, Node.INTERNAL_MODE_FRONT)
	var bs := cs.shape as BoxShape3D
	if bs == null or not bs.size.is_equal_approx(tamano):
		bs = BoxShape3D.new()  # nueva para no cambiar las otras copias del trigger
		bs.size = tamano
		cs.shape = bs
	_caja = null
	for c in get_children():
		if c is MeshInstance3D:
			_caja = c
			break
	if _caja == null:
		if not Engine.is_editor_hint() and not mostrar_en_juego:
			return
		_caja = MeshInstance3D.new()
		add_child(_caja, false, Node.INTERNAL_MODE_FRONT)
	var bm := _caja.mesh as BoxMesh
	if bm == null or not bm.size.is_equal_approx(tamano):
		bm = BoxMesh.new()
		bm.size = tamano
		_caja.mesh = bm
	_caja.position = cs.position
	_caja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _caja.material_override as StandardMaterial3D
	if m == null or not m.albedo_color.is_equal_approx(color_editor):
		m = StandardMaterial3D.new()
		m.albedo_color = color_editor
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_caja.material_override = m

# ------------------------------------------------------------ escenas, diálogos, aviso
## Cambia a la escena del trigger usando tu SceneTransition (o Juego, o el cambio normal).
func cambiar_escena() -> void:
	if escena == "" or not ResourceLoader.exists(escena):
		push_warning("Trigger: no existe la escena " + escena)
		return
	entrada_pendiente = entrada
	if _jugador and _jugador.has_method("bloquear_jugador"):
		_jugador.bloquear_jugador(true)
	var st := get_node_or_null("/root/SceneTransition")
	if st and st.has_method("change_scene"):
		st.change_scene(escena, corrupcion)
		return
	var j := get_node_or_null("/root/Juego")
	if j and j.has_method("cambiar_escena"):
		j.cambiar_escena(escena, corrupcion)
		return
	get_tree().change_scene_to_file.call_deferred(escena)

static func marcar_carga() -> void:
	_cargada_ms = Time.get_ticks_msec()

func _dialogo_abierto() -> bool:
	var d := get_node_or_null("/root/Dialogue")
	if d and "visible" in d and d.visible:
		return true
	var j := get_node_or_null("/root/Juego")
	return j != null and j.has_method("ocupado") and j.ocupado()

func _decir(lineas: Array) -> void:
	var j := get_node_or_null("/root/Juego")
	if j and j.has_method("dialogo"):
		await j.dialogo(lineas)
		return
	var d := get_node_or_null("/root/Dialogue")
	if d and d.has_method("iniciar"):
		d.iniciar(lineas)
		await get_tree().process_frame
		while is_instance_valid(d) and d.visible:
			await get_tree().process_frame

func _mostrar_aviso(si: bool) -> void:
	if aviso == "":
		return
	if _aviso_lbl == null:
		if not si:
			return
		_aviso_lbl = Label3D.new()
		_aviso_lbl.text = aviso
		_aviso_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_aviso_lbl.no_depth_test = true
		_aviso_lbl.font_size = 64
		_aviso_lbl.outline_size = 14
		_aviso_lbl.pixel_size = 0.005
		_aviso_lbl.modulate = Color("#ffe066")
		add_child(_aviso_lbl, false, Node.INTERNAL_MODE_BACK)
		_aviso_lbl.position = Vector3(0, tamano.y * 0.5 + 0.4, 0)
	_aviso_lbl.visible = si
