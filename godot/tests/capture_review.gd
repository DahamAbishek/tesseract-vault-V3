extends "res://tests/test_runner.gd"
## Takes the same review pictures at every milestone, so they can be compared
## side by side. Needs a screen, so no --headless. The word after -- names the
## set and its folder under docs/screens/:
##
##   godot --path godot -s res://tests/capture_review.gd -- m1
##   godot --path godot -s res://tests/capture_review.gd -- orbit
##   godot --path godot -s res://tests/capture_review.gd -- lineup
##   godot --path godot -s res://tests/capture_review.gd -- characters

const SCREENS := "res://docs/screens/"
const JPG_QUALITY := 0.88
const SIZE := Vector2i(1280, 720)
const DEV_SCENES: Dictionary[String, String] = {
	"lineup": "res://scenes/dev/kit_lineup.tscn",
	"characters": "res://scenes/dev/character_sheet.tscn",
}
## Long enough for cross-fades, beams and state cues to finish.
const SETTLE := 0.8
const ORBIT_YAWS := 8
const ORBIT_PITCHES: Array[float] = [20.0, 50.0]
## name: [level, yaw, pitch, distance]. Zero distance means the default one.
const POSES: Dictionary[String, Array] = {
	"level1_default": [0, 45.0, 35.264, 0.0],
	"level4_default": [3, 45.0, 35.264, 0.0],
	"level4_low": [3, 110.0, 15.0, 0.0],
	"level4_high": [3, 200.0, 65.0, 0.0],
	"level4_close": [3, 60.0, 30.0, 18.0],
}

var _main: Main
var _folder := ""
var _done := false


func label() -> String:
	return "REVIEW"


func still_running() -> bool:
	return not _done


func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	_folder = arguments[0] if not arguments.is_empty() else "review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENS + _folder))
	if DEV_SCENES.has(_folder):
		root.add_child((load(DEV_SCENES[_folder]) as PackedScene).instantiate())
		root.size = SIZE
		await create_timer(0.5).timeout
		await _shoot(DEV_SCENES[_folder].get_file().get_basename())
		_done = true
		return
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	root.size = SIZE
	await create_timer(0.5).timeout
	if _folder == "orbit":
		await _shoot_orbit()
	else:
		await _shoot_poses()
		await _shoot_moments()
	_done = true


func _shoot_orbit() -> void:
	_main.session.start_level(3)
	for pitch in ORBIT_PITCHES:
		for i in ORBIT_YAWS:
			var yaw := 360.0 * i / ORBIT_YAWS
			_look(yaw, pitch, 0.0)
			await _shoot("pitch%02d_yaw%03d" % [pitch, yaw])


func _shoot_poses() -> void:
	for pose in POSES:
		_main.session.start_level(POSES[pose][0])
		_look(POSES[pose][1], POSES[pose][2], POSES[pose][3])
		await _shoot(pose)


## Halfway through a turn, a guard who suspects, and an arrest.
func _shoot_moments() -> void:
	_look(45.0, 35.264, 0.0)
	_main.session.start_level(0)
	_main.session.play(VaultMove.rotate("y", 2, false))
	await create_timer(0.3).timeout
	await _shoot("mid_turn", 0.0)
	await _until_idle()
	await _play_golden("suspicious guard calms down", VaultTypes.SUSPICIOUS)
	await _shoot("suspicious")
	await _play_golden("loss: seen by a guard", VaultTypes.ALERTED)
	await _shoot("caught")


## Plays level 1's golden game until a guard reaches `detection`.
func _play_golden(game_name: String, detection: String) -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden/level-01.json"))
	_main.session.start_level(0)
	for game: Dictionary in golden["games"]:
		if game["name"] != game_name:
			continue
		for step: Dictionary in game["steps"]:
			_main.session.play(VaultMove.from_dict(step["move"]))
			await _until_idle()
			if _main.session.view.state.guards.any(func(guard: VaultGuard) -> bool: return guard.detection == detection):
				return


func _until_idle() -> void:
	while _main.busy:
		await process_frame


func _look(yaw: float, pitch: float, distance: float) -> void:
	_main.orbit.snap_to(deg_to_rad(yaw), deg_to_rad(pitch), distance if distance > 0.0 else Layout.ORBIT_DISTANCE)
	_main.orbit.finish()
	_main._apply_orbit()


func _shoot(shot: String, settle: float = SETTLE) -> void:
	await create_timer(settle).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("%s%s/%s.jpg" % [SCREENS, _folder, shot])
	check(root.get_texture().get_image().save_jpg(path, JPG_QUALITY) == OK, "saved %s" % shot)
