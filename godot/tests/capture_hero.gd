extends Stage
## Six portfolio pictures at 3840x2160 on the Cinematic tier, without the HUD.
## A tool, not a test. Needs a screen, which may be smaller than the pictures:
## the game is drawn into a viewport of its own.
##
##   godot --path godot -s res://tests/capture_hero.gd --fixed-fps 60 -- --deterministic

const FOLDER := "res://docs/screens/hero/"
const PICTURE := Vector2i(3840, 2160)
const JPG_QUALITY := 0.9
## Halfway through the 0.6 s turn.
const MID_TURN_FRAMES := 18
## The camera of the detail shot, from the guard's head, in metres.
const DETAIL_FROM := Vector3(3.6, 1.5, 4.0)
const HEAD := 1.5

var _stage := SubViewport.new()


func label() -> String:
	return "HERO"


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	_stage.size = PICTURE
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_stage)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_stage.add_child(main)
	await frames(2)
	main._hud.visible = false
	main.quality.haze = true
	main.quality.set_tier(LookPresets.CINEMATIC)
	await _level_4()
	await _level_1()
	finish()


func _level_4() -> void:
	main.session.start_level(3)
	look_default()
	await _shoot("1_default_view")
	look(60.0, 28.0, 21.0)
	await _shoot("2_three_quarter")
	look(38.0, 26.0, 29.0)
	main.session.play(VaultMove.rotate("y", 2, false))
	await frames(MID_TURN_FRAMES)
	await _shoot("3_mid_turn", 0)
	await until_idle()


func _level_1() -> void:
	await play_golden(1, "loss: seen by a guard", VaultTypes.ALERTED)
	# The alarm itself, as it looks before the arrest: this one has the beam.
	main.vault_view.start(main.session.view)
	look(50.0, 24.0, 28.0)
	await _shoot("4_alarm")
	await play_golden(1, "full win, then a move after the end")
	look(45.0, 30.0, 25.0)
	await _shoot("5_win")
	main.session.start_level(0)
	await frames(SETTLE_FRAMES)
	var head := main.vault_view.people()[2].global_position + Vector3.UP * HEAD
	main.camera.look_at_from_position(head + DETAIL_FROM, head)
	await _shoot("6_detail")


func _shoot(shot: String, settle: int = SETTLE_FRAMES) -> void:
	await frames(settle)
	await RenderingServer.frame_post_draw
	var image := _stage.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	check(image.get_size() == PICTURE, "%s is %s" % [shot, image.get_size()])
	check(image.save_jpg(ProjectSettings.globalize_path(FOLDER + shot + ".jpg"), JPG_QUALITY) == OK, "saved %s" % shot)
