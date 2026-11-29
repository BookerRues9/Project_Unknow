extends Node

var config_path = "user://virtualcontrolconfig.ini"

# Valores por defecto
var opacity: float = 0.5
var deadzone: float = 0.5
var h_deadzone: float = 0.5
var v_deadzone: float = 0.5
var max_drag_radius: float = 20.6 # Este es tu arrastre por defecto exacto

# Vectores de Posición y Tamaño (Escala)
var pos_z = Vector2(490, 362)
var scale_z = Vector2(3, 3)

var pos_x = Vector2(571, 323)
var scale_x = Vector2(3, 3)

var pos_c = Vector2(652, 284)
var scale_c = Vector2(3, 3)

var pos_joy = Vector2(100, 346)
var scale_joy = Vector2(3, 3)

func _ready():
	load_config()

func load_config():
	var config = ConfigFile.new()
	if config.load(config_path) == OK:
		opacity = config.get_value("CONTROLLER_CONFIG", "Opacity", 0.5)
		deadzone = config.get_value("CONTROLLER_CONFIG", "DeadZone", 0.5)
		h_deadzone = config.get_value("CONTROLLER_CONFIG", "HDeadzone", 0.5)
		v_deadzone = config.get_value("CONTROLLER_CONFIG", "VDeadzone", 0.5)
		max_drag_radius = config.get_value("CONTROLLER_CONFIG", "MaxDrag", 50.0)
		
		# Z
		pos_z.x = config.get_value("CONTROLLER_CONFIG", "Z_PosX", 490)
		pos_z.y = config.get_value("CONTROLLER_CONFIG", "Z_PosY", 362)
		scale_z.x = config.get_value("CONTROLLER_CONFIG", "Z_Scale", 3)
		scale_z.y = scale_z.x
		
		# X
		pos_x.x = config.get_value("CONTROLLER_CONFIG", "X_PosX", 571)
		pos_x.y = config.get_value("CONTROLLER_CONFIG", "X_PosY", 323)
		scale_x.x = config.get_value("CONTROLLER_CONFIG", "X_Scale", 3)
		scale_x.y = scale_x.x
		
		# C
		pos_c.x = config.get_value("CONTROLLER_CONFIG", "C_PosX", 652)
		pos_c.y = config.get_value("CONTROLLER_CONFIG", "C_PosY", 284)
		scale_c.x = config.get_value("CONTROLLER_CONFIG", "C_Scale", 3)
		scale_c.y = scale_c.x
		
		# Joystick
		pos_joy.x = config.get_value("CONTROLLER_CONFIG", "Joy_PosX", 100)
		pos_joy.y = config.get_value("CONTROLLER_CONFIG", "Joy_PosY", 346)
		scale_joy.x = config.get_value("CONTROLLER_CONFIG", "Joy_Scale", 3)
		scale_joy.y = scale_joy.x
	else:
		# Si no existe, lo crea con los valores por defecto
		save_config()

func save_config():
	# Función de utilidad por si en el futuro haces un menú para editarlos
	var config = ConfigFile.new()
	config.set_value("CONTROLLER_CONFIG", "Opacity", opacity)
	config.set_value("CONTROLLER_CONFIG", "DeadZone", deadzone)
	config.set_value("CONTROLLER_CONFIG", "HDeadzone", h_deadzone)
	config.set_value("CONTROLLER_CONFIG", "VDeadzone", v_deadzone)
	config.set_value("CONTROLLER_CONFIG", "MaxDrag", max_drag_radius)
	# Aquí guardarías también las posiciones...
	config.save(config_path)
