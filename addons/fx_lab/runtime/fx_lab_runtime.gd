extends CanvasLayer
## Autoload "FXLab".
##  - Manda los sonidos posicionales (AudioStreamPlayer2D/3D) al bus del mundo,
##    para que las zonas de eco no afecten a la música ni a la interfaz.
##  - En versiones de prueba (debug) abre un panel con F10 para probar efectos
##    de pantalla, sonido y velocidad del juego mientras juegas.

const SHADER_DIRS := ["res://addons/fx_lab/shaders/pantalla", "res://assets/shaders/fx"]
const PRESET_DIRS := ["res://addons/fx_lab/audio/presets", "res://assets/audio/fx"]
const TEST_SOUNDS := "res://addons/fx_lab/audio/sonidos_prueba"
const S_KEY := "fx_lab/panel/tecla"
const S_PANEL := "fx_lab/panel/activo_en_pruebas"

var _panel: PanelContainer
var _open := false
var _prev_mouse := Input.MOUSE_MODE_VISIBLE
var _fx_list: VBoxContainer
var _fx_params: VBoxContainer
var _fx_pick: OptionButton
var _fx_shaders := []
var _fx_selected: ShaderMaterial
var _bus_pick: OptionButton
var _preset_pick: OptionButton
var _presets := []
var _bus_box: VBoxContainer
var _add_effect: OptionButton
var _test_player: AudioStreamPlayer
var _time_label: Label
var _fps: Label
var _status: Label

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.is_editor_hint():
		return
	AudioFX.ensure_bus(AudioFX.world_bus())
	if ProjectSettings.get_setting(AudioFX.S_AUTO, true):
		get_tree().node_added.connect(_route)
		_route_all(get_tree().root)
	if OS.is_debug_build() and ProjectSettings.get_setting("fx_lab/camara_libre/activa_en_pruebas", true):
		var cl: Node = load("res://addons/fx_lab/runtime/camara_libre.gd").new()
		cl.name = "CamaraLibre"
		add_child(cl)
		print_rich("[color=#80ffe0]Cámara libre:[/color] pulsa F7 para volar por el nivel (funciona dentro del SubViewport).")
	if OS.is_debug_build() and ProjectSettings.get_setting(S_PANEL, true):
		print_rich("[color=#e0a0ff]FX Lab:[/color] pulsa %s para abrir el panel de efectos." % OS.get_keycode_string(_key()))

func _key() -> Key:
	return int(ProjectSettings.get_setting(S_KEY, KEY_F10)) as Key

# ------------------------------------------------------------------ rutas de audio

func _route(n: Node) -> void:
	if (n is AudioStreamPlayer3D or n is AudioStreamPlayer2D) and n.bus == &"Master":
		n.bus = AudioFX.world_bus()

func _route_all(n: Node) -> void:
	_route(n)
	for c in n.get_children():
		_route_all(c)

# ------------------------------------------------------------------ panel

func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not ProjectSettings.get_setting(S_PANEL, true):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == _key():
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	_open = not _open
	if _panel == null:
		_build()
	_panel.visible = _open
	if _open:
		_prev_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh_fx()
		_refresh_buses()
	else:
		Input.mouse_mode = _prev_mouse

func _process(_d: float) -> void:
	if _open and _fps:
		_fps.text = "FPS: %d   ·   escala de tiempo: %.2f" % [Engine.get_frames_per_second(), Engine.time_scale]

func _build() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.12, 0.93)
	sb.set_content_margin_all(10)
	sb.border_color = Color(0.88, 0.63, 1.0, 0.5)
	sb.border_width_left = 2
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -440
	_panel.theme = _small_theme()
	add_child(_panel)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	var title := Label.new()
	title.text = "FX Lab  (%s para cerrar)" % OS.get_keycode_string(_key())
	title.add_theme_color_override("font_color", Color(0.88, 0.63, 1.0))
	v.add_child(title)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	tabs.add_child(_build_screen_tab())
	tabs.add_child(_build_audio_tab())
	tabs.add_child(_build_time_tab())
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1, 1, 1, 0.7)
	v.add_child(_status)
	_test_player = AudioStreamPlayer.new()
	add_child(_test_player)

func _small_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 13
	return t

func _say(t: String) -> void:
	if _status:
		_status.text = t
	print("FX Lab: ", t)

# ------------------------------------------------------------------ pestaña Pantalla

func _build_screen_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Pantalla"
	var h := HBoxContainer.new()
	_fx_pick = OptionButton.new()
	_fx_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fx_pick.fit_to_longest_item = false
	_fx_shaders = FXParamUI.list_shaders(SHADER_DIRS).filter(func(i): return i.tipo == "pantalla" and not i.nombre.begins_with("("))
	for s in _fx_shaders:
		_fx_pick.add_item(s.nombre)
		_fx_pick.set_item_tooltip(_fx_pick.item_count - 1, s.desc)
	h.add_child(_fx_pick)
	var add := Button.new()
	add.text = "Agregar"
	add.pressed.connect(func():
		if _fx_pick.selected < 0:
			return
		var fx := ScreenFX.get_or_create(get_tree())
		await get_tree().process_frame
		_fx_selected = fx.add(_fx_shaders[_fx_pick.selected].path)
		_refresh_fx())
	h.add_child(add)
	v.add_child(h)
	_fx_list = VBoxContainer.new()
	v.add_child(_fx_list)
	v.add_child(HSeparator.new())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fx_params = VBoxContainer.new()
	_fx_params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_fx_params)
	v.add_child(sc)
	var row := HBoxContainer.new()
	var save := Button.new()
	save.text = "Guardar pila (.tres)"
	save.tooltip_text = "Guarda los efectos y sus valores en res://assets/fx/pila_pantalla.tres para usarla en tus escenas"
	save.pressed.connect(_save_stack)
	var clear := Button.new()
	clear.text = "Quitar todos"
	clear.pressed.connect(func():
		if ScreenFX.main:
			ScreenFX.main.clear()
		_fx_selected = null
		_refresh_fx())
	row.add_child(save)
	row.add_child(clear)
	v.add_child(row)
	return v

func _refresh_fx() -> void:
	if _fx_list == null:
		return
	for c in _fx_list.get_children():
		c.queue_free()
	var fx := ScreenFX.main
	if fx == null or not is_instance_valid(fx) or fx.stack == null or fx.stack.effects.is_empty():
		var l := Label.new()
		l.text = "Sin efectos. Elige uno arriba y pulsa Agregar."
		l.modulate = Color(1, 1, 1, 0.6)
		_fx_list.add_child(l)
		FXParamUI.build_shader(null, _fx_params)
		return
	var effects := fx.stack.effects
	for i in effects.size():
		var m: ShaderMaterial = effects[i]
		var h := HBoxContainer.new()
		var on := CheckBox.new()
		on.button_pressed = fx.is_enabled(m)
		on.toggled.connect(func(v): fx.set_enabled(m, v))
		var b := Button.new()
		b.text = FXParamUI.shader_info(m.shader.resource_path).nombre if m.shader else "?"
		b.flat = m != _fx_selected
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _fx_selected = m; _refresh_fx())
		h.add_child(on)
		h.add_child(b)
		for spec in [["▲", -1], ["▼", 1]]:
			var mv := Button.new()
			mv.text = spec[0]
			mv.pressed.connect(func(): fx.move(m, i + spec[1]); _refresh_fx())
			h.add_child(mv)
		var x := Button.new()
		x.text = "✕"
		x.pressed.connect(func():
			fx.remove(m)
			if _fx_selected == m:
				_fx_selected = null
			_refresh_fx())
		h.add_child(x)
		_fx_list.add_child(h)
	if _fx_selected == null or not effects.has(_fx_selected):
		_fx_selected = effects[effects.size() - 1]
	FXParamUI.build_shader(_fx_selected, _fx_params)

func _save_stack() -> void:
	var fx := ScreenFX.main
	if fx == null:
		return
	var dir := "res://assets/fx"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("pila_pantalla.tres")
	var err := ResourceSaver.save(fx.stack, path)
	if err != OK:
		path = "user://pila_pantalla.tres"
		err = ResourceSaver.save(fx.stack, path)
	_say("Pila guardada en %s. Ponla en un nodo ScreenFX de tu escena." % path if err == OK else "No se pudo guardar (%s)" % error_string(err))

# ------------------------------------------------------------------ pestaña Sonido

func _build_audio_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Sonido"
	var h := HBoxContainer.new()
	h.add_child(_lbl("Bus:"))
	_bus_pick = OptionButton.new()
	_bus_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bus_pick.item_selected.connect(func(_i): _refresh_bus_effects())
	h.add_child(_bus_pick)
	v.add_child(h)
	var h2 := HBoxContainer.new()
	_preset_pick = OptionButton.new()
	_preset_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_pick.fit_to_longest_item = false
	for d in PRESET_DIRS:
		for f in _files(d, "tres"):
			var p = load(f)
			if p is AudioFXPreset:
				_presets.append(p)
				_preset_pick.add_item(f.get_file().get_basename().capitalize())
				_preset_pick.set_item_tooltip(_preset_pick.item_count - 1, p.description)
	h2.add_child(_preset_pick)
	var ap := Button.new()
	ap.text = "Aplicar"
	ap.pressed.connect(func():
		if _preset_pick.selected >= 0:
			AudioFX.apply(_bus(), _presets[_preset_pick.selected], 0.2)
			await get_tree().create_timer(0.25, true, false, true).timeout
			_refresh_bus_effects())
	h2.add_child(ap)
	var cl := Button.new()
	cl.text = "Quitar"
	cl.pressed.connect(func():
		AudioFX.clear(_bus(), 0.2)
		await get_tree().create_timer(0.25, true, false, true).timeout
		_refresh_bus_effects())
	h2.add_child(cl)
	v.add_child(h2)
	var h3 := HBoxContainer.new()
	_add_effect = OptionButton.new()
	_add_effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in AudioFX.EFFECTS:
		_add_effect.add_item(e[1])
	h3.add_child(_add_effect)
	var ae := Button.new()
	ae.text = "Agregar efecto"
	ae.pressed.connect(func():
		var idx := AudioServer.get_bus_index(_bus())
		AudioServer.add_bus_effect(idx, ClassDB.instantiate(AudioFX.EFFECTS[_add_effect.selected][0]))
		_refresh_bus_effects())
	h3.add_child(ae)
	v.add_child(h3)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bus_box = VBoxContainer.new()
	_bus_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_bus_box)
	v.add_child(sc)
	v.add_child(_lbl("Probar en este bus:"))
	var tests := HFlowContainer.new()
	for f in _files(TEST_SOUNDS, "wav"):
		var b := Button.new()
		b.text = f.get_file().get_basename().capitalize()
		b.pressed.connect(func():
			_test_player.stop()
			_test_player.stream = load(f)
			_test_player.bus = _bus()
			_test_player.play())
		tests.add_child(b)
	var stop := Button.new()
	stop.text = "■"
	stop.pressed.connect(func(): _test_player.stop())
	tests.add_child(stop)
	v.add_child(tests)
	var save := Button.new()
	save.text = "Guardar como preset (.tres)"
	save.pressed.connect(_save_preset)
	v.add_child(save)
	return v

func _bus() -> String:
	if _bus_pick == null or _bus_pick.selected < 0:
		return AudioFX.world_bus()
	return _bus_pick.get_item_text(_bus_pick.selected)

func _refresh_buses() -> void:
	if _bus_pick == null:
		return
	var cur := _bus()
	_bus_pick.clear()
	for i in AudioServer.bus_count:
		_bus_pick.add_item(AudioServer.get_bus_name(i))
		if AudioServer.get_bus_name(i) == cur:
			_bus_pick.select(i)
	_refresh_bus_effects()

func _refresh_bus_effects() -> void:
	if _bus_box == null:
		return
	for c in _bus_box.get_children():
		c.queue_free()
	var idx := AudioServer.get_bus_index(_bus())
	if idx < 0:
		return
	var n := AudioServer.get_bus_effect_count(idx)
	if n == 0:
		_bus_box.add_child(_lbl("Este bus no tiene efectos. Aplica un preset o agrega uno."))
	for i in n:
		var e := AudioServer.get_bus_effect(idx, i)
		var h := HBoxContainer.new()
		var on := CheckBox.new()
		on.text = AudioFX.effect_name(e)
		on.button_pressed = AudioServer.is_bus_effect_enabled(idx, i)
		on.toggled.connect(func(v): AudioServer.set_bus_effect_enabled(idx, i, v))
		on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(on)
		var x := Button.new()
		x.text = "✕"
		x.pressed.connect(func(): AudioServer.remove_bus_effect(idx, i); _refresh_bus_effects())
		h.add_child(x)
		_bus_box.add_child(h)
		var params := VBoxContainer.new()
		FXParamUI.build_object(e, params)
		_bus_box.add_child(params)
		_bus_box.add_child(HSeparator.new())
	_say("Los sonidos 3D/2D van al bus \"%s\". La música y la interfaz no se tocan." % AudioFX.world_bus())

func _save_preset() -> void:
	var idx := AudioServer.get_bus_index(_bus())
	var p := AudioFXPreset.new()
	for i in AudioServer.get_bus_effect_count(idx):
		p.effects.append(AudioServer.get_bus_effect(idx, i).duplicate())
	DirAccess.make_dir_recursive_absolute("res://assets/audio/fx")
	var path := "res://assets/audio/fx/preset_%s.tres" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var err := ResourceSaver.save(p, path)
	_say("Preset guardado: %s" % path if err == OK else "No se pudo guardar (%s)" % error_string(err))

# ------------------------------------------------------------------ pestaña Tiempo

func _build_time_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Tiempo"
	_fps = _lbl("")
	v.add_child(_fps)
	v.add_child(_lbl("Velocidad del juego (para probar cámara lenta, dificultad, sensación):"))
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = 0.05
	s.max_value = 3.0
	s.step = 0.05
	s.value = Engine.time_scale
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(x): Engine.time_scale = x)
	h.add_child(s)
	for val in [0.25, 0.5, 1.0, 2.0]:
		var b := Button.new()
		b.text = "x%s" % str(val)
		b.pressed.connect(func(): s.value = val)
		h.add_child(b)
	v.add_child(h)
	var pause := CheckBox.new()
	pause.text = "Pausar el juego mientras el panel está abierto"
	pause.toggled.connect(func(on): get_tree().paused = on)
	v.add_child(pause)
	v.add_child(_lbl("Atajos desde código:\n  ScreenFX.main.pulse(efecto, \"intensidad\", 1.0, 0.0, 0.3)\n  AudioFX.apply(\"Mundo\", preset)\n  Engine.time_scale = 0.3"))
	return v

# ------------------------------------------------------------------ utilidades

func _lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func _files(dir: String, ext: String) -> Array:
	var out := []
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for f in da.get_files():
		var real := f.trim_suffix(".remap").trim_suffix(".import")
		if real.get_extension() == ext and not out.has(dir.path_join(real)):
			out.append(dir.path_join(real))
	out.sort()
	return out
