class_name ErrorCatcher
extends Logger

## Cuenta los errores y avisos que registra el motor (push_error, errores de script,
## errores internos) mientras está instalado con `OS.add_logger`. Godot puede llamar a
## los loggers desde otros hilos, de ahí el mutex.

const TYPE_NAMES: Array[String] = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"]
const MAX_KEPT: int = 20

var count: int = 0
var samples: Array[String] = []
var _mutex := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	_mutex.lock()
	count += 1
	if samples.size() < MAX_KEPT:
		var kind: String = TYPE_NAMES[error_type] if error_type < TYPE_NAMES.size() else "ERROR"
		samples.append("%s: %s %s (%s:%d %s)" % [kind, code, rationale, file, line, function])
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass
