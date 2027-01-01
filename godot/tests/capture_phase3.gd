extends Stage
## The fixed Phase 3 review set, taken the same way at every milestone.
## Everything after -- is read as: the folder under docs/screens/ (or a full
## path), and the game's own flags, such as --deterministic or --quality=flat.
##
##   godot --path godot -s res://tests/capture_phase3.gd --fixed-fps 60 \
##       --resolution 1920x1080 -- p3/m1 --deterministic
##
## Sets that are compared bit by bit are saved without loss ("--lossless").

const SCREENS := "res://docs/screens/"
const JPG_QUALITY := 0.9
const SIDES: Array[float] = [0.0, 90.0, 180.0, 270.0]
const SIDE_PITCH := 20.0
const CLOSE_DISTANCE := 18.0
## Halfway through the 0.6 s turn.
const MID_TURN_FRAMES := 18

var _folder := "p3/review"
var _lossless := false


func label() -> String:
	return "REVIEW"


func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument == "--lossless":
			_lossless = true
		elif not argument.begins_with("--"):
			_folder = argument
	if not _folder.is_absolute_path():
		_folder = ProjectSettings.globalize_path(SCREENS + _folder)
	DirAccess.make_dir_recursive_absolute(_folder)
	await open_game()
	await _level_4()
	await _level_1()
	finish()


func _level_4() -> void:
	main.session.start_level(3)
	look_default()
	await _shoot("01_level4_default")
	for i in SIDES.size():
		look(SIDES[i], SIDE_PITCH)
		await _shoot("%02d_level4_side%03d" % [i + 2, SIDES[i]])
	look(60.0, 30.0, CLOSE_DISTANCE)
	await _shoot("06_level4_close")
	look_default()
	main.session.play(VaultMove.rotate("y", 2, false))
	await frames(MID_TURN_FRAMES)
	await _shoot("07_level4_mid_turn", 0)
	await until_idle()


func _level_1() -> void:
	main.session.start_level(0)
	look_default()
	await _shoot("08_level1_start")
	look(60.0, 30.0, CLOSE_DISTANCE)
	await _shoot("09_guard_unaware")
	look_default()
	await play_golden(1, "suspicious guard calms down", VaultTypes.SUSPICIOUS)
	await _shoot("10_guard_suspicious")
	await play_golden(1, "loss: seen by a guard", VaultTypes.ALERTED)
	await _shoot("11_guard_alerted")
	# The alarm itself, as it looks before the arrest: this one has the beam.
	main.vault_view.start(main.session.view)
	await _shoot("12_guard_alerted_beam")
	await play_golden(1, "full win, then a move after the end")
	await _shoot("13_win")


func _shoot(shot: String, settle: int = SETTLE_FRAMES) -> void:
	await frames(settle)
	var image := await picture()
	check(image.get_size() == SIZE, "%s is %s" % [shot, image.get_size()])
	var path := _folder.path_join(shot)
	check((image.save_webp(path + ".webp") if _lossless else image.save_jpg(path + ".jpg", JPG_QUALITY)) == OK, "saved %s" % shot)
