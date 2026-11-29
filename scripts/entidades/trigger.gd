@tool
extends Area3D
## Trigger3D — disparador multiuso para el nivel.
## Es @tool: en el editor dibuja su zona de detección como una caja translúcida,
## sincronizada con la forma "Forma". Para cambiar el tamaño, selecciona "Forma"
## y arrastra sus puntos naranjas.
##
## Al activarse puede: cambiar de escena/habitación (respetando los PuntoEntrada3D),
## mostrar un diálogo, y emitir la señal "activado" para que conectes CUALQUIER
## evento propio desde el editor.
##
## Se configura todo en el Inspector. Detecta al jugador por el grupo "Jugador".
## Nodo esperado: "Forma" (CollisionShape3D). Ajusta su caja al área que quieras.

enum Modo { AL_ENTRAR, AL_INTERACTUAR }

## Señal para enganchar eventos propios desde el editor (o por código).
signal activado(jugador: Node)

@export_group("Activación")
## AL_ENTRAR: se dispara al entrar el jugador. AL_INTERACTUAR: entrar + presionar Z.
@export var modo: Modo = Modo.AL_ENTRAR
## Si true, solo funciona una vez.
@export var una_vez: bool = false
@export var grupo_jugador: String = "Jugador"

@export_group("Cambiar de escena")
## Escena a la que se cambia (vacío = no cambia de escena).
@export_file("*.tscn") var escena: String = ""
## Nombre del PuntoEntrada3D de la escena destino donde aparece el jugador.
@export var entrada: String = ""
## Nivel de corrupción del fundido (lo pasa a SceneTransition).
@export var corrupcion: int = 0

@export_group("Diálogo")
## Claves de Lang que se dicen al activarse. Si también hay escena, primero
## habla y al terminar cambia de sala.
@export var dialogos: Array[String] = []

@export_group("Cámara")
## PuntoCamara3D al que se moverá la cámara al activarse (vacío = no toca la cámara).
@export var punto_camara: NodePath
## CamaraJuego3D del nivel. Vacío = la busca sola (grupo "camara_juego").
@export var camara_juego: NodePath
## Si true, al salir del trigger la cámara vuelve a seguir al jugador.
@export var liberar_al_salir: bool = false

var _usado: bool = false
var _cerca: bool = false
var _forzo_camara: bool = false
var _vista: MeshInstance3D   # caja de color visible solo en el editor

func _ready() -> void:
	if Engine.is_editor_hint():
		_actualizar_vista()
		return
	body_entered.connect(_on_entrar)
	body_exited.connect(_on_salir)

func _process(_delta: float) -> void:
	# Solo en el editor: mantener la caja de color igual que la forma de colisión.
	if Engine.is_editor_hint():
		_actualizar_vista()

func _actualizar_vista() -> void:
	var forma := get_node_or_null("Forma") as CollisionShape3D
	if forma == null or not (forma.shape is BoxShape3D):
		if is_instance_valid(_vista):
			_vista.visible = false
		return
	if not is_instance_valid(_vista):
		_vista = MeshInstance3D.new()
		_vista.mesh = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.8, 1.0, 0.18)   # celeste translúcido
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vista.material_override = mat
		add_child(_vista)   # sin owner: no se guarda en la escena
	var box := forma.shape as BoxShape3D
	(_vista.mesh as BoxMesh).size = box.size
	_vista.transform = forma.transform
	_vista.visible = true

func _on_entrar(body: Node) -> void:
	if not _es_jugador(body):
		return
	_cerca = true
	if modo == Modo.AL_ENTRAR:
		_activar(body)

func _on_salir(body: Node) -> void:
	if _es_jugador(body):
		_cerca = false
		if liberar_al_salir and _forzo_camara:
			var cam := _buscar_camara()
			if cam and cam.has_method("liberar"):
				cam.liberar()
			_forzo_camara = false

func _unhandled_input(event: InputEvent) -> void:
	if modo != Modo.AL_INTERACTUAR or not _cerca:
		return
	var dlg := get_node_or_null("/root/Dialog")
	if dlg and dlg.activo:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z:
		_activar(_buscar_jugador())
		get_viewport().set_input_as_handled()

# ================================================================= activación

func _activar(jugador: Node) -> void:
	if una_vez and _usado:
		return
	_usado = true

	activado.emit(jugador)   # <-- engancha aquí tus eventos propios

	_mover_camara()

	var dlg := get_node_or_null("/root/Dialog")
	var hay_dialogo := dlg != null and not dialogos.is_empty()
	if hay_dialogo:
		for clave in dialogos:
			dlg.message(clave)

	if escena != "":
		if hay_dialogo:
			# Habla primero; cambia de sala cuando el diálogo termine.
			dlg.dialogo_terminado.connect(_cambiar_escena, CONNECT_ONE_SHOT)
		else:
			_cambiar_escena()

func _cambiar_escena() -> void:
	if not ResourceLoader.exists(escena):
		push_warning("Trigger3D: no existe la escena '%s'" % escena)
		return

	# Deja dicho en qué PuntoEntrada3D debe aparecer el jugador en la escena destino.
	ZonaCamara3D.entrada_pendiente = entrada

	var jugador := _buscar_jugador()
	if jugador and jugador.has_method("bloquear_jugador"):
		jugador.bloquear_jugador(true)

	var st := get_node_or_null("/root/SceneTransition")
	if st and st.has_method("change_scene"):
		st.change_scene(escena, corrupcion)
	else:
		get_tree().change_scene_to_file.call_deferred(escena)

# ================================================================= util

func _es_jugador(n: Node) -> bool:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		if n.is_in_group(g):
			return true
	return false

func _buscar_jugador() -> Node:
	for g in [grupo_jugador, "Jugador", "Player", "jugador", "player"]:
		var nodos := get_tree().get_nodes_in_group(g)
		if nodos.size() > 0:
			return nodos[0]
	return null

# ================================================================= cámara

func _mover_camara() -> void:
	if punto_camara.is_empty():
		return
	var punto := get_node_or_null(punto_camara)
	var cam := _buscar_camara()
	if cam and punto and cam.has_method("forzar"):
		cam.forzar(punto)
		_forzo_camara = true

func _buscar_camara() -> Node:
	if not camara_juego.is_empty():
		var c := get_node_or_null(camara_juego)
		if c:
			return c
	var lista := get_tree().get_nodes_in_group("camara_juego")
	return lista[0] if lista.size() > 0 else null
