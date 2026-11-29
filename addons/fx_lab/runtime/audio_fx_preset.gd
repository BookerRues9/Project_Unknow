@tool
@icon("res://addons/fx_lab/icons/audio_preset.svg")
class_name AudioFXPreset
extends Resource
## Cadena de efectos de sonido guardable (cueva, bajo el agua, radio...).
## Se aplica a un bus con AudioFX.apply() o con una ZonaFX3D/2D.

@export var effects: Array[AudioEffect] = []
## Volumen extra del bus mientras el preset está activo.
@export_range(-40.0, 12.0, 0.5) var volume_db := 0.0
@export_multiline var description := ""

func duplicate_effects() -> Array[AudioEffect]:
	var out: Array[AudioEffect] = []
	for e in effects:
		if e:
			out.append(e.duplicate(true))
	return out
