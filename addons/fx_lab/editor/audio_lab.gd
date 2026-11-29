@tool
extends HSplitContainer
## Pestaña FX > Sonido: probar cadenas de efectos (eco, reverb, filtros...) en
## cualquier sonido, guardarlas como preset y crear zonas.

const LIB := "res://addons/fx_lab/audio/presets"
const MY_DIR := "res://assets/audio/fx"
const TESTS := "res://addons/fx_lab/audio/sonidos_prueba"
const REC_DIR := "res://assets/audio/fx/grabaciones"
const BUS := "_FXLab"

var _list: ItemList
var _sounds: OptionButton
var _sound_paths := []
var _loop: CheckBox
var _bypass: CheckBox
var _chain: VBoxContainer
var _add_pick: OptionButton
var _name: LineEdit
var _desc: Label
var _status: Label
var _player: AudioStreamPlayer
var _preset := AudioFXPreset.new()
var _preset_path := ""
var _had_layout := true
var _release_timer: Timer
var _recording: AudioEffectRecord
var _rec_target := ""
var _confirm: ConfirmationDialog
var _bus_name_edit: LineEdit

func _ready() -> void:
	name = "Sonido"
	_cleanup_old_bus()
	_build()
	_refresh_list()
	_load_preset(LIB.path_join("cueva.tres"))

func _exit_tree() -> void:
	_release_bus(true)

# ================================================================== interfaz

func _icon(n: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(n, "EditorIcons")

func _btn(text: String, icon: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	if icon != "":
		b.icon = _icon(icon)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b

func _section(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	return l

func _hint(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	l.modulate = Color(1, 1, 1, 0.6)
	box.add_child(l)

func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 230
	add_child(left)
	left.add_child(_section("Presets"))
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i): _load_preset(_list.get_item_metadata(i)))
	left.add_child(_list)
	left.add_child(_btn("Nuevo (vacío)", "Add", func():
		_preset = AudioFXPreset.new()
		_preset_path = ""
		_name.text = "mi_preset"
		_desc.text = ""
		_list.deselect_all()
		_rebuild_chain()))

	var main := HSplitContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(main)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(center)

	center.add_child(_section("Sonido de prueba"))
	var sr := HBoxContainer.new()
	_sounds = OptionButton.new()
	_sounds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sounds.fit_to_longest_item = false
	_sounds.set_drag_forwarding(Callable(), _can_drop, _drop)
	_sounds.tooltip_text = "Sonidos de prueba y los de tu proyecto. También puedes arrastrar aquí un .wav/.ogg/.mp3"
	sr.add_child(_sounds)
	sr.add_child(_btn("", "Reload", _refresh_sounds, "Volver a buscar sonidos en el proyecto"))
	center.add_child(sr)
	var pr := HBoxContainer.new()
	pr.add_child(_btn("Reproducir", "Play", play))
	pr.add_child(_btn("Parar", "Stop", stop))
	_loop = CheckBox.new()
	_loop.text = "Repetir"
	pr.add_child(_loop)
	_bypass = CheckBox.new()
	_bypass.text = "Sin efectos (comparar)"
	_bypass.tooltip_text = "Escucha el sonido original para comparar (A/B)"
	_bypass.toggled.connect(func(_v): _apply_bypass())
	pr.add_child(_bypass)
	center.add_child(pr)

	center.add_child(_section("Cadena de efectos (de arriba a abajo)"))
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.modulate = Color(1, 1, 1, 0.75)
	center.add_child(_desc)
	var ar := HBoxContainer.new()
	_add_pick = OptionButton.new()
	_add_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in AudioFX.EFFECTS:
		_add_pick.add_item(e[1])
	ar.add_child(_add_pick)
	ar.add_child(_btn("Agregar efecto", "Add", func():
		_preset.effects.append(ClassDB.instantiate(AudioFX.EFFECTS[_add_pick.selected][0]))
		_rebuild_chain()))
	center.add_child(ar)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chain = VBoxContainer.new()
	_chain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_chain)
	center.add_child(sc)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1, 1, 1, 0.75)
	center.add_child(_status)

	var rs := ScrollContainer.new()
	rs.custom_minimum_size.x = 300
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(rs)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(right)
	right.add_child(_section("Guardar"))
	var nr := HBoxContainer.new()
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.placeholder_text = "nombre del preset"
	nr.add_child(_name)
	nr.add_child(_btn("Guardar", "Save", save_preset, "Guarda en %s" % MY_DIR))
	right.add_child(nr)
	right.add_child(_btn("Grabar .wav con efectos", "AudioStreamWAV", record, "Reproduce el sonido con la cadena y guarda el resultado en %s (para usarlo como sonido normal)" % REC_DIR))
	right.add_child(_section("Usar en el juego"))
	right.add_child(_btn("Crear zona en la escena (3D)", "Area3D", func(): _create_zone(true), "Agrega una ZonaFX3D con este preset: al entrar el jugador, los sonidos del mundo suenan así"))
	right.add_child(_btn("Crear zona en la escena (2D)", "Area2D", func(): _create_zone(false)))
	_hint(right, "Las zonas cambian el bus \"Mundo\" (todos los sonidos 3D/2D posicionales). La música y la interfaz no cambian. Puedes elegir otro bus en la zona.")
	right.add_child(_btn("Crear bus fijo en el proyecto…", "AudioBusLayout", _ask_bus, "Agrega un bus con estos efectos a tu configuración de audio (panel Audio). Úsalo como bus de un AudioStreamPlayer, por ejemplo para voces de radio."))
	right.add_child(_section("Desde código"))
	_hint(right, "AudioFX.apply(\"Mundo\", load(\"res://assets/audio/fx/cueva.tres\"))\nAudioFX.clear(\"Mundo\")\nAudioFX.apply(\"Musica\", preset, 1.0)  # 1 s de transición")

	_player = AudioStreamPlayer.new()
	_player.finished.connect(_on_finished)
	add_child(_player)
	_release_timer = Timer.new()
	_release_timer.one_shot = true
	_release_timer.timeout.connect(func(): _release_bus(false))
	add_child(_release_timer)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "Crear bus en el proyecto"
	var cv := VBoxContainer.new()
	var cl := Label.new()
	cl.text = "Nombre del bus (se agrega a tu configuración de audio, panel Audio):"
	cv.add_child(cl)
	_bus_name_edit = LineEdit.new()
	cv.add_child(_bus_name_edit)
	_confirm.add_child(cv)
	_confirm.confirmed.connect(func(): _create_project_bus(_bus_name_edit.text.strip_edges()))
	add_child(_confirm)
	_refresh_sounds()

func _say(t: String) -> void:
	_status.text = t

# ================================================================== presets

func _refresh_list() -> void:
	_list.clear()
	for d in [LIB, MY_DIR]:
		var da := DirAccess.open(d)
		if da == null:
			continue
		var files := Array(da.get_files()).filter(func(f): return f.ends_with(".tres"))
		files.sort()
		for f in files:
			var path: String = d.path_join(f)
			var label: String = f.get_basename().capitalize()
			if d == MY_DIR:
				label = "★ " + label
			var i := _list.add_item(label, _icon("AudioBusLayout" if d == LIB else "Favorites"))
			_list.set_item_metadata(i, path)
			var res = load(path)
			if res is AudioFXPreset:
				_list.set_item_tooltip(i, res.description)
			if path == _preset_path:
				_list.select(i)

func _load_preset(path: String) -> void:
	var p = load(path)
	if not p is AudioFXPreset:
		return
	_preset = p.duplicate(true)
	_preset_path = path
	_name.text = path.get_file().get_basename()
	_desc.text = p.description
	_rebuild_chain()

func save_preset() -> void:
	var n := _name.text.strip_edges().to_snake_case()
	if n == "":
		n = "mi_preset"
	DirAccess.make_dir_recursive_absolute(MY_DIR)
	var path := MY_DIR.path_join(n + ".tres")
	var copy: AudioFXPreset = _preset.duplicate(true)
	ResourceSaver.save(copy, path)
	EditorInterface.get_resource_filesystem().update_file(path)
	_preset_path = path
	_refresh_list()
	_say("Preset guardado: %s" % path)

# ================================================================== cadena

func _rebuild_chain() -> void:
	for c in _chain.get_children():
		_chain.remove_child(c)
		c.queue_free()
	if _preset.effects.is_empty():
		_hint(_chain, "Sin efectos. Agrega uno arriba (prueba \"Eco\" o \"Reverberación\").")
	for i in _preset.effects.size():
		var e: AudioEffect = _preset.effects[i]
		var card := PanelContainer.new()
		var v := VBoxContainer.new()
		card.add_child(v)
		var h := HBoxContainer.new()
		var t := Label.new()
		t.text = "%d. %s" % [i + 1, AudioFX.effect_name(e)]
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
		h.add_child(t)
		h.add_child(_btn("", "MoveUp", func(): _move(i, -1)))
		h.add_child(_btn("", "MoveDown", func(): _move(i, 1)))
		h.add_child(_btn("", "Remove", func(): _preset.effects.remove_at(i); _rebuild_chain()))
		v.add_child(h)
		var params := VBoxContainer.new()
		FXParamUI.build_object(e, params)
		v.add_child(params)
		_chain.add_child(card)
	var vol := HBoxContainer.new()
	var vl := Label.new()
	vl.text = "Volumen del preset (dB)"
	vl.custom_minimum_size.x = 140
	vol.add_child(vl)
	var vs := SpinBox.new()
	vs.min_value = -40
	vs.max_value = 12
	vs.step = 0.5
	vs.value = _preset.volume_db
	vs.value_changed.connect(func(x):
		_preset.volume_db = x
		_sync_bus())
	vol.add_child(vs)
	_chain.add_child(vol)
	_sync_bus()

func _move(i: int, d: int) -> void:
	var j := clampi(i + d, 0, _preset.effects.size() - 1)
	if i == j:
		return
	var e = _preset.effects[i]
	_preset.effects.remove_at(i)
	_preset.effects.insert(j, e)
	_rebuild_chain()

# ================================================================== sonido

func _refresh_sounds() -> void:
	_sounds.clear()
	_sound_paths.clear()
	for f in _files(TESTS, ["wav"]):
		_add_sound(f, "Prueba: " + f.get_file().get_basename().capitalize())
	var found := []
	_scan_audio("res://", found)
	found.sort()
	for f in found.slice(0, 300):
		_add_sound(f, f.trim_prefix("res://"))

func _add_sound(path: String, label: String) -> void:
	_sounds.add_item(label)
	_sound_paths.append(path)

func _scan_audio(dir: String, out: Array) -> void:
	if dir.begins_with("res://addons") or dir.begins_with("res://.") or out.size() > 300:
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() in ["wav", "ogg", "mp3"]:
			out.append(dir.path_join(f))
	for sub in da.get_directories():
		if not sub.begins_with("."):
			_scan_audio(dir.path_join(sub), out)

static func _files(dir: String, exts: Array) -> Array:
	var out := []
	var da := DirAccess.open(dir)
	if da:
		for f in da.get_files():
			if f.get_extension().to_lower() in exts:
				out.append(dir.path_join(f))
	out.sort()
	return out

func _can_drop(_p, d) -> bool:
	return d is Dictionary and d.get("type") == "files" and d.files[0].get_extension().to_lower() in ["wav", "ogg", "mp3"]

func _drop(_p, d) -> void:
	var f: String = d.files[0]
	var i := _sound_paths.find(f)
	if i < 0:
		_add_sound(f, f.trim_prefix("res://"))
		i = _sound_paths.size() - 1
	_sounds.select(i)
	play()

func play() -> void:
	if _sounds.selected < 0:
		return
	var stream = load(_sound_paths[_sounds.selected])
	if not stream is AudioStream:
		return
	_ensure_bus()
	_release_timer.stop()
	_player.stop()
	_player.stream = stream
	_player.bus = BUS
	_player.play()
	_say("Sonando en un bus temporal \"%s\" (se borra solo al terminar)." % BUS)

func stop() -> void:
	_player.stop()
	_release_timer.start(0.2)

func _on_finished() -> void:
	if _loop.button_pressed and _rec_target == "":
		_player.play()
		return
	if _rec_target != "":
		await get_tree().create_timer(_tail_seconds()).timeout
		_finish_record()
	_release_timer.start(_tail_seconds() + 0.5)

## Segundos extra para que se escuche la cola del eco/reverb.
func _tail_seconds() -> float:
	var t := 0.5
	for e in _preset.effects:
		if e is AudioEffectReverb:
			t = max(t, 1.0 + e.room_size * 2.5)
		elif e is AudioEffectDelay:
			t = max(t, (e.tap2_delay_ms if e.tap2_active else e.tap1_delay_ms) / 1000.0 + (2.0 if e.feedback_active else 0.3))
	return t

# ================================================================== bus temporal

func _layout_path() -> String:
	return str(ProjectSettings.get_setting("audio/buses/default_bus_layout", "res://default_bus_layout.tres"))

func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		_sync_bus()
		return
	_had_layout = FileAccess.file_exists(_layout_path())
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, BUS)
	AudioServer.set_bus_send(idx, "Master")
	_sync_bus()

func _sync_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		return
	while AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.remove_bus_effect(idx, 0)
	for e in _preset.effects:
		AudioServer.add_bus_effect(idx, e)
	if _recording:
		AudioServer.add_bus_effect(idx, _recording)
	AudioServer.set_bus_volume_db(idx, _preset.volume_db)
	_apply_bypass()

func _apply_bypass() -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) != _recording:
			AudioServer.set_bus_effect_enabled(idx, i, not _bypass.button_pressed)

## Quita el bus temporal y deja la configuración de audio como estaba.
func _release_bus(now: bool) -> void:
	if _player and _player.playing and not now:
		return
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		return
	AudioServer.remove_bus(idx)
	if not _had_layout and is_inside_tree():
		_remove_layout_if_default.call_deferred(0)

func _remove_layout_if_default(_tries: int) -> void:
	# El editor guarda la configuración de audio unos segundos después de cada
	# cambio. Si el archivo no existía antes y solo queda el bus Master, lo
	# borramos para dejar tu proyecto exactamente como estaba.
	for k in 16:
		await get_tree().create_timer(0.5).timeout
		if AudioServer.get_bus_index(BUS) >= 0 or AudioServer.bus_count != 1:
			return
		if FileAccess.file_exists(_layout_path()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_layout_path()))
			EditorInterface.get_resource_filesystem().update_file(_layout_path())

func _cleanup_old_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx >= 0:
		AudioServer.remove_bus(idx)

# ================================================================== grabar

func record() -> void:
	if _sounds.selected < 0:
		return
	_recording = AudioEffectRecord.new()
	var snd: String = _sound_paths[_sounds.selected].get_file().get_basename()
	var pre := _name.text.strip_edges().to_snake_case()
	DirAccess.make_dir_recursive_absolute(REC_DIR)
	_rec_target = REC_DIR.path_join("%s_%s.wav" % [snd, pre if pre != "" else "fx"])
	_loop.button_pressed = false
	_bypass.button_pressed = false
	play()
	_recording.set_recording_active(true)
	_say("Grabando… (incluye la cola del eco)")

func _finish_record() -> void:
	if _recording == null:
		return
	_recording.set_recording_active(false)
	var wav := _recording.get_recording()
	var target := _rec_target
	_rec_target = ""
	_recording = null
	_sync_bus()
	if wav == null:
		_say("No se grabó nada.")
		return
	wav.save_to_wav(target)
	EditorInterface.get_resource_filesystem().update_file(target)
	EditorInterface.get_resource_filesystem().scan()
	_say("Grabado: %s" % target)

# ================================================================== usar en el juego

func _saved_preset() -> AudioFXPreset:
	if _preset_path == "" or not _same_as_file():
		save_preset()
	return load(_preset_path)

func _same_as_file() -> bool:
	var f = load(_preset_path)
	if not f is AudioFXPreset or f.effects.size() != _preset.effects.size():
		return false
	for i in f.effects.size():
		var a: AudioEffect = f.effects[i]
		var b: AudioEffect = _preset.effects[i]
		if a.get_class() != b.get_class():
			return false
		for p in a.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and a.get(p.name) != b.get(p.name) and not p.name in ["resource_path", "resource_name", "resource_scene_unique_id"]:
				return false
	return true

func _create_zone(is_3d: bool) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or (is_3d and not root is Node3D) or (not is_3d and not root is Node2D and not root is Control):
		_say("Abre primero una escena %s (tu nivel)." % ("3D" if is_3d else "2D"))
		return
	var z: Node = ZonaFX3D.new() if is_3d else ZonaFX2D.new()
	z.name = "ZonaSonido_" + _name.text.strip_edges().to_pascal_case()
	z.preset_sonido = _saved_preset()
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Crear zona de sonido")
	ur.add_do_method(root, "add_child", z, true)
	ur.add_do_method(z, "set_owner", root)
	ur.add_do_reference(z)
	ur.add_undo_method(root, "remove_child", z)
	ur.commit_action()
	_fix_owner.call_deferred(z, root)
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(z)
	_say("Zona creada en %s. Muévela y ajusta su forma a la cueva/sala." % root.name)

func _fix_owner(z: Node, root: Node) -> void:
	for c in z.get_children():
		c.owner = root

func _ask_bus() -> void:
	_bus_name_edit.text = _name.text.strip_edges().to_pascal_case()
	_confirm.popup_centered(Vector2i(420, 120))

func _create_project_bus(bus_name: String) -> void:
	if bus_name == "" or AudioServer.get_bus_index(bus_name) >= 0:
		_say("Ese bus ya existe o el nombre está vacío.")
		return
	_release_bus(true)
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
	for e in _preset.effects:
		AudioServer.add_bus_effect(idx, e.duplicate())
	AudioServer.set_bus_volume_db(idx, _preset.volume_db)
	_had_layout = true
	_say("Bus \"%s\" agregado a tu configuración de audio (míralo en el panel Audio de abajo)." % bus_name)
