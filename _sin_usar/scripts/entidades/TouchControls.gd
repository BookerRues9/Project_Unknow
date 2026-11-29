# touch_controls.gd
extends Control

@export_category("Texturas")
@export var sprite_joybase: Texture2D = null
@export var sprite_joystick: Texture2D = null
@export var sprite_btn_z: Texture2D = null
@export var sprite_btn_x: Texture2D = null
@export var sprite_btn_c: Texture2D = null

@export_range(0.1, 1.0) var controller_opacity: float = 0.8

var _joystick_touch_index: int = -1
var _current_touch_position: Vector2 = Vector2.ZERO
var joystick_current_pos: Vector2 = Vector2.ZERO

var _joy_upp: bool = false
var _joy_downp: bool = false
var _joy_leftp: bool = false
var _joy_rightp: bool = false

# Nodos visuales para los botones de acción
var btn_z_node: TextureButton
var btn_x_node: TextureButton
var btn_c_node: TextureButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crear_botones()

func _process(_delta: float) -> void:
	_actualizar_posiciones_botones()
	_procesar_joystick_gml()
	queue_redraw()

func _crear_botones() -> void:
	btn_z_node = _crear_boton_individual(sprite_btn_z, "action_z")
	btn_x_node = _crear_boton_individual(sprite_btn_x, "action_x")
	btn_c_node = _crear_boton_individual(sprite_btn_c, "action_c")
	add_child(btn_z_node)
	add_child(btn_x_node)
	add_child(btn_c_node)

func _crear_boton_individual(textura: Texture2D, accion: String) -> TextureButton:
	var btn = TextureButton.new()
	if textura:
		btn.texture_normal = textura
	else:
		var placeholder = PlaceholderTexture2D.new()
		placeholder.size = Vector2(64, 64)
		btn.texture_normal = placeholder
	btn.modulate.a = controller_opacity
	btn.button_down.connect(func(): _disparar_accion(accion, true))
	btn.button_up.connect(func(): _disparar_accion(accion, false))
	return btn

func _actualizar_posiciones_botones() -> void:
	# Aplica la posición y escala guardada/configurada al estilo GML
	if btn_z_node:
		btn_z_node.position = Vector2(TouchConfig.key_z_values[0] - (13.5 * TouchConfig.key_z_values[2]), TouchConfig.key_z_values[1] - (14.5 * TouchConfig.key_z_values[2]))
		btn_z_node.scale = Vector2(TouchConfig.key_z_values[2], TouchConfig.key_z_values[2])
	if btn_x_node:
		btn_x_node.position = Vector2(TouchConfig.key_x_values[0] - (13.5 * TouchConfig.key_x_values[2]), TouchConfig.key_x_values[1] - (14.5 * TouchConfig.key_x_values[2]))
		btn_x_node.scale = Vector2(TouchConfig.key_x_values[2], TouchConfig.key_x_values[2])
	if btn_c_node:
		btn_c_node.position = Vector2(TouchConfig.key_c_values[0] - (13.5 * TouchConfig.key_c_values[2]), TouchConfig.key_c_values[1] - (14.5 * TouchConfig.key_c_values[2]))
		btn_c_node.scale = Vector2(TouchConfig.key_c_values[2], TouchConfig.key_c_values[2])

func _procesar_joystick_gml() -> void:
	var joy_center = Vector2(TouchConfig.joystick_values[0], TouchConfig.joystick_values[1])
	var joy_scale = TouchConfig.joystick_values[2]
	var radio_max = 20.6 * joy_scale
	
	var joy_right_act = false
	var joy_left_act = false
	var joy_up_act = false
	var joy_down_act = false
	
	if _joystick_touch_index != -1:
		var touch_pos = _current_touch_position
		var diff_sqr = touch_pos.distance_squared_to(joy_center)
		
		if diff_sqr > pow(radio_max, 2):
			var angle = joy_center.angle_to_point(touch_pos)
			joystick_current_pos = joy_center + Vector2(cos(angle), sin(angle)) * radio_max
		else:
			joystick_current_pos = touch_pos
			
		var deadzone_sqr = pow(0.3 * (8 * joy_scale), 2)
		if diff_sqr > deadzone_sqr:
			var angle_deg = rad_to_deg(joy_center.angle_to_point(touch_pos))
			if angle_deg < 0: angle_deg += 360
			
			if angle_deg < 67.5 or angle_deg > 292.5: joy_right_act = true
			if angle_deg > 22.5 and angle_deg < 157.5: joy_down_act = true
			if angle_deg > 112.5 and angle_deg < 247.5: joy_left_act = true
			if angle_deg > 202.5 and angle_deg < 337.5: joy_up_act = true
	else:
		joystick_current_pos = joy_center

	_actualizar_estado_accion("move_right", joy_right_act, _joy_rightp)
	_actualizar_estado_accion("move_left", joy_left_act, _joy_leftp)
	_actualizar_estado_accion("move_up", joy_up_act, _joy_upp)
	_actualizar_estado_accion("move_down", joy_down_act, _joy_downp)
	
	_joy_rightp = joy_right_act
	_joy_leftp = joy_left_act
	_joy_upp = joy_up_act
	_joy_downp = joy_down_act

func _draw() -> void:

	
	if sprite_joybase:
		draw_texture(sprite_joybase, joy_center - (sprite_joybase.get_size() / 2), Color(1, 1, 1, controller_opacity))
	else:
		draw_circle(joy_center, 30 * joy_scale, Color(0, 0, 0, 0.3 * controller_opacity))
		
	if sprite_joystick:
		draw_texture(sprite_joystick, joystick_current_pos - (sprite_joystick.get_size() / 2), Color(1, 1, 1, controller_opacity))
	else:
		draw_circle(joystick_current_pos, 15 * joy_scale, Color(1, 1, 1, 0.6 * controller_opacity))

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x / 2:
				if _joystick_touch_index == -1:
					_joystick_touch_index = event.index
					_current_touch_position = event.position
		else:
			if event.index == _joystick_touch_index:
				_joystick_touch_index = -1
				_limpiar_acciones()
	elif event is InputEventScreenDrag:
		if event.index == _joystick_touch_index:
			_current_touch_position = event.position

func _actualizar_estado_accion(accion: String, actual: bool, previo: bool) -> void:
	if actual != previo:
		_disparar_accion(accion, actual)

func _disparar_accion(accion: String, presionado: bool) -> void:
	var ev = InputEventAction.new()
	ev.action = accion
	ev.pressed = presionado
	Input.parse_input_event(ev)

func _limpiar_acciones() -> void:
	for acc in ["move_right", "move_left", "move_up", "move_down"]:
		_disparar_accion(acc, false)
	_joy_rightp = false
	_joy_leftp = false
	_joy_upp = false
	_joy_downp = false
