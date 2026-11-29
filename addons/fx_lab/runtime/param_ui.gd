@tool
class_name FXParamUI
extends RefCounted
## Crea controles (barras, colores, casillas) para los parámetros de un shader
## o de un efecto de audio. Lo usan la pestaña FX del editor y el panel F10.

const LABELS := {
	# audio
	"dry": "Seco (original)", "wet": "Mojado (efecto)", "room_size": "Tamaño de sala",
	"damping": "Amortiguación", "spread": "Amplitud estéreo", "hipass": "Quitar graves",
	"predelay_msec": "Pre-retardo (ms)", "predelay_feedback": "Pre-retardo repetición",
	"tap1_active": "Eco 1 activo", "tap1_delay_ms": "Eco 1 tiempo (ms)", "tap1_level_db": "Eco 1 volumen (dB)", "tap1_pan": "Eco 1 lado",
	"tap2_active": "Eco 2 activo", "tap2_delay_ms": "Eco 2 tiempo (ms)", "tap2_level_db": "Eco 2 volumen (dB)", "tap2_pan": "Eco 2 lado",
	"feedback_active": "Repetir eco", "feedback_delay_ms": "Repetición tiempo (ms)", "feedback_level_db": "Repetición volumen (dB)",
	"feedback_lowpass": "Repetición apagada (Hz)", "pitch_scale": "Tono (1 = normal)", "oversampling": "Calidad",
	"fft_size": "Tamaño FFT", "cutoff_hz": "Frecuencia de corte (Hz)", "resonance": "Resonancia", "gain": "Ganancia", "db": "Pendiente",
	"mode": "Modo", "pre_gain": "Ganancia antes (dB)", "keep_hf_hz": "Mantener agudos (Hz)", "drive": "Intensidad", "post_gain": "Ganancia después (dB)",
	"voice_count": "Voces", "range_min_hz": "Rango mín (Hz)", "range_max_hz": "Rango máx (Hz)", "rate_hz": "Velocidad (Hz)", "feedback": "Realimentación",
	"depth": "Profundidad", "threshold": "Umbral (dB)", "ratio": "Proporción", "attack_us": "Ataque (µs)", "release_ms": "Liberación (ms)",
	"mix": "Mezcla", "sidechain": "Sidechain", "volume_db": "Volumen (dB)", "volume_linear": "Volumen lineal", "pan": "Paneo",
	"pan_pullout": "Separación", "time_pullout_ms": "Retardo lateral (ms)", "surround": "Envolvente",
	"ceiling_db": "Techo (dB)", "pre_gain_db": "Ganancia (dB)",
}
const HIDE_AUDIO := ["resource_local_to_scene", "resource_name", "resource_path", "script", "resource_scene_unique_id"]

## Controles para los uniforms de un ShaderMaterial.
static func build_shader(material: ShaderMaterial, box: Control, on_change: Callable = Callable(), allow_textures: bool = false) -> void:
	_clear(box)
	if material == null or material.shader == null:
		return
	var uniforms := material.shader.get_shader_uniform_list(true)
	if uniforms.is_empty():
		_hint(box, "Este shader no tiene parámetros (uniform).")
		return
	for u in uniforms:
		var name := str(u.name)
		if u.usage & PROPERTY_USAGE_GROUP or u.usage & PROPERTY_USAGE_SUBGROUP or u.usage & PROPERTY_USAGE_CATEGORY:
			_section(box, name.capitalize())
			continue
		var cur = material.get_shader_parameter(name)
		if cur == null:
			cur = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), name)
		var setter := func(v):
			material.set_shader_parameter(name, v)
			if on_change.is_valid():
				on_change.call(name, v)
		var ctrl := _control_for(int(u.type), int(u.hint), str(u.hint_string), cur, setter, allow_textures)
		if ctrl:
			_row(box, name.capitalize(), ctrl)

## Controles para las propiedades de un objeto (efectos de audio).
static func build_object(obj: Object, box: Control, on_change: Callable = Callable()) -> void:
	_clear(box)
	for p in obj.get_property_list():
		var name := str(p.name)
		if name in HIDE_AUDIO or not (p.usage & PROPERTY_USAGE_EDITOR) or p.usage & PROPERTY_USAGE_CATEGORY or p.usage & PROPERTY_USAGE_GROUP:
			continue
		if not int(p.type) in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL]:
			continue
		var setter := func(v):
			obj.set(name, v)
			if on_change.is_valid():
				on_change.call(name, v)
		var ctrl := _control_for(int(p.type), int(p.hint), str(p.hint_string), obj.get(name), setter, false)
		if ctrl:
			var label: String = LABELS.get(name, "")
			if label == "":
				label = name.capitalize()
			_row(box, label, ctrl)

static func _control_for(type: int, hint: int, hint_string: String, cur, setter: Callable, allow_textures: bool) -> Control:
	match type:
		TYPE_BOOL:
			var c := CheckBox.new()
			c.button_pressed = bool(cur)
			c.toggled.connect(setter)
			return c
		TYPE_INT:
			if hint == PROPERTY_HINT_ENUM:
				var o := OptionButton.new()
				var idx := 0
				for opt in hint_string.split(","):
					var parts := opt.split(":")
					var val := int(parts[1]) if parts.size() > 1 else idx
					o.add_item(parts[0].strip_edges().capitalize(), val)
					if val == int(cur):
						o.select(o.item_count - 1)
					idx += 1
				o.item_selected.connect(func(i): setter.call(o.get_item_id(i)))
				return o
			return _slider(float(cur), hint, hint_string, true, setter)
		TYPE_FLOAT:
			return _slider(float(cur) if cur != null else 0.0, hint, hint_string, false, setter)
		TYPE_COLOR:
			var cp := ColorPickerButton.new()
			cp.color = cur if cur is Color else Color.WHITE
			cp.custom_minimum_size = Vector2(60, 24)
			cp.color_changed.connect(setter)
			return cp
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4:
			var n: int = {TYPE_VECTOR2: 2, TYPE_VECTOR3: 3, TYPE_VECTOR4: 4}[type]
			var h := HBoxContainer.new()
			var spins := []
			var v = cur
			if v == null:
				v = [Vector2.ZERO, Vector3.ZERO, Vector4.ZERO][n - 2]
			for i in n:
				var sp := SpinBox.new()
				sp.step = 0.01
				sp.allow_greater = true
				sp.allow_lesser = true
				sp.min_value = -10000
				sp.max_value = 10000
				sp.value = v[i]
				sp.custom_minimum_size.x = 60
				sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				spins.append(sp)
				h.add_child(sp)
			for sp in spins:
				sp.value_changed.connect(func(_x):
					var out
					match n:
						2: out = Vector2(spins[0].value, spins[1].value)
						3: out = Vector3(spins[0].value, spins[1].value, spins[2].value)
						4: out = Vector4(spins[0].value, spins[1].value, spins[2].value, spins[3].value)
					setter.call(out))
			return h
		TYPE_OBJECT:
			if not allow_textures:
				return null
			var b := Button.new()
			b.text = (cur.resource_path.get_file() if cur is Resource and cur.resource_path != "" else "(textura)")
			b.tooltip_text = "Arrastra una imagen aquí desde el panel Sistema de archivos"
			b.set_drag_forwarding(Callable(), func(_p, d): return d is Dictionary and d.get("type") == "files",
				func(_p, d):
					var t = load(d.files[0])
					if t is Texture2D:
						b.text = d.files[0].get_file()
						setter.call(t))
			return b
	return null

static func _slider(v: float, hint: int, hint_string: String, is_int: bool, setter: Callable) -> Control:
	var mn := 0.0
	var mx := 1.0 if not is_int else 100.0
	var step := 0.001 if not is_int else 1.0
	if hint == PROPERTY_HINT_RANGE and hint_string != "":
		var parts := hint_string.split(",")
		if parts.size() >= 2:
			mn = float(parts[0])
			mx = float(parts[1])
		if parts.size() >= 3 and parts[2].is_valid_float():
			step = float(parts[2])
	else:
		mx = max(mx, absf(v) * 2.0 + (1.0 if not is_int else 10.0))
		mn = min(mn, v)
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.x = 90
	var sp := SpinBox.new()
	sp.min_value = mn
	sp.max_value = mx
	sp.step = step
	sp.allow_greater = true
	sp.allow_lesser = true
	sp.value = v
	sp.custom_minimum_size.x = 78
	s.value_changed.connect(func(x):
		sp.set_value_no_signal(x)
		setter.call(int(x) if is_int else x))
	sp.value_changed.connect(func(x):
		s.set_value_no_signal(x)
		setter.call(int(x) if is_int else x))
	h.add_child(s)
	h.add_child(sp)
	return h

static func _row(box: Control, label: String, ctrl: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 140
	l.clip_text = true
	l.tooltip_text = label
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(ctrl)
	box.add_child(h)

static func _section(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	box.add_child(l)

static func _hint(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(1, 1, 1, 0.6)
	box.add_child(l)

static func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

## Lee las cabeceras "// @nombre:", "// @tipo:", "// @desc:" de un shader.
static func shader_info(path: String) -> Dictionary:
	var info := {"nombre": path.get_file().get_basename().capitalize(), "tipo": "", "desc": "", "path": path}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return info
	for i in 12:
		if f.eof_reached():
			break
		var line := f.get_line().strip_edges()
		for k in ["nombre", "tipo", "desc"]:
			var tag := "// @%s:" % k
			if line.begins_with(tag):
				info[k] = line.substr(tag.length()).strip_edges()
	if info.tipo == "":
		var code := FileAccess.get_file_as_string(path)
		info.tipo = "pantalla" if "hint_screen_texture" in code else "sprite"
	return info

## Lista de shaders de la biblioteca y del proyecto.
static func list_shaders(dirs: Array) -> Array:
	var out := []
	for d in dirs:
		_scan(d, out)
	return out

static func _scan(dir: String, out: Array) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.ends_with(".gdshader"):
			out.append(shader_info(dir.path_join(f)))
	for sub in da.get_directories():
		if not sub.begins_with("."):
			_scan(dir.path_join(sub), out)
