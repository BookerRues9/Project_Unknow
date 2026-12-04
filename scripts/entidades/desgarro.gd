extends CanvasLayer
## EfectoDesgarro — golpe visual de "el código se desgarra". Se instancia al
## impactar, suena/tiembla y se autodestruye. Autónomo: no depende de fx_lab.
##
## Uso:  EfectoDesgarro.disparar(get_tree().current_scene, 0.5)

const SHADER := "res://assets/shaders/fx/desgarro.gdshader"

var _rect: ColorRect
var _mat: ShaderMaterial

func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_mat.set_shader_parameter("fuerza", 0.0)
	_rect.material = _mat
	add_child(_rect)

## Reproduce el desgarro durante 'dur' segundos y se borra.
func reproducir(dur: float = 0.5) -> void:
	var tw := create_tween()
	# Golpe fuerte que decae rápido (sacudida de datos).
	tw.tween_method(_set_fuerza, 1.0, 0.0, dur).set_ease(Tween.EASE_OUT)
	await tw.finished
	queue_free()

func _set_fuerza(v: float) -> void:
	_mat.set_shader_parameter("fuerza", v)

## Atajo estático: crea el efecto en 'raiz' y lo dispara.
static func disparar(raiz: Node, dur: float = 0.5) -> void:
	var e = load("res://escenas/entidades/desgarro/desgarro.tscn").instantiate()
	raiz.add_child(e)
	e.reproducir(dur)
