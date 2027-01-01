class_name LogWatch
extends Logger
## Collects every error and warning the engine or a script reports, so that a
## test can insist on a clean log. Register it with OS.add_logger().

var problems: Array[String] = []
## Other threads log too.
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	_lock.lock()
	problems.append("%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function])
	_lock.unlock()


## What was logged since the last call.
func take() -> Array[String]:
	_lock.lock()
	var found := problems.duplicate()
	problems.clear()
	_lock.unlock()
	return found
