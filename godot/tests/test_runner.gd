class_name TestRunner
extends SceneTree
## Base for the headless runners. Headless Godot can exit 0 after a script
## error, so each run ends with exactly one "<LABEL> RESULT" line, and that
## line is what decides whether it passed.

## Mismatches printed in full before the rest are only counted.
const MAX_REPORTED := 20

var checks := 0
var failures := 0
var _completed := false


## Overridden: the name in the final line.
func label() -> String:
	return "TEST"


## Overridden: the tests. May await.
func run() -> void:
	pass


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	await run()
	_completed = true


## Runs after _initialize even if a script error cut the tests short, which
## is what guarantees the final line.
func _process(_delta: float) -> bool:
	if not _completed and not still_running():
		fail("the run stopped early: see the script error above")
		_completed = true
	if not _completed:
		return false
	print("%s RESULT: %d checks, %d failures" % [label(), checks, failures])
	quit(1 if failures > 0 else 0)
	return true


## Overridden by runners that need several frames.
func still_running() -> bool:
	return false


func check(passed: bool, message: String) -> void:
	checks += 1
	if not passed:
		fail(message)


func fail(message: String) -> void:
	failures += 1
	if failures <= MAX_REPORTED:
		print("FAIL: ", message)


## Path and values of the first difference, or "" if equal. Strict about the
## order of arrays AND of dictionary keys, because the rules depend on both.
static func first_difference(expected: Variant, actual: Variant, path: String = "") -> String:
	if expected is Dictionary and actual is Dictionary:
		if expected.keys() != actual.keys():
			return "%s keys: expected %s, got %s" % [path, expected.keys(), actual.keys()]
		for key: Variant in expected:
			var inner := first_difference(expected[key], actual[key], "%s.%s" % [path, key])
			if inner != "":
				return inner
		return ""
	if expected is Array and actual is Array:
		if expected.size() != actual.size():
			return "%s: expected %s, got %s" % [path, expected, actual]
		for i: int in expected.size():
			var inner := first_difference(expected[i], actual[i], "%s[%d]" % [path, i])
			if inner != "":
				return inner
		return ""
	# JSON numbers are floats; the rules use integers.
	var numbers := (expected is float or expected is int) and (actual is int)
	if (numbers or typeof(expected) == typeof(actual)) and expected == actual:
		return ""
	return "%s: expected %s, got %s" % [path, expected, actual]
