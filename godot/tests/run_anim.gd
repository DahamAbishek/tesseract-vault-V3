extends "res://tests/test_runner.gd"
## Which clip plays when, and that the clips fit the characters:
##
##   godot --headless --path godot -s res://tests/run_anim.gd

const FRAME := 1.0 / 60.0
## How far a standing foot may be from the floor.
const FLOOR_SLACK := 0.09
## A foot counts as planted below this height.
const PLANTED := 0.07
## Share of the body's movement that a planted foot may slide.
const MAX_SLIP := 0.25

const Kind := CharacterMotion.Kind

var _main: Main
var _done := false


func label() -> String:
	return "ANIM"


func still_running() -> bool:
	return not _done


func run() -> void:
	_test_mapping()
	_test_library()
	await process_frame
	for look: CharacterLook in [CharacterLook.player(), CharacterLook.guard(0), CharacterLook.guard(1)]:
		_test_fit(look)
		_test_feet_keep_up(look)
	await _test_games()
	_done = true


func _test_mapping() -> void:
	var here := Vector3i.ONE
	check(CharacterMotion.while_moving(here, here, false) == null, "standing still changes nothing")
	check(CharacterMotion.while_moving(here, Vector3i(1, 2, 1), true) == null, "riding a room changes nothing")
	for direction in VaultTypes.DIRECTIONS:
		var motion := CharacterMotion.while_moving(here, here + VaultTypes.DIRECTION_VECTOR[direction], false)
		var wanted := Kind.CLIMB if direction.ends_with("y") else Kind.TRAVEL
		check(motion.kind == wanted, "%s plays %s" % [direction, motion.clip()])
		check(motion.by_distance == (wanted == Kind.TRAVEL), "%s: only travelling follows the distance" % direction)
	check(CharacterMotion.player_at_rest(VaultTypes.IN_PROGRESS, false).kind == Kind.IDLE, "the player idles")
	check(CharacterMotion.player_at_rest(VaultTypes.WON, false).kind == Kind.WIN, "the player wins")
	check(CharacterMotion.player_at_rest(VaultTypes.LOST, true).kind == Kind.HELD, "the player is held")
	check(CharacterMotion.guard_at_rest(VaultTypes.UNAWARE, false).kind == Kind.IDLE, "an unaware guard idles")
	check(CharacterMotion.guard_at_rest(VaultTypes.SUSPICIOUS, false).kind == Kind.SUSPECT, "a suspicious guard looks")
	check(CharacterMotion.guard_at_rest(VaultTypes.ALERTED, false).kind == Kind.ALARM, "an alerted guard shouts")
	check(CharacterMotion.guard_at_rest(VaultTypes.ALERTED, true).kind == Kind.HOLD, "the catcher holds on")
	var taking := CharacterMotion.taking(0.5)
	check(taking.kind == Kind.TAKE and is_equal_approx(taking.rate * 0.5, CharacterMotion.TAKE_LENGTH), "taking fits its beat")


func _test_library() -> void:
	var library := CharacterModel.CLIPS
	check(CharacterMotion.CLIP.size() == Kind.size(), "every kind of motion has a clip")
	check(library.get_animation_list().size() == CharacterMotion.CLIP.size(), "the library holds only what is used")
	for kind: Kind in CharacterMotion.CLIP:
		var clip := CharacterMotion.CLIP[kind]
		check(library.has_animation(clip), "%s is missing" % clip)
		if not library.has_animation(clip):
			continue
		var animation := library.get_animation(clip)
		var plays_on: bool = kind in [Kind.IDLE, Kind.TRAVEL, Kind.CLIMB, Kind.SUSPECT, Kind.ALARM, Kind.HOLD, Kind.HELD]
		check((animation.loop_mode != Animation.LOOP_NONE) == plays_on, "%s: loops is %s" % [clip, not plays_on])
		for track in animation.get_track_count():
			# No root motion: the beats alone move people.
			if animation.track_get_path(track).get_subname(0) == "root" and animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
				var first: Vector3 = animation.track_get_key_value(track, 0)
				for key in animation.track_get_key_count(track):
					check(first.distance_to(animation.track_get_key_value(track, key)) < 0.001, "%s moves the root" % clip)
	check(is_equal_approx(snappedf(library.get_animation(CharacterMotion.CLIP[Kind.TAKE]).length, 0.0001), CharacterMotion.TAKE_LENGTH),
			"TAKE_LENGTH is the clip's length")


## The clips were made on another body: all bones exist, and the feet touch the floor.
func _test_fit(look: CharacterLook) -> void:
	var model := CharacterModel.new(look)
	root.add_child(model)
	model.set_process(false)
	var skeleton := _skeleton(model)
	for clip in CharacterModel.CLIPS.get_animation_list():
		var animation := CharacterModel.CLIPS.get_animation(clip)
		for track in animation.get_track_count():
			var bone := animation.track_get_path(track).get_subname(0)
			check(skeleton.find_bone(bone) >= 0, "%s: %s has no bone %s" % [clip, look.model, bone])
	for kind: Kind in [Kind.IDLE, Kind.SUSPECT, Kind.ALARM, Kind.HELD, Kind.WIN]:
		model.play(CharacterMotion.make(kind))
		for _frame in 30:
			model.advance(FRAME, 0.0)
		var low := minf(_foot(skeleton, "ball_l").y, _foot(skeleton, "ball_r").y)
		check(absf(low) < FLOOR_SLACK, "%s in %s: the lower foot is at %.3f m" % [look.model, CharacterMotion.CLIP[kind], low])
	check(model.transform == Transform3D.IDENTITY, "clips leave the person's root alone")
	model.free()


## Crosses one room the way a beat does, and watches the planted foot.
func _test_feet_keep_up(look: CharacterLook) -> void:
	var model := CharacterModel.new(look)
	root.add_child(model)
	model.set_process(false)
	var skeleton := _skeleton(model)
	model.play(CharacterMotion.make(Kind.TRAVEL))
	# Get the cross-fade out of the way.
	for _frame in 60:
		model.advance(FRAME, 0.1)
	var slips := PackedFloat64Array()
	var frames := 240
	var last: Dictionary[String, Vector3] = {}
	for frame in range(1, frames + 1):
		var before := model.position.z
		model.position.z = VaultView.ease_on_foot(float(frame) / frames) * Layout.ROOM_PITCH * 3.0
		var moved := model.position.z - before
		model.advance(FRAME, moved)
		for bone: String in ["ball_l", "ball_r"]:
			var foot := _foot(skeleton, bone)
			if last.has(bone) and foot.y < PLANTED and last[bone].y < PLANTED and moved > 0.001:
				slips.append(absf(foot.z - last[bone].z) / moved)
			last[bone] = foot
	slips.sort()
	check(slips.size() > 10, "%s: a foot is planted in only %d frames" % [look.model, slips.size()])
	if not slips.is_empty():
		var slip := slips[slips.size() >> 1]
		print("ANIM %s: a planted foot slides %.0f%% of the distance" % [look.model, slip * 100.0])
		check(slip < MAX_SLIP, "%s: the feet skate, %.0f%%" % [look.model, slip * 100.0])
	model.free()


func _skeleton(model: CharacterModel) -> Skeleton3D:
	return model.find_children("*", "Skeleton3D", true, false)[0]


func _foot(skeleton: Skeleton3D, bone: String) -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin


## Real games through the real scene: at rest, everyone plays what the state says.
func _test_games() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	if not _main.is_node_ready():
		await _main.ready
	_main.vault_view.instant = true
	for number in _main.session.level_count():
		var golden: Dictionary = JSON.parse_string(
				FileAccess.get_file_as_string("res://tests/golden/level-0%d.json" % (number + 1)))
		for game: Dictionary in golden["games"]:
			if not game["setup"].is_empty() or game["name"].begins_with("rotation"):
				continue
			_main.session.start_level(number)
			for step: Dictionary in game["steps"]:
				_main.session.play(VaultMove.from_dict(step["move"]))
				_check_people(game["name"])


func _check_people(game_name: String) -> void:
	var state := _main.session.view.state
	var figures := _main.vault_view.figures()
	var wanted_player := Kind.IDLE
	if state.status != VaultTypes.IN_PROGRESS:
		wanted_player = Kind.WIN if state.status == VaultTypes.WON else Kind.HELD
	check(figures[0].model.motion.kind == wanted_player, "%s: the player plays %s" % [game_name, figures[0].model.motion.clip()])
	var at_rest: Dictionary[String, Kind] = {
		VaultTypes.UNAWARE: Kind.IDLE, VaultTypes.SUSPICIOUS: Kind.SUSPECT, VaultTypes.ALERTED: Kind.ALARM,
	}
	for i in state.guards.size():
		var wanted := Kind.HOLD if i == VaultView.catcher_index(state) else at_rest[state.guards[i].detection]
		var playing := figures[i + 1].model.motion
		check(playing.kind == wanted, "%s: %s plays %s" % [game_name, state.guards[i].guard_id, playing.clip()])
