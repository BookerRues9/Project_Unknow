extends Control

# Opciones del menú principal
var opciones: Array[String] = ["START", "RESUME", "SETTINGS", "EXIT"]
var index_actual: int = 0

# --- SISTEMA DE ESTADOS Y AJUSTES ---
enum EstadoMenu { PRINCIPAL, AJUSTES }
var estado_actual: EstadoMenu = EstadoMenu.PRINCIPAL

# Variables de control conectadas al script externo SettingsData
var pestanas_ajustes: Array[String] = Settings_Data.get_pestanas()

var index_pestana: int = 0
var index_opcion: int = 0
var en_subopcion: bool = false 

# Scroll dinámico para las opciones de la derecha
var scroll_offset_y: float = 0.0

# --- ANIMACIÓN DE DESPLAZAMIENTO LATERAL (MENÚ PRINCIPAL FUERA/DENTRO) ---
var menu_x_offset: float = 0.0        # Desplazamiento horizontal actual
var menu_x_destino: float = 0.0       # Hacia dónde debe deslizarse (0 = en pantalla, ancho = oculto a la derecha)
var velocidad_deslizamiento: float = 12.0

# --- ANIMACIÓN CARTOON Y FÍSICA DEL LOGO ---
var logo_y_offset: float = -900.0   # Empieza mucho más arriba para dar sensación de velocidad
var logo_vel_y: float = 0.0
var logo_rebotes: int = 0
var logo_en_tierra: bool = false
var logo_angulo: float = 0.0
var logo_tiempo_idle: float = 0.0

# Variables exclusivas para el efecto Cartoon (Escala y Screen Shake)
var logo_escala_actual: Vector2 = Vector2(1.0, 1.0)
var screen_shake_tiempo: float = 0.0
var screen_shake_intensidad: float = 0.0

# Configuración visual retro y Fuentes Globales
@export var fuente: Font = null
@export var fuente_logo: Font = null

# Colores personalizables del Logo para darle doble tono (Efecto Sombra/Relieve) desde el Inspector
@export var color_logo_principal: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var color_logo_sombra: Color = Color(0.2, 0.2, 0.2, 1.0)
@export var offset_sombra_logo: Vector2 = Vector2(4.0, 4.0)

var margen_entre_opciones: float = 50.0
var offset_y_titulo: float = 80.0 

# Referencias opcionales para los sonidos
@onready var sfx_select: AudioStreamPlayer = $SfxSelect if has_node("SfxSelect") else null
@onready var sfx_press: AudioStreamPlayer = $SfxPress if has_node("SfxPress") else null

func _ready() -> void:
	#Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	Settings_Data.cargar_ajustes()

func _unhandled_input(event: InputEvent) -> void:
	# Si el logo aún no cae, bloqueamos input
	if not logo_en_tierra:
		return

	if estado_actual == EstadoMenu.PRINCIPAL:
		# Si el menú se está deslizando lateralmente, bloqueamos input temporalmente
		if abs(menu_x_offset - menu_x_destino) > 1.0:
			return
		manejar_input_principal(event)
	elif estado_actual == EstadoMenu.AJUSTES:
		manejar_input_ajustes(event)

func manejar_input_principal(event: InputEvent) -> void:
	var cambio_menu = false
	
	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		index_actual = (index_actual + 1) % opciones.size()
		cambio_menu = true
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		index_actual = (index_actual - 1 + opciones.size()) % opciones.size()
		cambio_menu = true
		
	if cambio_menu:
		if sfx_select: sfx_select.play()
		queue_redraw()
	
	if event.is_action_pressed("action_z") or event.is_action_pressed("ui_accept"):
		if sfx_press: sfx_press.play()
		ejecutar_opcion(index_actual)

func manejar_input_ajustes(event: InputEvent) -> void:
	if event.is_action_pressed("action_x") or event.is_action_pressed("ui_cancel"):
		if sfx_press: sfx_press.play()
		if en_subopcion:
			en_subopcion = false 
		else:
			Settings_Data.guardar_ajustes()
			# Volvemos al menú principal haciendo que este se deslice de regreso hacia la izquierda (destino = 0)
			estado_actual = EstadoMenu.PRINCIPAL
			menu_x_destino = 0.0
		queue_redraw()
		return

	var pestana_activa = pestanas_ajustes[index_pestana]
	var lista_actual_opciones = Settings_Data.get_opciones_formateadas(pestana_activa)
	var cambio_hecho = false

	if not en_subopcion:
		if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			index_pestana = (index_pestana + 1) % pestanas_ajustes.size()
			index_opcion = 0 
			scroll_offset_y = 0.0
			cambio_hecho = true
		elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			index_pestana = (index_pestana - 1 + pestanas_ajustes.size()) % pestanas_ajustes.size()
			index_opcion = 0
			scroll_offset_y = 0.0
			cambio_hecho = true
			
		if event.is_action_pressed("action_z") or event.is_action_pressed("ui_accept"):
			if sfx_press: sfx_press.play()
			en_subopcion = true
			cambio_hecho = true
	else:
		if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			index_opcion = (index_opcion + 1) % lista_actual_opciones.size()
			cambio_hecho = true
		elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			index_opcion = (index_opcion - 1 + lista_actual_opciones.size()) % lista_actual_opciones.size()
			cambio_hecho = true
		elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
			Settings_Data.cambiar_valor_opcion(pestana_activa, index_opcion, 1)
			cambio_hecho = true
		elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
			Settings_Data.cambiar_valor_opcion(pestana_activa, index_opcion, -1)
			cambio_hecho = true

	if cambio_hecho:
		if sfx_select and not (event.is_action_pressed("action_z") or event.is_action_pressed("ui_accept") or event.is_action_pressed("move_left") or event.is_action_pressed("move_right")):
			sfx_select.play()
		queue_redraw()

func _process(delta: float) -> void:
	# 1. Animación suave del menú deslizándose a la derecha o izquierda
	if abs(menu_x_offset - menu_x_destino) > 0.1:
		menu_x_offset = lerp(menu_x_offset, menu_x_destino, velocidad_deslizamiento * delta)
		queue_redraw()

	# 2. Control del temblor de pantalla (Screen Shake)
	if screen_shake_tiempo > 0.0:
		screen_shake_tiempo -= delta
		queue_redraw()

	# 3. Física de Caída Cartoon inicial del Logo
	if not logo_en_tierra:
		logo_vel_y += 2400.0 * delta 
		logo_y_offset += logo_vel_y * delta
		
		var factor_estiramiento = clamp(abs(logo_vel_y) * 0.0004, 0.0, 0.3)
		logo_escala_actual = Vector2(1.0 - factor_estiramiento, 1.0 + factor_estiramiento)
		
		if logo_y_offset >= 0.0:
			logo_y_offset = 0.0
			logo_vel_y = -logo_vel_y * 0.35 
			logo_rebotes += 1
			
			if logo_rebotes == 1:
				screen_shake_tiempo = 0.25
				screen_shake_intensidad = 8.0
			
			logo_escala_actual = Vector2(1.35, 0.65)
			
			if logo_rebotes >= 3 or abs(logo_vel_y) < 30.0:
				logo_en_tierra = true
				logo_vel_y = 0.0
				logo_escala_actual = Vector2(1.0, 1.0)
		queue_redraw()
	else:
		logo_escala_actual = logo_escala_actual.lerp(Vector2(1.0, 1.0), 12.0 * delta)
		logo_tiempo_idle += delta * 2.5
		logo_angulo = sin(logo_tiempo_idle) * 0.045
		queue_redraw()

func _draw() -> void:
	var offset_shake = Vector2.ZERO
	if screen_shake_tiempo > 0.0:
		offset_shake = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * screen_shake_intensidad
	
	# --- DIBUJAR MENÚ PRINCIPAL (Se desplaza lateralmente con menu_x_offset) ---
	draw_set_transform(Vector2(menu_x_offset, 0) + offset_shake, 0, Vector2(1, 1))
	dibujar_menu_principal()
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 1))
	
	# --- DIBUJAR MENÚ DE AJUSTES (Estático en pantalla cuando está activo) ---
	if estado_actual == EstadoMenu.AJUSTES or abs(menu_x_offset) > 10.0:
		draw_set_transform(offset_shake, 0, Vector2(1, 1))
		dibujar_menu_ajustes()
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 1))

func obtener_fuente() -> Font:
	if fuente != null:
		return fuente
	return ThemeDB.fallback_font

func create_retro_stylebox() -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.9, 0.9, 0.9, 1.0)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	return sb

func create_retro_stylebox_dark() -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.1, 0.95)
	sb.border_color = Color(0.9, 0.9, 0.9, 1.0)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	return sb

func dibujar_menu_principal() -> void:
	# Usamos el GameManager para obtener el centro matemático exacto de tu SubViewport
	var centro_pantalla = GameManager.obtener_centro_juego()
	var font_to_use = obtener_fuente()
	
	# --- DIBUJAR LOGO CARTOON ---
	var texto_titulo = "PROJECT UNKNOW"
	var titulo_font_size = 80
	var fuente_logo_usar = fuente_logo if fuente_logo != null else font_to_use
	
	var titulo_width = fuente_logo_usar.get_string_size(texto_titulo, HORIZONTAL_ALIGNMENT_CENTER, -1, titulo_font_size).x
	var centro_logo_pos = Vector2(centro_pantalla.x, centro_pantalla.y - 45.0 + logo_y_offset)
	
	draw_set_transform(centro_logo_pos, logo_angulo, logo_escala_actual)
	var offset_dibujo = Vector2(-(titulo_width / 2.0), -(titulo_font_size / 2.0))
	
	draw_string(fuente_logo_usar, offset_dibujo + offset_sombra_logo, texto_titulo, HORIZONTAL_ALIGNMENT_CENTER, -1, titulo_font_size, color_logo_sombra)
	draw_string(fuente_logo_usar, offset_dibujo, texto_titulo, HORIZONTAL_ALIGNMENT_CENTER, -1, titulo_font_size, color_logo_principal)
	
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 1))
	
	# --- DIBUJAR OPCIONES DEL MENÚ PRINCIPAL ---
	var total_altura = opciones.size() * margen_entre_opciones
	var inicio_y = centro_pantalla.y - (total_altura / 2.0) + offset_y_titulo
	var font_size = 30
	
	for i in range(opciones.size()):
		var texto = opciones[i]
		var posicion_y = inicio_y + (i * margen_entre_opciones)
		var text_width = font_to_use.get_string_size(texto, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
		var posicion_x = centro_pantalla.x - (text_width / 2.0)
		var pos_texto = Vector2(posicion_x, posicion_y)
		
		if i == index_actual:
			var padding = 16.0
			var rect_ancho = text_width + (padding * 2.0)
			var rect_alto = font_size + 12.0
			var rect_x = centro_pantalla.x - (rect_ancho / 2.0)
			var rect_y = posicion_y - font_size - 2.0
			var rect_a_dibujar = Rect2(rect_x, rect_y, rect_ancho, rect_alto)
			
			draw_style_box(create_retro_stylebox(), rect_a_dibujar)
			draw_string(font_to_use, pos_texto, texto, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color.BLACK)
		else:
			draw_string(font_to_use, pos_texto, texto, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color.WHITE)

func dibujar_menu_ajustes() -> void:
	# Usamos el GameManager para obtener el tamaño base de tu juego
	var viewport_size = GameManager.obtener_tamano_juego()
	var font_to_use = obtener_fuente()
	
	var marco_rect = Rect2(viewport_size.x * 0.15, viewport_size.y * 0.12, viewport_size.x * 0.7, viewport_size.y * 0.75)
	draw_style_box(create_retro_stylebox_dark(), marco_rect)
	
	draw_string(font_to_use, Vector2(marco_rect.position.x + 30, marco_rect.position.y + 35), "AJUSTES", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	
	var pestana_y_inicial = marco_rect.position.y + 80
	for i in range(pestanas_ajustes.size()):
		var p_texto = pestanas_ajustes[i]
		var pos_y = pestana_y_inicial + (i * 40)
		var pos = Vector2(marco_rect.position.x + 30, pos_y)
		
		if i == index_pestana:
			var color_texto = Color.YELLOW if en_subopcion else Color.BLACK
			if not en_subopcion:
				var select_rect = Rect2(pos.x - 10, pos.y - 18, 180, 28)
				draw_style_box(create_retro_stylebox(), select_rect)
				color_texto = Color.BLACK
			draw_string(font_to_use, pos, p_texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color_texto)
		else:
			draw_string(font_to_use, pos, p_texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.GRAY)
			
	var panel_derecho_x = marco_rect.position.x + 230
	var panel_derecho_ancho = marco_rect.size.x - 260
	var panel_derecho_y = marco_rect.position.y + 80
	var pestana_activa = pestanas_ajustes[index_pestana]
	
	var lista_opciones = Settings_Data.get_opciones_con_valores(pestana_activa)
	
	draw_string(font_to_use, Vector2(panel_derecho_x, panel_derecho_y - 15), "> " + pestana_activa, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.CYAN)
	
	var espacio_disponible_alto = marco_rect.size.y - 100
	var item_altura = 38.0
	
	var target_y_pos = index_opcion * item_altura
	if target_y_pos - scroll_offset_y > espacio_disponible_alto - 60:
		scroll_offset_y = target_y_pos - (espacio_disponible_alto - 60)
	elif target_y_pos - scroll_offset_y < 0:
		scroll_offset_y = target_y_pos
		
	for j in range(lista_opciones.size()):
		var op_data = lista_opciones[j]
		var op_pos_y = panel_derecho_y + 35 + (j * item_altura) - scroll_offset_y
		
		if op_pos_y >= panel_derecho_y and op_pos_y <= marco_rect.end.y - 20:
			var pos_op = Vector2(panel_derecho_x, op_pos_y)
			
			if en_subopcion and j == index_opcion:
				var op_rect = Rect2(pos_op.x - 10, pos_op.y - 18, panel_derecho_ancho, 28)
				draw_style_box(create_retro_stylebox(), op_rect)
				
				draw_string(font_to_use, pos_op, op_data["nombre"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.BLACK)
				draw_string(font_to_use, Vector2(marco_rect.end.x - 40, op_pos_y), op_data["valor"], HORIZONTAL_ALIGNMENT_RIGHT, -1, 16, Color.BLACK)
			else:
				var color_op = Color.WHITE if (en_subopcion or j == 0) else Color.LIGHT_GRAY
				if not en_subopcion:
					color_op = Color.GRAY
					
				draw_string(font_to_use, pos_op, op_data["nombre"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color_op)
				draw_string(font_to_use, Vector2(marco_rect.end.x - 40, op_pos_y), op_data["valor"], HORIZONTAL_ALIGNMENT_RIGHT, -1, 16, Color.CYAN if (en_subopcion and j == index_opcion) else color_op)

func ejecutar_opcion(indice: int) -> void:
	match indice:
		0: # START
			print("Iniciando juego...")
			SceneTransition.change_scene("res://escenas/niveles/devtest/devtest.tscn")
		1: # RESUME
			print("Reanudando juego...")
		2: # SETTINGS
			print("Abriendo ajustes...")
			estado_actual = EstadoMenu.AJUSTES
			index_pestana = 0
			index_opcion = 0
			scroll_offset_y = 0.0
			en_subopcion = false
			
			# Usamos el GameManager para saber el ancho real interno y ocultar el menú principal moviéndolo fuera de cámara
			var ancho_pantalla = GameManager.obtener_tamano_juego().x
			menu_x_destino = ancho_pantalla + 200
			queue_redraw()
		3: # EXIT
			get_tree().quit()
