extends AppStage
## Pictures of every screen at three window sizes. A tool, not a test:
##
##   godot --path godot -s res://tests/capture_ui.gd --fixed-fps 60 -- --deterministic --out=m1 --data-dir=<folder>

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080)]
const FOLDER := "res://docs/screens/p4/%s/"
const JPG_QUALITY := 0.85

var _folder := FOLDER % "last"


func label() -> String:
	return "CAPTURE"


func run() -> void:
	var out := LaunchOptions.value_of("--out=", OS.get_cmdline_user_args())
	if out != "":
		_folder = FOLDER % out
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	for size in SIZES:
		await open_app(size)
		await _tour(size)
		await close_app()
	finish()


func _tour(size: Vector2i) -> void:
	await _shoot(size, "menu")
	for level_id in GameSession.level_ids():
		app.saves.discard(level_id)
	app.scores.offer("level-01", golden_moves(1, "full win, then a move after the end"), 5)
	app.saves.save("level-02", [VaultMove.wait(), VaultMove.wait()] as Array[VaultMove], 2)
	SafeFile.write(SaveStore.path_of("level-03"), "oops", func(_text: String) -> String: return "")
	await click(button("Play"))
	await _shoot(size, "levels")
	var levels := app.screen(AppFlow.State.LEVELS) as LevelsScreen
	for level_id: String in ["level-02", "level-03"]:
		levels.ask(level_id)
		await _shoot(size, "resume_question" if level_id == "level-02" else "refused_save")
		await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	for entry: String in ["Settings", "Credits"]:
		await click(button(entry))
		await _shoot(size, entry.to_lower())
		if entry == "Settings":
			(app.screen(AppFlow.State.SETTINGS) as SettingsScreen).ask_keep()
			await _shoot(size, "keep_question")
			await press(KEY_ESCAPE)
		await press(KEY_ESCAPE)
	await _play("level-04")
	await _shoot(size, "level_4")
	look(60.0, 30.0, Layout.ORBIT_MIN_DISTANCE)
	await _shoot(size, "closest_zoom")
	look_default()
	await _play("level-01")
	for move in golden_moves(1, "suspicious guard calms down"):
		await press_move(move)
		await until_idle()
		if main.session.view.state.guards.any(func(guard: VaultGuard) -> bool: return guard.detection == VaultTypes.SUSPICIOUS):
			break
	await _shoot(size, "suspicious")
	await press(KEY_ESCAPE)
	await _shoot(size, "pause")
	await click(button("Restart"))
	await _shoot(size, "restart_question")
	await press(KEY_ESCAPE)
	await click(button("Controls"))
	await _shoot(size, "controls")
	await press(KEY_ESCAPE)
	await _play_to_the_end(size, "full win, then a move after the end", "win")
	await _play_to_the_end(size, "loss: seen by a guard", "loss")


func _play(level_id: String) -> void:
	app.play_level(level_id)
	await reach(AppFlow.State.PLAYING)


func _play_to_the_end(size: Vector2i, game_name: String, shot: String) -> void:
	await _play("level-01")
	for move in golden_moves(1, game_name):
		await press_move(move)
		await until_idle()
	await reach(AppFlow.State.RESULT)
	await _shoot(size, shot)


func _shoot(size: Vector2i, shot: String) -> void:
	await frames(SETTLE_FRAMES)
	var image := await app_picture()
	check(image.get_size() == size, "%s is %s" % [shot, image.get_size()])
	var path := ProjectSettings.globalize_path("%s%s_%dx%d.jpg" % [_folder, shot, size.x, size.y])
	check(image.save_jpg(path, JPG_QUALITY) == OK, "saved %s" % shot)
