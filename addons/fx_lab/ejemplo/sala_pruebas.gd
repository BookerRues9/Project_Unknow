extends Node3D
## Sala de pruebas de FX Lab: camina por zonas con distintos sonidos y efectos
## y prueba efectos de jugabilidad con el teclado. Ábrela y pulsa F6.
##
##   WASD / flechas: moverse     Ratón: mirar (clic para capturarlo, Esc suelta)
##   1 glitch   2 onda de choque   3 daño   4 cámara lenta   5 visión nocturna
##   F10 panel de efectos (pantalla, sonido, velocidad del juego)

const SH := "res://addons/fx_lab/shaders/pantalla/"
const PRE := "res://addons/fx_lab/audio/presets/"
const SND := "res://addons/fx_lab/audio/sonidos_prueba/"

var jugador: CharacterBody3D
var cam: Camera3D
var fx: ScreenFX
var glitch: ShaderMaterial
var onda: ShaderMaterial
var dano: ShaderMaterial
var nocturna: ShaderMaterial
var lenta := false
var hud: Label
var zonas := []

func _ready() -> void:
	_mundo()
	_jugador()
	_efectos()
	_zona("CUEVA (eco)", Vector3(-14, 0, 0), Vector3(10, 6, 10), PRE + "cueva.tres", SH + "vineta_grano.gdshader", Color(0.45, 0.4, 0.35), {"vineta": 1.15, "grano": 0.1})
	_zona("LAGO (bajo el agua)", Vector3(14, 0, 0), Vector3(10, 6, 10), PRE + "bajo_el_agua.tres", SH + "calor.gdshader", Color(0.2, 0.45, 0.8), {"tinte": Color(0.55, 0.8, 1.0), "fuerza": 0.008})
	_zona("CATEDRAL", Vector3(0, 0, -16), Vector3(12, 8, 10), PRE + "catedral.tres", SH + "color.gdshader", Color(0.8, 0.75, 0.6), {"sepia": 0.5, "contraste": 1.2})
	_zona("PESADILLA", Vector3(0, 0, 16), Vector3(10, 6, 10), PRE + "pesadilla.tres", SH + "mareo.gdshader", Color(0.6, 0.2, 0.6), {})
	# Fuentes de sonido 3D en cada zona (van solas al bus "Mundo")
	for p in [[Vector3(-14, 1, 0), "gota.wav", 1.6], [Vector3(14, 1, 0), "voz.wav", 2.5], [Vector3(0, 1, -16), "musica.wav", 0.0], [Vector3(0, 1, 16), "voz.wav", 3.0], [Vector3(0, 1, 0), "pasos.wav", 2.8]]:
		_fuente(p[0], SND + p[1], p[2])
	_hud()

func _mundo() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.05, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.35, 0.45)
	e.fog_enabled = true
	e.fog_light_color = Color(0.08, 0.08, 0.12)
	e.fog_density = 0.03
	env.environment = e
	add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55, 30, 0)
	sol.light_energy = 0.8
	add_child(sol)
	var suelo := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	cs.shape = box
	cs.position.y = -0.5
	suelo.add_child(cs)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, Color(0.3, 0.3, 0.33) if ((x / 4) + (y / 4)) % 2 == 0 else Color(0.22, 0.22, 0.26))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(20, 20, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = m
	suelo.add_child(mi)
	add_child(suelo)

func _jugador() -> void:
	jugador = CharacterBody3D.new()
	jugador.name = "Jugador"
	jugador.add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cs.shape = cap
	cs.position.y = 1.0
	jugador.add_child(cs)
	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.fov = 75
	jugador.add_child(cam)
	add_child(jugador)

func _efectos() -> void:
	fx = ScreenFX.new()
	fx.name = "EfectosPantalla"
	add_child(fx)
	await get_tree().process_frame
	fx.add(SH + "psx_dither.gdshader")
	glitch = fx.add(SH + "glitch.gdshader")
	glitch.set_shader_parameter("intensidad", 0.0)
	onda = fx.add(SH + "onda_choque.gdshader")
	onda.set_shader_parameter("repetir_solo", false)
	onda.set_shader_parameter("radio", 2.0)
	dano = fx.add(SH + "dano.gdshader")
	dano.set_shader_parameter("cantidad", 0.0)

func _zona(nombre: String, pos: Vector3, tam: Vector3, preset: String, shader: String, color: Color, params: Dictionary) -> void:
	var z := ZonaFX3D.new()
	z.name = nombre
	z.position = pos
	z.preset_sonido = load(preset)
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	for k in params:
		mat.set_shader_parameter(k, params[k])
	z.efecto_pantalla = mat
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	cs.shape = b
	cs.position.y = tam.y * 0.5
	z.add_child(cs)
	z.jugador_entro.connect(func(_b): zonas.append(nombre))
	z.jugador_salio.connect(func(_b): zonas.erase(nombre))
	add_child(z)
	# Paredes de la sala para verla
	var piso := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(tam.x, tam.z)
	piso.mesh = pm
	piso.position = pos + Vector3(0, 0.02, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color * 0.25
	piso.material_override = m
	add_child(piso)
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]:
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, tam.y, tam.z) if side.x != 0 else Vector3(tam.x, tam.y, 0.3)
		w.mesh = bm
		w.position = pos + Vector3(side.x * tam.x * 0.5, tam.y * 0.5, side.z * tam.z * 0.5)
		var wm := StandardMaterial3D.new()
		wm.albedo_color = color.darkened(0.4)
		w.material_override = wm
		add_child(w)
	var l := Label3D.new()
	l.text = nombre
	l.font_size = 64
	l.position = pos + Vector3(0, tam.y + 0.6, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)

func _fuente(pos: Vector3, path: String, cada: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.position = pos
	p.unit_size = 6.0
	add_child(p)
	if cada <= 0.0:
		p.finished.connect(p.play)
		p.play()
	else:
		var t := Timer.new()
		t.wait_time = cada
		t.autostart = true
		t.timeout.connect(p.play)
		add_child(t)

func _hud() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 10 # por encima de los efectos: la interfaz no se distorsiona
	add_child(cl)
	hud = Label.new()
	hud.position = Vector2(12, 10)
	hud.add_theme_constant_override("outline_size", 6)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	cl.add_child(hud)

func _process(_d: float) -> void:
	hud.text = "Zona: %s\nWASD moverse · clic capturar ratón · Esc soltar\n1 glitch · 2 onda de choque · 3 daño · 4 cámara lenta%s · 5 visión nocturna\nF10 panel de efectos" % [", ".join(PackedStringArray(zonas)) if not zonas.is_empty() else "afuera", " (ON)" if lenta else ""]

func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): dir.x -= 1
	if Input.is_key_pressed(KEY_D): dir.x += 1
	if Input.is_key_pressed(KEY_W): dir.y -= 1
	if Input.is_key_pressed(KEY_S): dir.y += 1
	dir = dir.limit_length(1.0)
	var v := (jugador.transform.basis * Vector3(dir.x, 0, dir.y)) * 6.0
	jugador.velocity.x = v.x
	jugador.velocity.z = v.z
	jugador.velocity.y -= 20.0 * delta
	jugador.move_and_slide()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		jugador.rotate_y(-e.relative.x * 0.003)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * 0.003, -1.4, 1.4)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1: fx.pulse(glitch, "intensidad", 1.0, 0.0, 0.5)
			KEY_2: fx.pulse(onda, "radio", 0.0, 1.5, 0.7)
			KEY_3: fx.pulse(dano, "cantidad", 1.0, 0.0, 1.2)
			KEY_4: _camara_lenta()
			KEY_5:
				if nocturna:
					fx.remove(nocturna)
					nocturna = null
				else:
					nocturna = fx.add(SH + "vision_nocturna.gdshader")

func _camara_lenta() -> void:
	lenta = not lenta
	Engine.time_scale = 0.3 if lenta else 1.0
	# El sonido también se pone lento y grave (en el bus del mundo)
	if lenta:
		AudioFX.push_zone(AudioFX.world_bus(), get_instance_id(), load(PRE + "camara_lenta.tres"), 100, 0.15)
	else:
		AudioFX.pop_zone(AudioFX.world_bus(), get_instance_id(), 0.15)
