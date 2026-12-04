extends CanvasLayer
## MinijuegoCodigo — un teclado en pantalla (diseñado con menu_designer).
## El jugador pulsa teclas hasta formar el código correcto. Al acertar emite
## "completado"; si se llena mal, parpadea en rojo y se reinicia.
##
## Uso:
##   var mj = preload("res://escenas/minijuegos/codigo/codigo.tscn").instantiate()
##   mj.codigo = "1234"
##   add_child(mj)
##   mj.completado.connect(_cuando_acierta)
##   mj.cancelado.connect(_cuando_cancela)

signal completado
signal cancelado

## El código correcto que hay que introducir.
@export var codigo: String = "1234"
## Menú (teclado) diseñado con el addon.
const MENU := "res://menus/codigo.json"
## Si true, bloquea al jugador mientras el minijuego está abierto.
@export var bloquear_jugador: bool = true

var _menu: Control
var _entrada: String = ""
var _resuelto: bool = false

func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS

	var UIMenu := load("res://addons/menu_designer/runtime/ui_menu.gd")
	_menu = UIMenu.new()
	_menu.set("menu_file", MENU)
	_menu.set("back_action", true)   # Esc = cancelar
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	if _menu.has_signal("action"):
		_menu.connect("action", _on_accion)
	add_child(_menu)

	var jug := get_tree().get_first_node_in_group("Jugador")
	if bloquear_jugador and jug and jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(true)

	_actualizar_pantalla()

func _on_accion(action_name: String, element_id: String, _value) -> void:
	if _resuelto:
		return
	match action_name:
		"tecla":
			# El carácter está al final del id: "tecla_7" -> "7"
			var ch := element_id.substr(element_id.rfind("_") + 1)
			_anadir(ch)
		"borrar":
			if _entrada.length() > 0:
				_entrada = _entrada.substr(0, _entrada.length() - 1)
				_actualizar_pantalla()
		"back":
			_cerrar(false)

func _anadir(ch: String) -> void:
	if _entrada.length() >= codigo.length():
		return
	_entrada += ch
	_actualizar_pantalla()

	if _entrada.length() == codigo.length():
		if _entrada == codigo:
			_acertar()
		else:
			_fallar()

func _acertar() -> void:
	_resuelto = true
	if _menu.has_method("set_element_text"):
		_menu.set_element_text("pista", "CORRECTO")
	await get_tree().create_timer(0.8).timeout
	_cerrar(true)

func _fallar() -> void:
	# Parpadeo rojo y reinicio de la entrada.
	if _menu.has_method("set_element_text"):
		_menu.set_element_text("pista", "INCORRECTO")
	for i in 3:
		if _menu.has_method("set_element_text"):
			_menu.set_element_text("pantalla", "X X X X")
		await get_tree().create_timer(0.1).timeout
		_entrada = ""
		_actualizar_pantalla()
		await get_tree().create_timer(0.1).timeout
	if _menu.has_method("set_element_text"):
		_menu.set_element_text("pista", "Introduce el codigo")

func _actualizar_pantalla() -> void:
	# Muestra lo introducido y guiones para lo que falta: "12 _ _"
	var partes: Array[String] = []
	for i in codigo.length():
		partes.append(_entrada[i] if i < _entrada.length() else "_")
	if _menu.has_method("set_element_text"):
		_menu.set_element_text("pantalla", " ".join(partes))

func _cerrar(exito: bool) -> void:
	var jug := get_tree().get_first_node_in_group("Jugador")
	if bloquear_jugador and jug and jug.has_method("bloquear_jugador"):
		jug.bloquear_jugador(false)
	if exito:
		completado.emit()
	else:
		cancelado.emit()
	queue_free()
