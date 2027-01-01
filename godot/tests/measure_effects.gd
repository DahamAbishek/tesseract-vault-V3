extends Stage
## What each effect costs and does: every effect of a tier switched off on its
## own, with the GPU time it saves. Saves an on/off sheet per effect if a
## folder is given. A tool, not a test. Run it alone.
##
##   godot --path godot -s res://tests/measure_effects.gd --fixed-fps 60 \
##       --resolution 1920x1080 -- --deterministic [<folder>]

const SAMPLES := 300
const ROUNDS := 3
const CLOSE := Vector3(60.0, 30.0, 18.0)


func label() -> String:
	return "EFFECTS"


func run() -> void:
	var folder := ""
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--"):
			folder = argument
	await open_game()
	main.session.start_level(3)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var full := main.lighting.preset
	for effect: String in LookPreset.EFFECTS:
		var costs := PackedFloat64Array()
		for _round in ROUNDS:
			main.lighting.apply(full)
			var on := await _gpu()
			main.lighting.apply(full.without(effect))
			costs.append(on - await _gpu())
		costs.sort()
		print("EFFECTS %-22s %+.2f ms" % [effect, costs[ROUNDS / 2]])
		check(costs.size() == ROUNDS, effect)
		if folder != "":
			await _sheet(folder, effect, full)
	main.lighting.apply(full)
	print("EFFECTS all together: %.2f ms" % await _gpu())
	finish()


func _gpu() -> float:
	await frames(SETTLE_FRAMES)
	var samples := PackedFloat64Array()
	for _i in SAMPLES:
		await process_frame
		samples.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	samples.sort()
	@warning_ignore("integer_division")
	return samples[samples.size() / 2]


## Top row on, bottom row off; default view and close view.
func _sheet(folder: String, effect: String, full: LookPreset) -> void:
	var half := SIZE / 2
	var sheet := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for row in 2:
		main.lighting.apply(full if row == 0 else full.without(effect))
		for column in 2:
			if column == 0:
				look_default()
			else:
				look(CLOSE.x, CLOSE.y, CLOSE.z)
			await frames(SETTLE_FRAMES)
			var view := await picture()
			view.resize(half.x, half.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(view, Rect2i(Vector2i.ZERO, half), Vector2i(column * half.x, row * half.y))
	look_default()
	DirAccess.make_dir_recursive_absolute(folder)
	sheet.save_jpg(folder.path_join(effect.replace(" ", "_") + ".jpg"), 0.88)
