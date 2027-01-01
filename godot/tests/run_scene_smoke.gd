extends "res://tests/test_runner.gd"
## Plays turns through the real scene with animation time set to zero, and
## checks that everything ends where the rules say:
##
##   godot --headless --path godot -s res://tests/run_scene_smoke.gd

var _main: Main


func label() -> String:
	return "SMOKE"


func run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	# Nodes added during _initialize only become ready once the loop runs.
	if not _main.is_node_ready():
		await _main.ready
	_main.vault_view.instant = true
	_main.vault_view.beat_ended.connect(_on_beat_ended)
	_test_every_turn_from_the_start()
	_test_turns_on_top_of_each_other()
	_test_known_games()
	_test_screen_directions()
	_test_turns_look_right()
	_main.queue_free()


func still_running() -> bool:
	return _main != null and not _main.is_node_ready()


## The no-snap rule: the last animated pose is the next state's pose.
func _on_beat_ended(target: VaultState) -> void:
	var mismatch := _main.vault_view.pose_mismatch(target)
	check(mismatch == "", "end of a beat: %s" % mismatch)


## Level 1 with a unique tag on each room. The rules carry the tag along, so
## the state itself says where each room must end up. No guards, so nothing
## can end the game halfway.
func _start_tagged() -> void:
	var state := VaultGame.start_game("level-01").state.copy()
	var rooms: Dictionary[String, VaultRoom] = {}
	for key in state.rooms:
		rooms[key] = state.rooms[key].copy()
		rooms[key].room_type = "tag " + key
	state.set_rooms(rooms)
	state.set_guards([] as Array[VaultGuard])
	_main.session.start_from(GameView.describe(state))


func _turn_and_check(move: VaultMove) -> void:
	var tags: Dictionary[RoomView, String] = {}
	for room_view in _main.vault_view.room_views():
		tags[room_view] = room_view.room.room_type
	_main.session.play(move)
	var state := _main.session.view.state
	for room_view in tags:
		for key in state.rooms:
			if state.rooms[key].room_type == tags[room_view]:
				var wanted := Layout.cell_to_world(VaultTypes.key_to_coord(key))
				check(room_view.global_position.is_equal_approx(wanted), "%s ended at %s, not in cell %s after %s%d %s" % [
					tags[room_view], room_view.global_position, key, move.axis, move.layer_index, move.clockwise])


func _all_turns() -> Array[VaultMove]:
	var moves: Array[VaultMove] = []
	for axis in VaultTypes.AXES:
		for layer in VaultTypes.GRID_SIZE:
			for clockwise: bool in [true, false]:
				moves.append(VaultMove.rotate(axis, layer, clockwise))
	return moves


func _test_every_turn_from_the_start() -> void:
	for move in _all_turns():
		_start_tagged()
		_turn_and_check(move)


func _test_turns_on_top_of_each_other() -> void:
	_start_tagged()
	var moves := _all_turns()
	# Not in pairs, or each turn would just undo the one before.
	for i in moves.size():
		_turn_and_check(moves[(i * 7) % moves.size()])


## Real games with guards, riding, grabbing, winning and losing. Every beat is
## checked by _on_beat_ended.
func _test_known_games() -> void:
	for number in _main.session.level_count():
		var golden: Dictionary = JSON.parse_string(
				FileAccess.get_file_as_string("res://tests/golden/level-0%d.json" % (number + 1)))
		for game: Dictionary in golden["games"]:
			if not game["setup"].is_empty() or game["name"].begins_with("rotation"):
				continue
			_main.session.start_level(number)
			for step: Dictionary in game["steps"]:
				_main.session.play(VaultMove.from_dict(step["move"]))
			check(_main.vault_view.room_views().size() == 27, "still 27 rooms")
			_check_guards_on_screen(_main.session.view.state, game["name"])


## After a loss one guard has come to the player. Everyone else stays put.
func _check_guards_on_screen(state: VaultState, game_name: String) -> void:
	var catcher := VaultView.catcher_index(state)
	check((catcher >= 0) == (state.status == VaultTypes.LOST), "%s: a catcher only after a loss" % game_name)
	for i in state.guards.size():
		var wanted := state.player_position if i == catcher else state.guards[i].position
		check(_main.vault_view.guard_cell(i) == wanted, "%s: %s stands in %s" % [
			game_name, state.guards[i].guard_id, _main.vault_view.guard_cell(i)])


## Where each step leads on screen, through the real camera. Screen y grows down.
func _test_screen_directions() -> void:
	var wanted: Dictionary[String, Vector2] = {
		ViewOrientation.UP_RIGHT: Vector2(1, -1), ViewOrientation.DOWN_RIGHT: Vector2(1, 1),
		ViewOrientation.DOWN_LEFT: Vector2(-1, 1), ViewOrientation.UP_LEFT: Vector2(-1, -1),
		ViewOrientation.UP: Vector2(0, -1), ViewOrientation.DOWN: Vector2(0, 1),
	}
	for slot in wanted:
		var direction := ViewOrientation.SLOT_DIRECTION[slot]
		var step := Vector3(VaultTypes.DIRECTION_VECTOR[direction])
		var moved := _main.camera.unproject_position(step) - _main.camera.unproject_position(Vector3.ZERO)
		# Less than a pixel sideways counts as straight up or down.
		var seen := Vector2(0.0 if absf(moved.x) < 1.0 else signf(moved.x), signf(moved.y))
		check(seen == wanted[slot], "%s (%s) goes %s on screen" % [slot, direction, seen])


## E must look clockwise on every layer: seen from the camera, a room's path
## around the middle of its layer bends to the right.
func _test_turns_look_right() -> void:
	for number in range(1, 10):
		var layer := Layer.from_number(number)
		for looks_clockwise: bool in [true, false]:
			var move := ViewOrientation.rotate_move_for(layer, looks_clockwise, _main.camera.position)
			var middle := Vector3i.ONE
			middle[VaultTypes.AXIS_INDEX[layer.axis]] = layer.index
			var start := middle
			start[(VaultTypes.AXIS_INDEX[layer.axis] + 1) % 3] = 2
			var end := VaultMatrix.rotate_coordinate(start, move.axis, move.clockwise)
			var centre := _main.camera.unproject_position(Layout.cell_to_world(middle))
			var from := _main.camera.unproject_position(Layout.cell_to_world(start)) - centre
			var to := _main.camera.unproject_position(Layout.cell_to_world(end)) - centre
			# With y pointing down, a positive cross product is clockwise.
			check((from.cross(to) > 0.0) == looks_clockwise, "layer %d looks the wrong way round" % number)
