extends "res://tests/test_runner.gd"
## The beams light exactly the cells in guard_sight, for every guard at every
## step of every golden game:
##
##   godot --headless --path godot -s res://tests/run_vision.gd

var _main: Main
var _done := false


func label() -> String:
	return "VISION"


func still_running() -> bool:
	return not _done


func run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	if not _main.is_node_ready():
		await _main.ready
	_main.vault_view.instant = true
	for number in range(1, _main.session.level_count() + 1):
		var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden/level-0%d.json" % number))
		for game: Dictionary in golden["games"]:
			_play(golden["level_id"], game)
	# The root takes no new children until the first frame.
	await process_frame
	_test_state_cues()
	_test_marks_overlay()
	_done = true


func _play(level_id: String, game: Dictionary) -> void:
	var setup: Array[VaultMove] = []
	for move: Dictionary in game["setup"]:
		setup.append(VaultMove.from_dict(move))
	_main.session.start_from(VaultGame.resume_game(level_id, setup).view)
	for i: int in game["steps"].size():
		var step: Dictionary = game["steps"][i]
		_main.session.play(VaultMove.from_dict(step["move"]))
		if step["view"] != null:
			_check_beams(step["view"], "%s / %s / step %d" % [level_id, game["name"], i + 1])


## Against the golden file itself, so neither the rules nor the view is trusted.
func _check_beams(view: Dictionary, where: String) -> void:
	var guards: Array = view["state"]["guards"]
	for i in guards.size():
		var wanted: Array = view["guard_sight"][guards[i]["guard_id"]].map(
				func(cell: Array) -> Vector3i: return Vector3i(cell[0], cell[1], cell[2]))
		var lit := _main.vault_view.lit_cells(i)
		wanted.sort()
		lit.sort()
		check(Array(lit) == wanted, "%s: %s lights %s, not %s" % [where, guards[i]["guard_id"], lit, wanted])
		check(_main.vault_view.figures()[i + 1].detection == guards[i]["detection"], "%s: %s shows the wrong state" % [where, guards[i]["guard_id"]])


## Each change is cued, ends on the right icon, and never moves the person.
func _test_state_cues() -> void:
	var states: Array[String] = [VaultTypes.UNAWARE, VaultTypes.SUSPICIOUS, VaultTypes.ALERTED]
	for before in states:
		for after in states:
			if before == after:
				continue
			var figure := FigureView.for_guard(0, before)
			root.add_child(figure)
			figure.position = Vector3(1, 2, 3)
			var pose := figure.transform
			figure.show_detection(after, true)
			check(figure._cue == 1.0, "%s to %s gets a cue" % [before, after])
			for _frame in 90:
				figure._process(1.0 / 60.0)
				if figure.transform != pose:
					break
			check(figure.transform == pose, "%s to %s moves the person" % [before, after])
			check(figure._cue == 0.0 and figure._icon.mesh == Shapes.state_icon(after), "%s to %s ends on the new icon" % [before, after])
			check(figure._icon_material.albedo_color.is_equal_approx(Palette.STATE[after]), "%s to %s ends on the new colour" % [before, after])
			check(figure._icon.scale.is_equal_approx(Vector3.ONE), "%s to %s ends at normal size" % [before, after])
			figure.free()


func _test_marks_overlay() -> void:
	check(not _main.vault_view._marks.visible, "the floor marks are off by default")
	_main.vault_view.show_marks = true
	check(_main.vault_view._marks.visible, "the floor marks can be turned on")
