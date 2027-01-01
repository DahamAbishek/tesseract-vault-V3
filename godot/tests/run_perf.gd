extends "res://tests/test_runner.gd"
## Measures the budget in the Phase 2 prompt (P8) on level 4 at 1920x1080 with
## vsync off. Needs a screen, so no --headless:
##
##   godot --path godot -s res://tests/run_perf.gd
##
## It only reports. Whether a number is good enough is for the report to say.

const SIZE := Vector2i(1920, 1080)
const LEVEL := 3
const WARM_UP_SECONDS := 3.0
const STILL_SECONDS := 6.0
const TURNS := 14
const BYTES_PER_MB := 1048576.0

var _main: Main
var _done := false


func label() -> String:
	return "PERF"


func still_running() -> bool:
	return not _done


func run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	root.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_main.session.start_level(LEVEL)
	await create_timer(WARM_UP_SECONDS).timeout

	_report("still", await _sample_still())
	_report("turning", await _sample_turns())
	print("PERF draw calls: %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("PERF video memory: %.0f MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / BYTES_PER_MB))
	check(root.size == SIZE, "measured at %s, not %s" % [root.size, SIZE])
	_done = true


func _sample_still() -> PackedFloat64Array:
	var frames := PackedFloat64Array()
	var until := Time.get_ticks_usec() + int(STILL_SECONDS * 1e6)
	while Time.get_ticks_usec() < until:
		await _sample_frame(frames)
	return frames


## Turns the same layer back and forth, which keeps the guards walking too.
## Losing starts the level over, outside the measured frames.
func _sample_turns() -> PackedFloat64Array:
	var frames := PackedFloat64Array()
	for turn in TURNS:
		if _main.session.view.state.status != VaultTypes.IN_PROGRESS:
			_main.session.restart()
			await process_frame
			await process_frame
		_main.session.play(VaultMove.rotate("y", 0, turn % 2 == 0))
		while _main.busy:
			await _sample_frame(frames)
	return frames


## Milliseconds from one frame to the next, by the wall clock.
func _sample_frame(frames: PackedFloat64Array) -> void:
	var began := Time.get_ticks_usec()
	await process_frame
	frames.append((Time.get_ticks_usec() - began) / 1000.0)


func _report(what: String, frames: PackedFloat64Array) -> void:
	var total := 0.0
	for ms in frames:
		total += ms
	var sorted := frames.duplicate()
	sorted.sort()
	check(frames.size() > 0, "%s: no frames" % what)
	print("PERF %s: average %.2f ms, worst frame %.1f ms, 99%% under %.2f ms, worst second %d fps" % [
		what, total / frames.size(), sorted[-1], sorted[int(sorted.size() * 0.99)], _worst_second(frames)])


## Fewest frames inside any one-second window.
func _worst_second(frames: PackedFloat64Array) -> int:
	var worst := frames.size()
	var start := 0
	var window := 0.0
	for end in frames.size():
		window += frames[end]
		while window >= 1000.0:
			worst = mini(worst, end - start + 1)
			window -= frames[start]
			start += 1
	return worst
