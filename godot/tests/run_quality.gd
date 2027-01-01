extends "res://tests/capture_phase3.gd"
## The quality tiers. Needs a screen. Two runs, because pictures need a fixed
## step in time and speed needs the real one:
##
##   godot --path godot -s res://tests/run_quality.gd --fixed-fps 60 \
##       --resolution 1920x1080 -- --deterministic
##   godot --path godot -s res://tests/run_quality.gd -- --budget
##
## The first checks that every tier applies cleanly and really switches on what
## it should, and that Flat still is Phase 2's look. The second measures the
## budget on level 4. Run that one alone, with the laptop plugged in.

const BEFORE := "res://docs/screens/p3/before/"
## Mean difference from the "before" set, 0..255.
const FLAT_LIMIT := 2.0
const ROOMS := 27
const WORLD := Rect2i(480, 0, 960, 930)

## What must be active, read back from the engine and not from the preset.
const EXPECTED: Dictionary[String, Dictionary] = {
	"flat": {"msaa": Viewport.MSAA_4X, "scale": 1.0, "glow": false, "grade": false, "key shadows": true,
			"lamps": 0, "dust": 0, "grain": false, "vignette": false, "haze": false, "volumetric": false, "halos": false},
	"low": {"msaa": Viewport.MSAA_2X, "scale": 1.0, "glow": false, "grade": true, "key shadows": false,
			"lamps": ROOMS, "dust": 0, "grain": false, "vignette": true, "haze": true, "volumetric": false, "halos": true},
	"medium": {"msaa": Viewport.MSAA_4X, "scale": 1.0, "glow": true, "grade": true, "key shadows": true,
			"lamps": ROOMS, "dust": 0, "grain": false, "vignette": true, "haze": true, "volumetric": false, "halos": true},
	"high": {"msaa": Viewport.MSAA_4X, "scale": 1.0, "glow": true, "grade": true, "key shadows": true,
			"lamps": ROOMS, "dust": ROOMS, "grain": true, "vignette": true, "haze": true, "volumetric": false, "halos": true},
	"cinematic": {"msaa": Viewport.MSAA_8X, "scale": 1.5, "glow": true, "grade": true, "key shadows": true,
			"lamps": ROOMS, "dust": ROOMS, "grain": true, "vignette": true, "haze": true, "volumetric": false, "halos": true},
}

## tier: [average ms standing still, fps in the worst second of turning, worst frame in ms, video memory in MB].
const BUDGET: Dictionary[String, Array] = {
	"low": [3.5, 120.0, 20.0, 2048.0],
	"medium": [6.0, 90.0, 25.0, 2048.0],
	"high": [10.0, 60.0, 30.0, 3072.0],
}
const TOLERANCE := 0.15
const ROUNDS := 3
const WARM_UP_SECONDS := 3.0
const STILL_SECONDS := 3.0
## The same turns as run_perf.gd.
const TURNS := 14
const BYTES_PER_MB := 1048576.0

var _log := LogWatch.new()
var _worst_flat := 0.0


func label() -> String:
	return "QUALITY"


func run() -> void:
	OS.add_logger(_log)
	await open_game()
	if "--budget" in OS.get_cmdline_user_args():
		await _first_seconds()
		await _check_budget()
	else:
		check(Determinism.is_on(), "run this with -- --deterministic")
		await _check_tiers()
		await _check_flat()
	OS.remove_logger(_log)
	finish()


# --- the settings ---------------------------------------------------------------------------

func _check_tiers() -> void:
	var tiers := QualityManager.tier_names()
	check(tiers == (["low", "medium", "high", "cinematic"] as Array[String]), "the tiers are %s" % [tiers])
	check(main.quality.tier == "high", "the game starts at %s" % main.quality.tier)
	# Flat last and twice: a tier must leave nothing behind for the next one.
	for tier: String in ["flat"] + tiers + ["low", "flat"]:
		main.quality.set_tier(tier)
		await frames(SETTLE_FRAMES)
		_check_settings(tier)
	# Haze is for pictures: Cinematic, and only when asked for.
	main.quality.haze = true
	for tier: String in tiers:
		main.quality.set_tier(tier)
		check(main.lighting.environment.volumetric_fog_enabled == (tier == "cinematic"), "picture haze in %s" % tier)
	main.quality.haze = false
	# Also after the rooms are built anew and after a turn.
	main.quality.set_tier("high")
	main.session.start_level(3)
	main.session.play(VaultMove.rotate("y", 2, false))
	await until_idle()
	_check_settings("high")
	main.quality.toggle_effect("glow")
	check(not main.lighting.environment.glow_enabled, "the glow key does not switch glow off")
	main.quality.toggle_effect("glow")
	_check_settings("high")
	_check_log("switching tiers")


func _check_settings(tier: String) -> void:
	check(main.quality.tier == tier, "asked for %s, got %s" % [tier, main.quality.tier])
	var found := _active()
	for setting: String in EXPECTED[tier]:
		check(found[setting] == EXPECTED[tier][setting], "%s: %s is %s, not %s" % [
				tier, setting, found[setting], EXPECTED[tier][setting]])


func _active() -> Dictionary[String, Variant]:
	var world := main.lighting.environment
	var rooms := main.vault_view.rooms().values()
	var film := main.lighting._film
	return {
		"msaa": root.msaa_3d,
		"scale": root.scaling_3d_scale,
		"glow": world.glow_enabled,
		"grade": world.adjustment_enabled and world.adjustment_color_correction != null,
		"key shadows": main.lighting.key.shadow_enabled,
		"lamps": rooms.filter(func(room: RoomView) -> bool: return room.lamp != null).size(),
		"dust": rooms.filter(func(room: RoomView) -> bool:
			return not room.find_children("*", "RoomDust", true, false).is_empty() \
					or room.get_children().any(func(child: Node) -> bool: return child is RoomDust and child.visible)).size(),
		"grain": film.visible and film._material.get_shader_parameter("grain") > 0.0,
		"vignette": film.visible and film._material.get_shader_parameter("vignette") > 0.0,
		"haze": KitMaterials.trim().get_shader_parameter("haze") > 0.0,
		"volumetric": world.volumetric_fog_enabled,
		"halos": main.vault_view.people().all(func(person: FigureView) -> bool: return person.halo.visible),
	}


func _check_log(during: String) -> void:
	var problems := _log.take()
	check(problems.is_empty(), "%s logged %d problems, first: %s" % [during, problems.size(), problems.slice(0, 1)])


# --- Flat is Phase 2's look ------------------------------------------------------------------

## Plays the review set again and compares instead of saving.
func _check_flat() -> void:
	main.quality.set_tier(LookPresets.FLAT)
	await _level_4()
	await _level_1()
	print("QUALITY flat against the before set: mean difference at worst %.3f of 255" % _worst_flat)
	_check_log("playing at Flat")


func _shoot(shot: String, settle: int = SETTLE_FRAMES) -> void:
	await frames(settle)
	var before := Image.load_from_file(ProjectSettings.globalize_path(BEFORE + shot + ".webp"))
	before.convert(Image.FORMAT_RGB8)
	var mean: float = compare(_world_only(before), _world_only(await picture()))["mean"]
	_worst_flat = maxf(_worst_flat, mean)
	check(mean < FLAT_LIMIT, "flat: %s is off by %.3f" % [shot, mean])


## Without the HUD, which Phase 4 rebuilt: the part that neither the old panels
## nor the new rails nor the message at the bottom cover.
static func _world_only(image: Image) -> Image:
	return image.get_region(WORLD)


# --- the budget -------------------------------------------------------------------------------

## Only reported: what a player meets before anything has been drawn once.
func _first_seconds() -> void:
	var opening := await _sample(WARM_UP_SECONDS)
	var worst := 0.0
	for game: String in ["suspicious guard calms down", "loss: seen by a guard", "full win, then a move after the end"]:
		var playing := [true]
		var play := func() -> void:
			await play_golden(1, game)
			playing[0] = false
		play.call()
		while playing[0]:
			worst = maxf(worst, await _frame())
	print("QUALITY first %.0f s: worst frame %.1f ms; first suspicion, alarm, arrest and win: worst frame %.1f ms" % [
			WARM_UP_SECONDS, _slowest(opening), worst])


func _check_budget() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var rounds: Dictionary[String, Array] = {}
	# Tiers take turns, so that a slow moment does not hit one tier three times.
	for _round in ROUNDS:
		for tier in BUDGET:
			if not rounds.has(tier):
				rounds[tier] = []
			rounds[tier].append(await _measure_tier(tier))
	for tier in BUDGET:
		_judge(tier, rounds[tier])
	_check_log("measuring")


## Average still, worst second turning, worst frame, memory, GPU time still.
func _measure_tier(tier: String) -> Array[float]:
	main.quality.set_tier(tier)
	main.session.start_level(3)
	look_default()
	await _sample(WARM_UP_SECONDS)
	var gpu := PackedFloat64Array()
	var still := await _sample(STILL_SECONDS, gpu)
	gpu.sort()
	var turning := await _sample_turns()
	@warning_ignore("integer_division")
	return [_mean(still), _worst_second(turning), maxf(_slowest(still), _slowest(turning)),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / BYTES_PER_MB, gpu[gpu.size() / 2]]


func _judge(tier: String, rounds: Array) -> void:
	var middle: Array[float] = []
	for i in rounds[0].size():
		var values := rounds.map(func(one: Array) -> float: return one[i])
		values.sort()
		@warning_ignore("integer_division")
		middle.append(values[ROUNDS / 2])
	var limit := BUDGET[tier]
	print("QUALITY %-7s average %.2f ms (limit %.1f), worst second %.0f fps (%.0f), worst frame %.1f ms (%.0f), memory %.0f MB, GPU %.2f ms" % [
			tier, middle[0], limit[0], middle[1], limit[1], middle[2], limit[2], middle[3], middle[4]])
	check(middle[0] <= limit[0] * (1.0 + TOLERANCE), "%s: average %.2f ms" % [tier, middle[0]])
	check(middle[1] >= limit[1] * (1.0 - TOLERANCE), "%s: worst second %.0f fps" % [tier, middle[1]])
	check(middle[2] <= limit[2] * (1.0 + TOLERANCE), "%s: worst frame %.1f ms" % [tier, middle[2]])
	check(middle[3] <= limit[3], "%s: %.0f MB of video memory" % [tier, middle[3]])


func _sample_turns() -> PackedFloat64Array:
	var times := PackedFloat64Array()
	for turn in TURNS:
		if main.session.view.state.status != VaultTypes.IN_PROGRESS:
			main.session.restart()
			await frames(2)
		main.session.play(VaultMove.rotate("y", 0, turn % 2 == 0))
		while main.busy:
			times.append(await _frame())
	return times


func _sample(seconds: float, gpu: PackedFloat64Array = PackedFloat64Array()) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	var until := Time.get_ticks_usec() + int(seconds * 1e6)
	while Time.get_ticks_usec() < until:
		times.append(await _frame())
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	return times


## Milliseconds until the next frame, by the wall clock.
func _frame() -> float:
	var began := Time.get_ticks_usec()
	await process_frame
	return (Time.get_ticks_usec() - began) / 1000.0


static func _slowest(times: PackedFloat64Array) -> float:
	var sorted := times.duplicate()
	sorted.sort()
	return sorted[-1]


static func _mean(times: PackedFloat64Array) -> float:
	var total := 0.0
	for ms in times:
		total += ms
	return total / times.size()


## Fewest frames inside any one-second window.
static func _worst_second(times: PackedFloat64Array) -> float:
	var worst := times.size()
	var start := 0
	var window := 0.0
	for end in times.size():
		window += times[end]
		while window >= 1000.0:
			worst = mini(worst, end - start + 1)
			window -= times[start]
			start += 1
	return worst
