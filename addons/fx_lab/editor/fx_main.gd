@tool
extends TabContainer
## Pestaña principal "FX" del editor: Shaders | Sonido.

var logger

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sl = preload("shader_lab.gd").new()
	sl.logger = logger
	add_child(sl)
	add_child(preload("audio_lab.gd").new())
