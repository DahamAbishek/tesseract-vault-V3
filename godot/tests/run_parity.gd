extends "res://tests/test_runner.gd"
## Replays the goldens recorded from the Python engine through the GDScript
## rules and compares every answer. One check per golden step:
##
##   godot --headless --path godot -s res://tests/run_parity.gd

const GOLDEN := "res://tests/golden/"
const HASH_LENGTH := 8


func label() -> String:
	return "PARITY"


func run() -> void:
	var manifest: Dictionary = _read("manifest.json")
	for file: String in manifest["steps"]:
		var before := checks
		if file == "replays.json":
			_check_replays(_read(file))
		else:
			_check_level(_read(file))
		var done := checks - before
		print("%s: %d steps" % [file, done])
		if done != int(manifest["steps"][file]):
			fail("%s has %d steps, but the manifest says %d" % [file, done, int(manifest["steps"][file])])


func _read(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(GOLDEN + file))


# --- full answers ---------------------------------------------------------------

func _check_level(golden: Dictionary) -> void:
	var level_id: String = golden["level_id"]
	var start := VaultGame.start_game(level_id)
	_compare(golden["start"], start.to_dict(), "%s start" % level_id)
	for game: Dictionary in golden["games"]:
		_check_game(level_id, game)


func _check_game(level_id: String, game: Dictionary) -> void:
	var setup: Array[VaultMove] = []
	for move: Dictionary in game["setup"]:
		setup.append(VaultMove.from_dict(move))
	var state := VaultGame.resume_game(level_id, setup).view.state

	for i: int in game["steps"].size():
		var step: Dictionary = game["steps"][i]
		var untouched := state.to_dict()
		var result := VaultGame.play_move(state, VaultMove.from_dict(step["move"]))
		var where := "%s / %s / step %d %s" % [level_id, game["name"], i + 1, step["move"]]
		var actual := {
			"error": null if result.ok else result.error_message,
			"view": result.view.to_dict() if result.ok else null,
		}
		_compare({"error": step["error"], "view": step["view"]}, actual, where)
		# Purity is a rule too. Only a violation is counted, so that the
		# number of checks stays equal to the number of golden steps.
		if first_difference(untouched, state.to_dict()) != "":
			fail("%s: the state it was given was changed" % where)
		if result.ok:
			state = result.view.state


func _compare(expected: Variant, actual: Variant, where: String) -> void:
	var difference := first_difference(expected, actual)
	check(difference == "", "%s\n      %s" % [where, difference])


# --- the recorded games the TypeScript port is tested with ------------------------

func _check_replays(replays: Array) -> void:
	for replay: Dictionary in replays:
		var expected: PackedStringArray = replay["checks"].split(" ")
		var view := VaultGame.start_game(replay["level"])
		check(_hash(JSON.stringify(view.to_dict(), "", false)) == expected[0], "%s: different start" % replay["level"])
		var moves: PackedStringArray = replay["moves"].split(" ")
		for i in moves.size():
			var result := VaultGame.play_move(view.state, _read_move(moves[i]))
			if result.ok:
				view = result.view
			var answer := JSON.stringify(view.to_dict(), "", false) if result.ok else result.error_message
			check(_hash(answer) == expected[i + 1], "different answer to move %d of %s: %s" % [i + 1, replay["level"], replay["moves"]])


func _hash(text: String) -> String:
	return text.sha256_text().left(HASH_LENGTH)


## "+x" is a step, "y2-" a counter-clockwise turn of layer 2 around y.
func _read_move(text: String) -> VaultMove:
	if text == VaultMove.WAIT:
		return VaultMove.wait()
	if text == VaultMove.INTERACT:
		return VaultMove.interact()
	if text.length() == 2:
		return VaultMove.step(text)
	return VaultMove.rotate(text[0], int(text[1]), text[2] == "+")
