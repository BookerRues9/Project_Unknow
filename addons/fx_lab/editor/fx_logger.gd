@tool
extends RefCounted
## Captura los errores de compilación de shaders (Godot 4.5+ tiene Logger).

var _log
var _active := false

func _init() -> void:
	if not ClassDB.class_exists("Logger"):
		return
	var src := GDScript.new()
	src.source_code = """extends Logger
var on := false
var msgs := []
var _m := Mutex.new()
func _log_error(function, file, line, code, rationale, editor_notify, error_type, script_backtraces):
	if not on:
		return
	_m.lock()
	msgs.append({"msg": str(code) if str(rationale) == "" else str(rationale), "code": str(code), "file": str(file), "line": int(line)})
	_m.unlock()
"""
	if src.reload() == OK:
		_log = src.new()
		OS.add_logger(_log)

func begin() -> void:
	if _log:
		_log.msgs.clear()
		_log.on = true

## Devuelve los errores del shader: [{msg, line}]
func end() -> Array:
	if _log == null:
		return []
	_log.on = false
	var out := []
	for m in _log.msgs:
		# Los errores del compilador de shaders no traen archivo de C++
		if m.file == "" and m.line > 0:
			out.append({"msg": m.code, "line": m.line})
	return out

func dispose() -> void:
	if _log:
		OS.remove_logger(_log)
		_log = null
