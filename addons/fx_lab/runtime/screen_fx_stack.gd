@tool
class_name ScreenFXStack
extends Resource
## Lista de efectos de pantalla guardable como .tres (por ejemplo, el "look"
## de una zona o de un nivel). La usa el nodo ScreenFX.

## Materiales de los efectos, en orden (el primero se aplica primero).
@export var effects: Array[ShaderMaterial] = []
## Efectos apagados (por índice). Si falta un índice, el efecto está activo.
@export var disabled: Array[int] = []

func is_enabled(i: int) -> bool:
	return not disabled.has(i)
