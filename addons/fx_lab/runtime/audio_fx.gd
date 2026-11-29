class_name AudioFX
extends RefCounted
## Efectos de sonido en buses, con transición suave y pila de zonas.
##
##   AudioFX.apply("Mundo", load("res://addons/fx_lab/audio/presets/cueva.tres"))
##   AudioFX.clear("Mundo")
##
## Por defecto los sonidos 3D/2D posicionales (AudioStreamPlayer3D/2D) van al
## bus "Mundo", así el eco de una cueva no afecta a la música ni a la interfaz.
## Se configura en Proyecto > Configuración > fx_lab/audio.

const S_BUS := "fx_lab/audio/bus_mundo"
const S_AUTO := "fx_lab/audio/auto_rutear_posicionales"

static var _base_volume := {}  # bus -> volumen original
static var _zones := {}        # bus -> Array de [id, preset, prioridad, orden]
static var _order := 0
static var _tweens := {}

static func world_bus() -> String:
	return str(ProjectSettings.get_setting(S_BUS, "Mundo"))

## Crea el bus si no existe (en el juego; no modifica tu proyecto).
static func ensure_bus(bus: String, send: String = "Master") -> int:
	var idx := AudioServer.get_bus_index(bus)
	if idx >= 0:
		return idx
	AudioServer.add_bus()
	idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus)
	AudioServer.set_bus_send(idx, send)
	return idx

## Aplica un preset a un bus. fade: segundos de transición.
static func apply(bus: String, preset: AudioFXPreset, fade: float = 0.25) -> void:
	var idx := ensure_bus(bus)
	if not _base_volume.has(bus):
		_base_volume[bus] = AudioServer.get_bus_volume_db(idx)
	var target: float = _base_volume[bus] + (preset.volume_db if preset else 0.0)
	var swap := func():
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			return
		while AudioServer.get_bus_effect_count(i) > 0:
			AudioServer.remove_bus_effect(i, 0)
		if preset:
			for e in preset.duplicate_effects():
				AudioServer.add_bus_effect(i, e)
	_fade_swap(bus, swap, target, fade)

## Quita los efectos del bus.
static func clear(bus: String, fade: float = 0.25) -> void:
	apply(bus, null, fade)

## Las zonas usan una pila: al salir de una zona dentro de otra, vuelve la de afuera.
static func push_zone(bus: String, id: int, preset: AudioFXPreset, priority: int = 0, fade: float = 0.3) -> void:
	var list: Array = _zones.get(bus, [])
	for z in list:
		if z[0] == id:
			return
	_order += 1
	list.append([id, preset, priority, _order])
	_zones[bus] = list
	_apply_top(bus, fade)

static func pop_zone(bus: String, id: int, fade: float = 0.3) -> void:
	var list: Array = _zones.get(bus, [])
	for i in range(list.size() - 1, -1, -1):
		if list[i][0] == id:
			list.remove_at(i)
	_zones[bus] = list
	_apply_top(bus, fade)

static func _apply_top(bus: String, fade: float) -> void:
	var list: Array = _zones.get(bus, [])
	if list.is_empty():
		clear(bus, fade)
		return
	var best = list[0]
	for z in list:
		if z[2] > best[2] or (z[2] == best[2] and z[3] > best[3]):
			best = z
	apply(bus, best[1], fade)

static func _fade_swap(bus: String, swap: Callable, target_db: float, fade: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _tweens.has(bus) and is_instance_valid(_tweens[bus]):
		_tweens[bus].kill()
	if fade <= 0.0 or tree == null:
		swap.call()
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, target_db)
		return
	var set_vol := func(db: float):
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, db)
	var idx := AudioServer.get_bus_index(bus)
	var current := AudioServer.get_bus_volume_db(idx)
	var tw := tree.create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true) # en cámara lenta la transición dura lo mismo
	tw.tween_method(set_vol, current, -40.0, fade * 0.5)
	tw.tween_callback(swap)
	tw.tween_method(set_vol, -40.0, target_db, fade * 0.5)
	_tweens[bus] = tw

## Manda todos los reproductores de sonido bajo "node" a un bus.
static func route(node: Node, bus: String) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		node.bus = bus
	for c in node.get_children():
		route(c, bus)

## Lista de efectos disponibles: [clase, nombre en español].
const EFFECTS := [
	["AudioEffectDelay", "Eco (delay)"],
	["AudioEffectReverb", "Reverberación"],
	["AudioEffectPitchShift", "Tono (pitch)"],
	["AudioEffectLowPassFilter", "Filtro: apagado (paso bajo)"],
	["AudioEffectHighPassFilter", "Filtro: fino (paso alto)"],
	["AudioEffectBandPassFilter", "Filtro: banda (teléfono)"],
	["AudioEffectDistortion", "Distorsión"],
	["AudioEffectChorus", "Coro"],
	["AudioEffectPhaser", "Phaser"],
	["AudioEffectCompressor", "Compresor"],
	["AudioEffectEQ6", "Ecualizador (6 bandas)"],
	["AudioEffectAmplify", "Volumen"],
	["AudioEffectPanner", "Paneo"],
	["AudioEffectStereoEnhance", "Estéreo"],
	["AudioEffectHardLimiter", "Limitador"],
]

static func effect_name(e: AudioEffect) -> String:
	for pair in EFFECTS:
		if e.is_class(pair[0]):
			return pair[1]
	return e.get_class().trim_prefix("AudioEffect")
