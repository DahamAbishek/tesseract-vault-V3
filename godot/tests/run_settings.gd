extends AppStage
## Settings: the file, what each one does, the credits and the dev gate:
##
##   godot --path godot -s res://tests/run_settings.gd -- --deterministic --data-dir=<folder>
##
## Needs a screen for the window settings, so no --headless.

const DEFAULTS := {
	"window_mode": "windowed", "window_size": Vector2i.ZERO, "vsync": true, "frame_cap": 0, "ui_scale": 1.0,
	"quality": "high", "orbit_speed": 1.0, "zoom_speed": 1.0, "reduce_motion": false, "pace": "normal",
	"volume_master": 0.8, "volume_music": 0.6, "volume_sfx": 0.8, "volume_ui": 0.7, "volume_ambience": 0.7, "mute": false,
}
const OTHERS := {
	"window_mode": "borderless", "window_size": Vector2i(1366, 768), "vsync": false, "frame_cap": 60, "ui_scale": 1.15,
	"quality": "low", "orbit_speed": 2.0, "zoom_speed": 0.5, "reduce_motion": true, "pace": "fast",
	"volume_master": 0.5, "volume_music": 0.0, "volume_sfx": 1.0, "volume_ui": 0.25, "volume_ambience": 0.1, "mute": true,
}
const SAME_PICTURE := 1.0

var _log := LogWatch.new()


func label() -> String:
	return "SETTINGS"


func run() -> void:
	OS.add_logger(_log)
	_test_defaults()
	_test_round_trip()
	_test_checks()
	_test_bad_files()
	_test_dev_gate()
	_test_credits()
	_test_window_sums()
	_log.take()
	await _test_same_picture()
	await _test_pace()
	await _test_real_window()
	var problems := _log.take()
	check(problems.is_empty(), "problems in the log: %s" % [problems.slice(0, 3)])
	check(ProjectSettings.get_setting_with_override("debug/file_logging/enable_file_logging.pc"), "a build writes a log file")
	check(ProjectSettings.get_setting("application/config/custom_user_dir_name") == "TesseractVault", "the folder's name")
	OS.remove_logger(_log)
	finish()


func _file(name_of: String) -> String:
	return DataFolder.path_of(name_of)


# --- the file --------------------------------------------------------------------------------------

func _test_defaults() -> void:
	check(AppSettings.new().to_dict().hash() == DEFAULTS.hash(), "the defaults are %s" % AppSettings.new().to_dict())
	check(AppSettings.load_from(_file("none.cfg")).to_dict().hash() == DEFAULTS.hash(), "no file means the defaults")
	check(QualityManager.menu_tiers() == (["low", "medium", "high"] as Array[String]), "the menu offers %s" % [QualityManager.menu_tiers()])


func _test_round_trip() -> void:
	var settings := AppSettings.new()
	for setting: String in OTHERS:
		settings.change(setting, OTHERS[setting])
	check(settings.save_to(_file("round.cfg")) == OK, "saved")
	check(not FileAccess.file_exists(_file("round.cfg.tmp")), "no temporary file is left")
	check(AppSettings.load_from(_file("round.cfg")).to_dict().hash() == OTHERS.hash(), "everything comes back")
	check(settings.save_to(_file("round.cfg")) == OK, "an old file is replaced")
	settings.reset()
	check(settings.to_dict().hash() == DEFAULTS.hash(), "reset goes back to the defaults")


func _test_checks() -> void:
	var cases: Array[Array] = [
		["orbit_speed", 99.0, 3.0], ["orbit_speed", -1.0, 0.25], ["orbit_speed", 2, 2.0], ["orbit_speed", NAN, 1.0],
		["volume_sfx", 1.5, 1.0], ["volume_master", -1, 0.0], ["volume_ui", "loud", 0.7], ["mute", 1, false],
		["orbit_speed", INF, 1.0], ["orbit_speed", "2", 1.0], ["zoom_speed", null, 1.0],
		["quality", "flat", "high"], ["quality", "cinematic", "high"], ["quality", 3, "high"],
		["window_mode", "upside down", "windowed"], ["window_size", Vector2i(3, 3), Vector2i.ZERO],
		["window_size", Vector2(1280, 720), Vector2i.ZERO], ["vsync", 1, true], ["frame_cap", 61, 0], ["frame_cap", 60.0, 0],
		["ui_scale", 9.0, 1.0], ["pace", "", "normal"], ["reduce_motion", "true", false],
	]
	for case in cases:
		var got: Variant = AppSettings.checked(case[0], case[1])
		check(typeof(got) == typeof(case[2]) and got == case[2], "%s = %s becomes %s" % [case[0], case[1], got])


func _test_bad_files() -> void:
	# One good setting after the bad part: a file that is refused must not half apply.
	var good := "\n[quality]\nquality=\"low\"\n"
	var refused: Dictionary[String, Variant] = {
		"empty": "", "garbage": "%&/(==\n][", "broken value": "[display]\nvsync=maybe(\n" + good,
		"unclosed text": "[display]\nwindow_mode=\"win" + good, "binary": PackedByteArray([0, 255, 3, 0, 91]),
		"very large": good + "; " + "x".repeat(200000), "a script": "[display]\nvsync=Object(Node,\"name\":\"x\")" + good,
		"a resource": "[display]\nvsync=Resource(\"res://scenes/app.tscn\")" + good, "not ascii": "[display]\nname=\"\u00e9\"" + good,
	}
	for what in refused:
		var path := _file("bad.cfg")
		_write(path, refused[what])
		check(AppSettings.load_from(path).to_dict().hash() == DEFAULTS.hash(), "%s: the defaults are used" % what)
	var usable: Dictionary[String, String] = {
		"missing sections": good, "unknown keys": "[display]\nmagic=7\n[nowhere]\nx=1" + good,
		"wrong types": "[display]\nvsync=\"no\"\nframe_cap=[1]\nwindow_size=4\n[camera]\norbit_speed={}" + good,
		"out of range": "[camera]\norbit_speed=-50\n[display]\nframe_cap=9999" + good, "in the wrong section": "[camera]\nvsync=false" + good,
	}
	for what in usable:
		_write(_file("bad.cfg"), usable[what])
		var found := AppSettings.load_from(_file("bad.cfg"))
		check(found.quality == "low", "%s: what is fine is used" % what)
		for setting: String in DEFAULTS:
			var value: Variant = found.get(setting)
			check(AppSettings.checked(setting, value) == value and typeof(value) == typeof(DEFAULTS[setting]), "%s: %s is %s" % [what, setting, value])
	# A folder that can't be written to: here, one that is really a file.
	check(AppSettings.new().save_to(_file("bad.cfg/settings.cfg")) != OK, "saving where it can't be done says so")


static func _write(path: String, content: Variant) -> void:
	DataFolder.prepare(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(content if content is PackedByteArray else (content as String).to_utf8_buffer())


# --- pure parts -----------------------------------------------------------------------------------------

func _test_dev_gate() -> void:
	var cases: Array[Array] = [
		[["editor", "debug"], [], true], [["debug"], [], true], [["release"], [], false], [[], [], false],
		[["release"], ["--dev"], true], [["release"], ["--deterministic"], false], [["release"], ["--development"], false],
	]
	for case in cases:
		var features: Array = case[0]
		var has := func(feature: String) -> bool: return feature in features
		check(DevGate.allows(has, PackedStringArray(case[1])) == case[2], "the dev gate with %s and %s" % [case[0], case[1]])


func _test_credits() -> void:
	var credits := load(CreditsData.PATH) as CreditsData
	var rows := AssetLedger.rows()
	check(credits.ledger_sha256 == AssetLedger.text().sha256_text(), "the credits are older than ASSETS.md: run tools/make_credits.gd")
	check(rows.size() > 10 and rows.size() == credits.entries.size(), "%d rows, %d credits" % [rows.size(), credits.entries.size()])
	var screen := CreditsScreen.new()
	var shown := "\n".join(screen.find_children("*", "Label", true, false).map(func(text: Label) -> String: return text.text))
	for row in rows:
		for part: String in ["name", "author", "licence", "source"]:
			check(row[part] in shown, "the credits lack the %s of %s" % [part, row["path"]])
	check(AppInfo.version() in shown and AppInfo.title() in shown, "the credits name the game")
	check(AppInfo.AUTHOR != "" or not "By " in shown, "no author line without an author")
	screen.free()


func _test_window_sums() -> void:
	var cases: Array[Array] = [
		[Vector2i.ZERO, Vector2i(1920, 1032), Vector2i(1600, 900)], [Vector2i.ZERO, Vector2i(3840, 2100), Vector2i(2560, 1440)],
		[Vector2i.ZERO, Vector2i(1366, 728), Vector2i(1280, 720)], [Vector2i.ZERO, Vector2i(1024, 700), Vector2i(1024, 700)],
		[Vector2i(1366, 768), Vector2i(1920, 1032), Vector2i(1366, 768)], [Vector2i(3840, 2160), Vector2i(1920, 1032), Vector2i(1600, 900)],
	]
	for case in cases:
		var got := DisplayControl.window_size_for(case[0], case[1])
		check(got == case[2], "%s on %s becomes %s" % [case[0], case[1], got])
	check(DisplayControl.centred(Vector2i(100, 50), Rect2i(10, 20, 200, 100)) == Vector2i(60, 45), "centred")


# --- in the app -----------------------------------------------------------------------------------------------

func _save_as_player(values: Dictionary) -> void:
	var settings := AppSettings.new()
	for setting: String in values:
		settings.change(setting, values[setting])
	settings.save_to(_file(AppSettings.FILE))


func _pick(setting: String, value: Variant) -> void:
	var screen := app.screen(AppFlow.State.SETTINGS) as SettingsScreen
	var chooser := screen._controls[setting] as Chooser
	for _i in chooser.choices.size():
		if chooser.choices[chooser.index][0] == value:
			return
		await click(chooser)
	check(chooser.choices[chooser.index][0] == value, "%s can't be set to %s" % [setting, value])


## Choosing a tier in the menu must look exactly like starting with it.
func _test_same_picture() -> void:
	for tier in QualityManager.menu_tiers():
		_save_as_player({"quality": tier})
		await open_app(SIZE)
		check(app.game.quality.tier == tier, "starts at %s" % app.game.quality.tier)
		var wanted := await _level_picture()
		await close_app()
		_save_as_player({"quality": "high" if tier != "high" else "low"})
		await open_app(SIZE)
		await click(button("Settings"))
		await _pick("quality", tier)
		await press(KEY_ESCAPE)
		check(AppSettings.load_from(_file(AppSettings.FILE)).quality == tier, "leaving the settings saves them")
		var difference := compare(wanted, await _level_picture())
		check(difference["mean"] <= SAME_PICTURE, "%s from the menu is off by %.3f" % [tier, difference["mean"]])
		print("SETTINGS %s: picture after switching differs by %.4f / 255" % [tier, difference["mean"]])
		await close_app()


func _level_picture() -> Image:
	app.play_level("level-04")
	await reach(AppFlow.State.PLAYING)
	await frames(SETTLE_FRAMES)
	return await app_picture()


func _test_pace() -> void:
	var lengths: Dictionary[String, float] = {}
	for pace: String in ["fast", "normal"]:
		_save_as_player({"pace": pace, "orbit_speed": 2.0, "zoom_speed": 0.5})
		await open_app(Vector2i(640, 360))
		check(main.orbit_speed == 2.0 and main.zoom_speed == 0.5, "the camera speeds are %s and %s" % [main.orbit_speed, main.zoom_speed])
		app.play_level("level-01")
		await reach(AppFlow.State.PLAYING)
		main.vault_view.beat_ended.connect(func(target: VaultState) -> void:
			var mismatch := main.vault_view.pose_mismatch(target)
			check(mismatch == "", "%s, end of a beat: %s" % [pace, mismatch]))
		var began := Time.get_ticks_msec()
		for move in golden_moves(1, "loss: seen by a guard"):
			main.session.play(move)
			await until_idle()
		lengths[pace] = Time.get_ticks_msec() - began
		await close_app()
	var share := lengths["fast"] / lengths["normal"]
	check(share > 0.4 and share < 0.65, "a game at Fast takes %.2f of the time" % share)


## The app as the real window's own, like a player has it.
func _test_real_window() -> void:
	DirAccess.remove_absolute(_file(AppSettings.FILE))
	app = (load("res://scenes/app.tscn") as PackedScene).instantiate()
	app.fade_seconds = 0.0
	root.add_child(app)
	main = app.game
	await reach(AppFlow.State.MENU)
	await create_timer(0.3).timeout
	var room := DisplayControl.usable_area(root)
	check(root.mode == Window.MODE_WINDOWED, "the first start is in a window")
	check(root.size == DisplayControl.window_size_for(Vector2i.ZERO, room.size), "its size is %s" % root.size)
	check((root.position - DisplayControl.centred(root.size, room)).length() <= 2.0, "it is centred: %s" % root.position)
	check(root.min_size == Vector2i(1280, 720), "its smallest size is %s" % root.min_size)
	app.flow.go(AppFlow.State.SETTINGS)
	await _check_display()
	await _check_keep_question()
	await _check_motion()
	app.queue_free()
	await frames(2)
	root.mode = Window.MODE_WINDOWED


func _check_display() -> void:
	app._on_setting_changed("vsync", false)
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "vsync off")
	app._on_setting_changed("vsync", true)
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED, "vsync on")
	app._on_setting_changed("frame_cap", 60)
	check(Engine.max_fps == 60, "a frame limit of %d" % Engine.max_fps)
	app._on_setting_changed("frame_cap", 0)
	check(Engine.max_fps == 0, "no frame limit")
	app._on_setting_changed("ui_scale", 1.3)
	await frames(2)
	check(is_equal_approx(root.content_scale_factor, 1.3), "the interface is larger")
	check(absf(root.get_visible_rect().size.y - 720.0 / 1.3) < 2.0, "the canvas is %s" % root.get_visible_rect().size)
	app._on_setting_changed("ui_scale", 1.0)


func _check_keep_question() -> void:
	var screen := app.screen(AppFlow.State.SETTINGS) as SettingsScreen
	var before := root.size
	app._on_setting_changed("window_size", Vector2i(1280, 720))
	await create_timer(0.3).timeout
	check(root.size == Vector2i(1280, 720) and screen._question.visible, "a new size is shown and asked about")
	# Nobody answers.
	screen._seconds_left = 0.05
	await create_timer(0.5).timeout
	check(root.size == before and app.settings.window_size == Vector2i.ZERO and not screen._question.visible, "no answer: back to %s" % root.size)
	app._on_setting_changed("window_size", Vector2i(1280, 720))
	app._on_chosen(SettingsScreen.KEEP)
	screen._show_question(false)
	check(app.settings.window_size == Vector2i(1280, 720), "kept")
	for mode: String in ["borderless", "exclusive", "windowed"]:
		app._on_setting_changed("window_mode", mode)
		await create_timer(0.6).timeout
		check(DisplayServer.window_get_mode() as int == DisplayControl.MODES[mode] as int, "%s is mode %d" % [mode, DisplayServer.window_get_mode()])
		screen.chosen.emit(SettingsScreen.KEEP)
	check(root.size == Vector2i(1280, 720), "back in a window of %s" % root.size)
	app.flow.go(AppFlow.State.MENU)
	check(AppSettings.load_from(_file(AppSettings.FILE)).window_size == Vector2i(1280, 720), "saved on leaving")


func _check_motion() -> void:
	app._on_setting_changed("reduce_motion", true)
	check(Determinism.reduce_motion and RoomLamp.is_still and not main.lighting._film.is_processing(), "reduced motion holds lamps and grain still")
	app._on_setting_changed("reduce_motion", false)
	check(not Determinism.reduce_motion, "motion is back")
	app._reset_settings()
	check(app.settings.to_dict().hash() == DEFAULTS.hash(), "reset in the app")
