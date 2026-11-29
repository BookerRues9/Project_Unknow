@tool
@icon("res://addons/fx_lab/icons/screen_fx.svg")
class_name ScreenFX
extends CanvasLayer
## Efectos de pantalla completa apilados (CRT, VHS, dither PSX, glitch...).
##
## Ponlo en tu escena (o deja que el panel F10 lo cree). Lo que esté en capas
## (CanvasLayer.layer) mayores que la de este nodo, como tu interfaz, NO recibe
## los efectos. Desde código:
##
##   var fx := ScreenFX.main
##   var glitch := fx.add("res://addons/fx_lab/shaders/pantalla/glitch.gdshader")
##   fx.pulse(glitch, "intensidad", 1.0, 0.0, 0.4)     # golpe de glitch
##   fx.find_effect("crt").set_shader_parameter("curvatura", 0.2)

## Primer ScreenFX creado (para usarlo desde cualquier script).
static var main: ScreenFX

signal stack_changed

@export var stack: ScreenFXStack:
	set(v):
		stack = v
		if is_inside_tree():
			rebuild()
## Mostrar los efectos también en el editor (solo escenas 2D/UI).
@export var preview_in_editor := false:
	set(v):
		preview_in_editor = v
		if is_inside_tree():
			rebuild()

var _rects: Array[ColorRect] = []
## Efectos temporales que agregan las zonas (no se guardan en la pila).
var _temp: Array[ShaderMaterial] = []

func _enter_tree() -> void:
	if not Engine.is_editor_hint() and (main == null or not is_instance_valid(main)):
		main = self

func _exit_tree() -> void:
	if main == self:
		main = null

func _ready() -> void:
	if stack == null:
		stack = ScreenFXStack.new()
	rebuild()

## Vuelve a crear los rectángulos de los efectos.
func rebuild() -> void:
	for c in get_children():
		if c.has_meta("_fx"):
			remove_child(c)
			c.queue_free()
	_rects.clear()
	if Engine.is_editor_hint() and not preview_in_editor:
		return
	var all: Array[ShaderMaterial] = []
	if stack:
		for i in stack.effects.size():
			if stack.effects[i] and stack.is_enabled(i):
				all.append(stack.effects[i])
	all.append_array(_temp)
	for m in all:
		# Cada efecto lee la imagen ya procesada por los anteriores
		var bb := BackBufferCopy.new()
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		bb.set_meta("_fx", true)
		add_child(bb)
		var r := ColorRect.new()
		r.set_meta("_fx", true)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.material = m
		add_child(r)
		_rects.append(r)
	stack_changed.emit()

## Agrega un efecto. Acepta la ruta de un .gdshader / .tres, un Shader o un
## ShaderMaterial. Devuelve el material para que cambies sus parámetros.
func add(effect, index: int = -1) -> ShaderMaterial:
	var m := _to_material(effect)
	if m == null:
		return null
	if index < 0 or index >= stack.effects.size():
		stack.effects.append(m)
	else:
		stack.effects.insert(index, m)
		_shift_disabled(index, 1)
	rebuild()
	return m

func remove(effect: ShaderMaterial) -> void:
	var i := stack.effects.find(effect)
	if i >= 0:
		stack.effects.remove_at(i)
		stack.disabled.erase(i)
		_shift_disabled(i, -1)
	_temp.erase(effect)
	rebuild()

func clear() -> void:
	stack.effects.clear()
	stack.disabled.clear()
	rebuild()

func move(effect: ShaderMaterial, to_index: int) -> void:
	var i := stack.effects.find(effect)
	if i < 0:
		return
	var was_on := stack.is_enabled(i)
	stack.effects.remove_at(i)
	stack.disabled.erase(i)
	_shift_disabled(i, -1)
	to_index = clampi(to_index, 0, stack.effects.size())
	stack.effects.insert(to_index, effect)
	_shift_disabled(to_index, 1)
	if not was_on:
		stack.disabled.append(to_index)
	rebuild()

func set_enabled(effect: ShaderMaterial, on: bool) -> void:
	var i := stack.effects.find(effect)
	if i < 0:
		return
	stack.disabled.erase(i)
	if not on:
		stack.disabled.append(i)
	rebuild()

func is_enabled(effect: ShaderMaterial) -> bool:
	var i := stack.effects.find(effect)
	return i >= 0 and stack.is_enabled(i)

## Busca un efecto por el nombre de su archivo (sin .gdshader): "crt", "glitch"...
func find_effect(name: String) -> ShaderMaterial:
	for m in stack.effects + _temp:
		if m and m.shader and m.shader.resource_path.get_file().get_basename() == name:
			return m
	return null

## Cambia la pila completa (por ejemplo al entrar a otra zona).
func set_stack(new_stack: ScreenFXStack) -> void:
	stack = new_stack if new_stack else ScreenFXStack.new()

## Anima un parámetro de "from" a "to" en "time" segundos.
##   fx.pulse(glitch, "intensidad", 1.0, 0.0, 0.3)
func pulse(effect: ShaderMaterial, param: String, from, to, time: float) -> Tween:
	if effect == null:
		return null
	effect.set_shader_parameter(param, from)
	var tw := create_tween()
	tw.tween_method(func(v): effect.set_shader_parameter(param, v), from, to, time)
	return tw

## Efecto temporal (no se guarda en la pila). Lo usan las zonas.
func push_temp(effect: ShaderMaterial) -> void:
	if effect and not _temp.has(effect):
		_temp.append(effect)
		rebuild()

func pop_temp(effect: ShaderMaterial) -> void:
	if _temp.has(effect):
		_temp.erase(effect)
		rebuild()

func get_effects() -> Array[ShaderMaterial]:
	return stack.effects

static func _to_material(effect) -> ShaderMaterial:
	if effect is ShaderMaterial:
		return effect
	if effect is Shader:
		var m := ShaderMaterial.new()
		m.shader = effect
		return m
	if effect is String and ResourceLoader.exists(effect):
		return _to_material(load(effect))
	push_warning("ScreenFX: no se pudo usar %s como efecto" % str(effect))
	return null

func _shift_disabled(from_index: int, delta: int) -> void:
	for k in stack.disabled.size():
		if stack.disabled[k] >= from_index:
			stack.disabled[k] += delta

## Devuelve el ScreenFX principal; si no existe lo crea en la raíz.
static func get_or_create(tree: SceneTree) -> ScreenFX:
	if main and is_instance_valid(main):
		return main
	var fx := ScreenFX.new()
	fx.name = "EfectosPantalla"
	fx.layer = 0
	tree.root.add_child.call_deferred(fx)
	main = fx
	return fx
