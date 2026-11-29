extends Control

# Arrastra tus imágenes desde el FileSystem a estas variables en el inspector de Godot
@export var imagen_1: Texture2D
@export var imagen_2: Texture2D
@export var imagen_legal: Texture2D # <- Asigna aquí tu imagen legal desde el inspector

# Ruta de tu escena de menú principal
@export_file("*.tscn") var escena_menu: String = "res://escenas/principal/menu.tscn"
@export var fuente: Font = null

enum EstadoIntro {
	FADE_IN_1, MOSTRAR_1, FADE_OUT_1,
	FADE_IN_2, MOSTRAR_2, FADE_OUT_2,
	FADE_IN_TEXTO, MOSTRAR_TEXTO, FADE_OUT_FINAL
}

var estado_actual: EstadoIntro = EstadoIntro.FADE_IN_1
var alpha: float = 0.0
var escala: float = 1.20 # Empezamos un poco más grande para notar bien el zoom-out
var tiempo_timer: float = 0.0

func _ready() -> void:
	#Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	return

func _process(delta: float) -> void:
	match estado_actual:
		EstadoIntro.FADE_IN_1:
			alpha = move_toward(alpha, 1.0, delta * 2.0)
			escala = lerp(escala, 1.05, delta * 1.5) # Zoom suave hacia 1.0
			if alpha >= 1.0:
				alpha = 1.0
				estado_actual = EstadoIntro.MOSTRAR_1
				tiempo_timer = 0.0
				
		EstadoIntro.MOSTRAR_1:
			tiempo_timer += delta
			# Zoom-out continuo, suave y perfectamente fluido usando lerp hacia abajo
			escala = lerp(escala, 1.0, delta * 1.0)
			if tiempo_timer >= 2.5:
				estado_actual = EstadoIntro.FADE_OUT_1
				
		EstadoIntro.FADE_OUT_1:
			alpha = move_toward(alpha, 0.0, delta * 2.0)
			if alpha <= 0.0:
				alpha = 0.0
				escala = 1.20 # Reiniciar escala para la segunda imagen
				estado_actual = EstadoIntro.FADE_IN_2
				
		EstadoIntro.FADE_IN_2:
			alpha = move_toward(alpha, 1.0, delta * 2.0)
			escala = lerp(escala, 1.05, delta * 1.5)
			if alpha >= 1.0:
				alpha = 1.0
				estado_actual = EstadoIntro.MOSTRAR_2
				tiempo_timer = 0.0
				
		EstadoIntro.MOSTRAR_2:
			tiempo_timer += delta
			escala = lerp(escala, 1.0, delta * 1.0)
			if tiempo_timer >= 2.5:
				estado_actual = EstadoIntro.FADE_OUT_2
				
		EstadoIntro.FADE_OUT_2:
			alpha = move_toward(alpha, 0.0, delta * 2.0)
			if alpha <= 0.0:
				alpha = 0.0
				estado_actual = EstadoIntro.FADE_IN_TEXTO
				
		EstadoIntro.FADE_IN_TEXTO:
			alpha = move_toward(alpha, 1.0, delta * 2.0)
			if alpha >= 1.0:
				alpha = 1.0
				estado_actual = EstadoIntro.MOSTRAR_TEXTO
				tiempo_timer = 0.0
				
		EstadoIntro.MOSTRAR_TEXTO:
			tiempo_timer += delta
			if tiempo_timer >= 4.5:
				estado_actual = EstadoIntro.FADE_OUT_FINAL
				
		EstadoIntro.FADE_OUT_FINAL:
			alpha = move_toward(alpha, 0.0, delta * 2.0)
			if alpha <= 0.0:
				ir_al_menu()

	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or Input.is_key_pressed(KEY_Z):
		ir_al_menu()

func ir_al_menu() -> void:
	GameManager.cambiar_escena_en_viewport("res://escenas/menu/menu.tscn")

func obtener_fuente() -> Font:
	if fuente != null:
		return fuente
	return ThemeDB.fallback_font

func _draw() -> void:
	var viewport_size = get_viewport_rect().size
	var centro = viewport_size / 2.0
	
	draw_rect(Rect2(Vector2.ZERO, viewport_size), Color.BLACK)
	var font_to_use = obtener_fuente()
	
	if estado_actual in [EstadoIntro.FADE_IN_1, EstadoIntro.MOSTRAR_1, EstadoIntro.FADE_OUT_1] and imagen_1:
		_dibujar_imagen_centrada(imagen_1, viewport_size, centro, alpha, escala)
		
	elif estado_actual in [EstadoIntro.FADE_IN_2, EstadoIntro.MOSTRAR_2, EstadoIntro.FADE_OUT_2] and imagen_2:
		_dibujar_imagen_centrada(imagen_2, viewport_size, centro, alpha, escala)
		
	elif estado_actual in [EstadoIntro.FADE_IN_TEXTO, EstadoIntro.MOSTRAR_TEXTO, EstadoIntro.FADE_OUT_FINAL]:
		if imagen_legal:
			# Dibuja la imagen legal ajustada a la pantalla sin zoom
			_dibujar_imagen_centrada(imagen_legal, viewport_size, centro, alpha, 1.0)
		else:
			# Texto legal de respaldo por si no pones imagen
			var texto_legal = "AVISO LEGAL\n\nQueda prohibida la descompilación, ingeniería inversa\no extracción de recursos de este juego sin autorización."
			
			draw_multiline_string(
				font_to_use, 
				Vector2(80, centro.y - 70), 
				texto_legal, 
				HORIZONTAL_ALIGNMENT_CENTER, 
				viewport_size.x - 160, 
				24, 
				-1,
				Color(1, 1, 1, alpha)
			)

func _dibujar_imagen_centrada(texture: Texture2D, viewport_size: Vector2, centro: Vector2, current_alpha: float, current_scale: float) -> void:
	var tex_size = texture.get_size()
	
	# Calcula el factor de escala proporcional para que la imagen quepa completa en la pantalla (Fit Aspect)
	var scale_factor = min(viewport_size.x / tex_size.x, viewport_size.y / tex_size.y)
	
	# Aplica la escala calculada multiplicada por la escala de animación (zoom)
	var final_size = tex_size * scale_factor * current_scale
	
	# Centra el rectángulo en la pantalla
	var rect = Rect2(centro - (final_size / 2.0), final_size)
	
	draw_texture_rect(texture, rect, false, Color(1, 1, 1, current_alpha))
