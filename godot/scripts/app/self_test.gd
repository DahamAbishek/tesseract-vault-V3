class_name SelfTest
extends Node
## Lets an exported build check itself: start it with `-- --selftest`. It plays
## every level, checks what only breaks in a build, measures each tier, writes
## selftest.json and quits with 0 or 1. It never touches a player's files:
## App moves the data folder away first.
##
## tools/check_release.ps1 runs it and judges the numbers.

const FLAG := "--selftest"
## The same without measuring the tiers, which takes most of the time.
const QUICK := "--selftest-quick"
const REPORT := "selftest.json"
## A winning run of each level. tests/ is not in a build, so they are here.
## `x1-` turns layer 1 of axis x counter-clockwise.
const WINS: Dictionary[String, String] = {
	"level-01": "+x y2- x0- -x grab",
	"level-02": "x1- -x y0+ x1+ -x +y grab -y +x +z",
	"level-03": "+z +z z1- -z -x -y grab +y +x +z x2-",
	"level-04": "-y z2- x0+ -x grab z1+ x1- +x -y -z grab +z +y -x",
}
const TIERS: Array[String] = [LookPresets.LOW, LookPresets.MEDIUM, LookPresets.HIGH, LookPresets.CINEMATIC]
const WINDOW := Vector2i(1920, 1080)
const MEASURED_LEVEL := "level-04"
## Of the normal beat length, to get through four levels quickly.
const PACE := 0.3
const WARM_UP_SECONDS := 1.5
## Half of each tier's ten seconds stands still, and half turns.
const STILL_SECONDS := 5.0
const TURNING_SECONDS := 5.0
## Longest wait for any screen. Then the test fails instead of hanging.
const PATIENCE_SECONDS := 30.0

var _app: App
var _checks := 0
var _failures: Array[String] = []
var _report := {}


func _init(app: App) -> void:
	_app = app


static func is_asked() -> bool:
	return FLAG in OS.get_cmdline_user_args() or _is_quick()


static func _is_quick() -> bool:
	return QUICK in OS.get_cmdline_user_args()


func _ready() -> void:
	await _reach(AppFlow.State.MENU)
	_report["first_menu_ms"] = Time.get_ticks_msec()
	_describe()
	_check_package()
	_check_round_trips()
	await _play_levels()
	if not _is_quick():
		await _measure()
	_finish()


func _check(is_right: bool, what: String) -> void:
	_checks += 1
	if not is_right:
		_failures.append(what)
		print("SELFTEST FAIL: ", what)


func _reach(state: AppFlow.State) -> void:
	var until := Time.get_ticks_msec() + int(PATIENCE_SECONDS * 1000.0)
	while (_app.flow.state != state or _app.is_fading()) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_check(_app.flow.state == state, "never reached %s" % AppFlow.State.find_key(state))


# --- what is in the build --------------------------------------------------------------------

func _describe() -> void:
	_report["version"] = AppInfo.version()
	_report["engine"] = Engine.get_version_info()["string"]
	_report["build"] = "editor" if OS.has_feature("editor") else "debug" if OS.is_debug_build() else "release"
	_report["driver"] = RenderingServer.get_current_rendering_driver_name()
	_report["gpu"] = RenderingServer.get_video_adapter_name()


func _check_package() -> void:
	_check(GameSession.level_ids().size() == WINS.size(), "there are %d levels" % GameSession.level_ids().size())
	for bus in AudioCues.BUSES:
		_check(AudioServer.get_bus_index(bus) >= 0, "there is no audio bus %s" % bus)
	for cue in AudioCues.TABLE:
		for path in AudioCues.files_of(cue):
			_check(ResourceLoader.exists(path), "%s is missing" % path)
	var credits := load(CreditsData.PATH) as CreditsData
	_check(credits != null and not credits.entries.is_empty(), "the credits are missing")
	# In the editor it is open, as it should be.
	_check(OS.has_feature("editor") or not DevGate.is_open(), "the debug keys work in this build")


func _check_round_trips() -> void:
	var store := SaveStore.new()
	var level_id := GameSession.level_ids()[0]
	var moves := moves_of(WINS[level_id]).slice(0, 3)
	_check(store.save(level_id, moves, moves.size()) == "", "a run can't be saved")
	var run := store.load_run(level_id)
	_check(run.problem == "" and run.moves.size() == moves.size(), "a saved run does not come back: %s" % run.problem)
	store.discard(level_id)
	var settings := AppSettings.new()
	settings.change("zoom_speed", 2.0)
	var path := DataFolder.path_of("selftest_settings.cfg")
	_check(settings.save_to(path) == OK and AppSettings.load_from(path).zoom_speed == 2.0, "the settings do not come back")


static func moves_of(text: String) -> Array[VaultMove]:
	var moves: Array[VaultMove] = []
	for word in text.split(" "):
		if word == "grab":
			moves.append(VaultMove.interact())
		elif word[0] in ["+", "-"]:
			moves.append(VaultMove.step(word))
		else:
			moves.append(VaultMove.rotate(word[0], int(word[1]), word[2] == "+"))
	return moves


# --- playing ------------------------------------------------------------------------------------

func _play_levels() -> void:
	var usual_pace := _app.game.vault_view.pace
	_app.game.vault_view.pace = PACE
	for level_id in WINS:
		var times := PackedFloat64Array()
		_app.play_level(level_id)
		await _reach(AppFlow.State.PLAYING)
		for move in moves_of(WINS[level_id]):
			_check(_app.game.session.play(move).ok, "%s: a move is refused" % level_id)
			while _app.game.busy:
				times.append(await FrameMeter.next_frame(get_tree()))
		_check(_app.game.session.view.state.status == VaultTypes.WON, "%s is not won" % level_id)
		await _reach(AppFlow.State.RESULT)
		if not _report.has("first_play_worst_frame_ms"):
			_report["first_play_worst_frame_ms"] = FrameMeter.slowest(times)
	_app.game.vault_view.pace = usual_pace


# --- measuring ------------------------------------------------------------------------------------

func _measure() -> void:
	_app.play_level(MEASURED_LEVEL)
	await _reach(AppFlow.State.PLAYING)
	get_window().size = WINDOW
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tiers := {}
	for tier in TIERS:
		_app.game.quality.set_tier(tier)
		_app.game.session.restart()
		await _sample(WARM_UP_SECONDS, false)
		var still := await _sample(STILL_SECONDS, false)
		var turning := await _sample(TURNING_SECONDS, true)
		tiers[tier] = {
			"average_ms": FrameMeter.mean(still),
			"worst_second_fps": FrameMeter.worst_second(turning),
			"worst_frame_ms": maxf(FrameMeter.slowest(still), FrameMeter.slowest(turning)),
			"video_memory_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		}
	_check(get_window().size == WINDOW, "measured at %s" % get_window().size)
	_report["tiers"] = tiers


## Turns the same layer back and forth, which keeps the guards walking too.
func _sample(seconds: float, turning: bool) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	var clockwise := true
	var until := Time.get_ticks_usec() + int(seconds * 1e6)
	while Time.get_ticks_usec() < until:
		if turning and not _app.game.busy:
			if _app.game.session.view.state.status != VaultTypes.IN_PROGRESS:
				# Building a level is not part of playing it.
				_app.game.session.restart()
				await get_tree().process_frame
				await get_tree().process_frame
			_app.game.session.play(VaultMove.rotate("y", 0, clockwise))
			clockwise = not clockwise
		times.append(await FrameMeter.next_frame(get_tree()))
	return times


func _finish() -> void:
	_report["checks"] = _checks
	_report["failures"] = _failures
	var path := DataFolder.path_of(REPORT)
	DataFolder.prepare(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_failures.append("can't write %s" % path)
	else:
		file.store_string(JSON.stringify(_report, "\t"))
		file.close()
	print("SELFTEST report: ", path)
	print("SELFTEST RESULT: %d checks, %d failures" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
