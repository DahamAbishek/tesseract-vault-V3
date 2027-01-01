extends "res://tests/test_runner.gd"
## Plays level 1 in a real window with real key presses, to a win and then to
## a loss, and saves screenshots to docs/screens/play/. Every state is compared with
## the Python golden. Needs a screen, so no --headless:
##
##   godot --path godot -s res://tests/run_play.gd

const SCREENS := "res://docs/screens/play/"
const GOLDEN := "res://tests/golden/level-01.json"
## Halfway through the 0.6 s rotate beat.
const MID_TURN_SECONDS := 0.3
const SETTLE_SECONDS := 0.3
const FPS_SECONDS := 4.0

var _main: Main
var _done := false


func label() -> String:
	return "PLAY"


func still_running() -> bool:
	return not _done


func run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(SETTLE_SECONDS)
	_main.vault_view.beat_ended.connect(_on_beat_ended)
	await _shoot("01_start")

	await _play_golden("full win, then a move after the end", true)
	check(_main.session.view.state.status == VaultTypes.WON, "level 1 is won")
	await _shoot("05_win")

	await _press(KEY_T)
	check(_main.session.view.state.turn_count == 0, "T restarts the level")
	_shoot_arrest()
	await _play_golden("loss: seen by a guard", false)
	check(_main.session.view.state.status == VaultTypes.LOST, "level 1 is lost")
	await _shoot("04_guard_alerted")

	await _press(KEY_T)
	await _play_golden("suspicious guard calms down", false)
	await _press(KEY_T)
	await _press(KEY_V)
	await _shoot("06_my_floor_only")
	await _press(KEY_V)
	await _press(KEY_N)
	check(_main.session.level_number == 1, "N goes to the next level")
	await _check_mouse()
	for _level in 2:
		await _press(KEY_N)
	await _shoot("07_level_4")
	await _measure_fps()
	_done = true


## Must be seen while it happens, not only once it is over.
func _shoot_arrest() -> void:
	while _main.session.view.state.status != VaultTypes.LOST:
		await process_frame
	while _main.vault_view.arrest_progress < 0.5:
		await process_frame
	await _shoot("04b_guard_walks_over")


## Real mouse events: a drag turns the view a quarter, and D then follows it.
func _check_mouse() -> void:
	var quarter := PI / 2.0 / Layout.ORBIT_DRAG_SPEED
	for _i in 10:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.relative = Vector2(-quarter / 10.0, 0.0)
		Input.parse_input_event(motion)
	await _wait(1.0)
	check(absf(_main.orbit.yaw - Layout.ORBIT_YAW - PI / 2.0) < 0.001, "the drag went to yaw %f" % _main.orbit.yaw)
	check(ViewOrientation.direction_for(ViewOrientation.DOWN_RIGHT, _main.orbit.control_frame()) == "-z", "D follows the view")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await _wait(1.0)
	check(_main.orbit.distance < Layout.ORBIT_DISTANCE, "the wheel zooms in")
	await _press(Main.DEFAULT_VIEW)
	await _wait(1.5)
	check(_main.camera.position.distance_to(Layout.CAMERA_POSITION) < 0.001, "C comes back to the default view")


func _on_beat_ended(target: VaultState) -> void:
	var mismatch := _main.vault_view.pose_mismatch(target)
	check(mismatch == "", "end of a beat: %s" % mismatch)


func _play_golden(game_name: String, shoot_turn: bool) -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))
	for game: Dictionary in golden["games"]:
		if game["name"] != game_name:
			continue
		for step: Dictionary in game["steps"]:
			await _play_step(VaultMove.from_dict(step["move"]), shoot_turn)
			shoot_turn = shoot_turn and step["move"]["action"] != VaultMove.ROTATE
			if step["view"] != null:
				var difference := first_difference(step["view"], _main.session.view.to_dict())
				check(difference == "", "%s: %s" % [game_name, difference])
			if _has_suspicious_guard():
				await _shoot("04a_guard_suspicious")


func _has_suspicious_guard() -> bool:
	return _main.session.view.state.guards.any(
			func(guard: VaultGuard) -> bool: return guard.detection == VaultTypes.SUSPICIOUS)


## The keys a player would press for this move.
func _play_step(move: VaultMove, shoot_turn: bool) -> void:
	match move.action:
		VaultMove.STEP:
			var slot: String = ViewOrientation.SLOT_DIRECTION.find_key(move.direction)
			await _press(Main.STEP_KEYS.find_key(slot))
		VaultMove.INTERACT:
			await _press(Main.GRAB)
		VaultMove.WAIT:
			await _press(Main.WAIT)
		VaultMove.ROTATE:
			var number := VaultTypes.AXIS_INDEX[move.axis] * VaultTypes.GRID_SIZE + move.layer_index + 1
			await _press((KEY_0 + number) as Key)
			if shoot_turn:
				await _shoot("02_layer_selected")
			# Seen from the + side, the engine's clockwise looks the other way.
			var key := Main.TURN_COUNTER_CLOCKWISE if move.clockwise else Main.TURN_CLOCKWISE
			if shoot_turn:
				_send(key)
				await _wait(MID_TURN_SECONDS)
				await _shoot("03_mid_rotation")
				# Must be ignored: a beat is playing.
				_send(Main.WAIT)
				await _until_idle()
			else:
				await _press(key)


func _press(key: Key) -> void:
	_send(key)
	await process_frame
	await _until_idle()


func _send(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _until_idle() -> void:
	await process_frame
	while _main.busy:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shoot(shot: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + shot + ".png"))
	check(error == OK, "saved %s" % shot)


func _measure_fps() -> void:
	await _fps("as shipped (vsync on)")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(SETTLE_SECONDS)
	await _fps("vsync off")


func _fps(what: String) -> void:
	var frames := Engine.get_frames_drawn()
	var began := Time.get_ticks_usec()
	await _wait(FPS_SECONDS)
	print("FPS %s: %.0f" % [what, (Engine.get_frames_drawn() - frames) * 1000000.0 / (Time.get_ticks_usec() - began)])
