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
## What the renderer itself measured, in milliseconds per frame.
var _gpu := PackedFloat64Array()
var _cpu := PackedFloat64Array()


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
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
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
	_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
			+ RenderingServer.get_frame_setup_time_cpu())


func _report(what: String, frames: PackedFloat64Array) -> void:
	print("PERF %s: median GPU %.2f ms, CPU for rendering %.2f ms" % [what, _median(_gpu), _median(_cpu)])
	_gpu.clear()
	_cpu.clear()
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


static func _median(values: PackedFloat64Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	@warning_ignore("integer_division")
	return sorted[sorted.size() / 2]
