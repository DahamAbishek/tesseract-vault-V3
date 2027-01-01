extends Stage
## The GI lab: measures lighting candidates on the real vault and a leak rig.
## Needs a screen.
##
##   godot --path godot -s res://tests/run_gi.gd --fixed-fps 60 \
##       --resolution 1920x1080 -- --deterministic
##
## As a test it checks the chosen strategy against every threshold, and that
## the known-bad controls are caught. To only measure, name candidates, and
## what to measure (pictures and numbers from pictures, or cost, which must
## run alone):
##
##   ... -- --deterministic --survey=S2A_SDFGI,S3_VOXEL [--cost] [--sheets=<folder>]

## Frames until everything that builds up over time has settled. SDFGI says it
## converges in 30 at most by default settings; twice that.
const CONVERGE := 60
const STILL_FRAMES := 120
const ORBIT_STEPS := 90
const COST_FRAMES := 300
## Pictures are compared at a quarter of their size: fast, and it ignores
## single-pixel edge noise.
const HALVINGS := 2
## Flicker is judged by the pixels that change most, one in this many. An
## average over the whole vault hides a lamp that wobbles.
const WORST_SHARE := 250
## Every candidate's lamps are this much brighter on the leak rig, so that a
## small leak is not lost in rounding.
const LEAK_BOOST := 4.0
const CHOSEN := GiLab.Candidate.S1_LAMPS
const AXES: Array[String] = ["x", "y", "z"]

var _lab: GiLab


func label() -> String:
	return "GI"


func run() -> void:
	await open_game()
	_lab = (load("res://scenes/dev/gi_lab.tscn") as PackedScene).instantiate()
	root.add_child(_lab)
	main.vault_view.rooms_built.connect(func() -> void: _lab.dress(main.vault_view.rooms()))
	var survey := _argument("--survey=")
	if survey == "":
		await _test()
	else:
		for title in survey.split(","):
			await _survey(GiLab.Candidate[title])
	finish()


func _argument(prefix: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


# --- as a test ----------------------------------------------------------------------------

func _test() -> void:
	check(Determinism.is_on(), "run this with -- --deterministic")
	await _set_up(CHOSEN)
	var stale := await _stale(_all_turns())
	check(stale.max() <= GiThresholds.STALE, "%s leaves light behind: %.3f" % [_title(), stale.max()])
	var still := await _still()
	check(still <= GiThresholds.STILL, "%s is not steady: %.3f" % [_title(), still])
	var orbit := await _orbit()
	await _set_up(GiLab.Candidate.S0_FLAT)
	var flat_orbit := await _orbit()
	check(orbit <= GiThresholds.ORBIT_RATIO * flat_orbit, "%s shimmers: %.3f, flat %.3f" % [
			GiLab.Candidate.find_key(CHOSEN), orbit, flat_orbit])
	print("GI chosen %s: stale %.3f, still %.3f, orbit %.3f (flat %.3f)" % [
			GiLab.Candidate.find_key(CHOSEN), stale.max(), still, orbit, flat_orbit])

	# The same measurements must catch what is known to be wrong.
	await _set_up(GiLab.Candidate.BAD_WORLD_LAMPS)
	stale = await _stale(_few_turns())
	check(stale.max() > GiThresholds.STALE, "lamps left behind were not noticed: %.3f" % stale.max())
	print("GI control, lamps left behind: stale %.3f" % stale.max())
	await _set_up(GiLab.Candidate.BAD_WOBBLE)
	still = await _still()
	check(still > GiThresholds.STILL, "a 10%% wobble was not noticed: %.3f" % still)
	print("GI control, wobble: still %.3f" % still)

	await _test_shipped()
	var leak := await _leak(CHOSEN)
	check(leak <= GiThresholds.LEAK, "%s leaks: %.3f" % [GiLab.Candidate.find_key(CHOSEN), leak])
	var leaky := await _leak(GiLab.Candidate.BAD_LEAKY_LAMPS)
	check(leaky > GiThresholds.LEAK, "leaky lamps were not noticed: %.3f" % leaky)
	print("GI leak: chosen %.3f, control %.3f" % [leak, leaky])


## The lab's look is plainer than the game's. What ships must pass as well.
func _test_shipped() -> void:
	await _set_up(GiLab.Candidate.SHIPPED)
	var stale := await _stale(_few_turns())
	check(stale.max() <= GiThresholds.STALE, "High leaves light behind: %.3f" % stale.max())
	var still := await _still()
	check(still <= GiThresholds.STILL, "High is not steady: %.3f" % still)
	var leak := await _leak(GiLab.Candidate.SHIPPED)
	check(leak <= GiThresholds.LEAK, "High leaks: %.3f" % leak)
	print("GI as shipped at High: stale %.3f, still %.3f, leak %.3f" % [stale.max(), still, leak])


# --- as a survey --------------------------------------------------------------------------

func _survey(which: GiLab.Candidate) -> void:
	await _set_up(which)
	if "--cost" in OS.get_cmdline_user_args():
		await _report_cost()
		return
	var sheets := _argument("--sheets=")
	if sheets != "":
		await _sheet(sheets)
	var stale := await _stale(_all_turns())
	var still := await _still()
	var orbit := await _orbit()
	var leak := await _leak(which)
	print("GI %-18s stale max %.3f mean %.3f | still %.3f | orbit %.3f | leak %.3f" % [
			GiLab.Candidate.find_key(which), stale.max(), _mean(stale), still, orbit, leak])
	check(stale.size() == _all_turns().size(), "measured every turn")


func _report_cost() -> void:
	look_default()
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await frames(STILL_FRAMES)
	var still := PackedFloat64Array()
	for _i in COST_FRAMES:
		await process_frame
		still.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	var turning := PackedFloat64Array()
	var clockwise := true
	while turning.size() < COST_FRAMES:
		main.vault_view.rebuild(main.session.view)
		main.session.start_level(3)
		main.session.play(VaultMove.rotate("y", 0, clockwise))
		clockwise = not clockwise
		while main.busy and main.vault_view._turning:
			await process_frame
			turning.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		await _lab.after_turn()
		await until_idle()
	still.sort()
	turning.sort()
	@warning_ignore("integer_division")
	print("GI %-18s GPU median still %.2f ms, turning %.2f ms, slowest turning frame %.2f ms, video memory %.0f MB" % [
			_title(), still[still.size() / 2], turning[turning.size() / 2], turning[-1],
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	check(turning.size() >= COST_FRAMES, "enough frames")


## The default view, a low one and a close one, side by side.
func _sheet(folder: String) -> void:
	var sheet := Image.create(SIZE.x, SIZE.y / 3, false, Image.FORMAT_RGB8)
	var poses: Array[Vector3] = [Vector3(45.0, 35.264, 0.0), Vector3(0.0, 20.0, 0.0), Vector3(60.0, 30.0, 18.0)]
	for i in poses.size():
		look(poses[i].x, poses[i].y, poses[i].z)
		await frames(CONVERGE)
		var view := await picture()
		view.resize(SIZE.x / 3, SIZE.y / 3, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(view, Rect2i(Vector2i.ZERO, view.get_size()), Vector2i(i * SIZE.x / 3, 0))
	DirAccess.make_dir_recursive_absolute(folder)
	sheet.save_jpg(folder.path_join(_title().to_lower() + ".jpg"), 0.9)


# --- the measurements ---------------------------------------------------------------------

## Plays each turn, then builds the same vault from nothing. How different do
## the two look, over the layer that turned? 0 to 255.
func _stale(turns: Array[VaultMove]) -> Array[float]:
	var differences: Array[float] = []
	look_default()
	for turn in turns:
		main.session.start_level(3)
		await frames(CONVERGE)
		main.session.play(turn)
		while main.vault_view._turning:
			await process_frame
		await _lab.after_turn()
		await until_idle()
		_hide_what_moves()
		await frames(CONVERGE)
		var turned := await _luminance()
		main.vault_view.rebuild(main.session.view)
		_hide_what_moves()
		await frames(CONVERGE)
		# A fresh start for anything that remembers earlier frames.
		await _forget()
		var fresh := await _luminance()
		differences.append(_difference(turned, fresh, _layer_areas(turn)))
	return differences


## SDFGI only forgets when it is switched off.
func _forget() -> void:
	if main.lighting.environment.sdfgi_enabled:
		main.lighting.environment.sdfgi_enabled = false
		await frames(2)
		main.lighting.environment.sdfgi_enabled = true
		await frames(CONVERGE)


## Change from one frame to the next with nothing moving, where it changes most.
func _still() -> float:
	main.session.start_level(3)
	look_default()
	_hide_what_moves()
	await frames(CONVERGE * 2)
	return await _frame_to_frame(STILL_FRAMES, func(_step: int) -> void: pass, true)


func _orbit() -> float:
	main.session.start_level(3)
	_hide_what_moves()
	look_default()
	await frames(CONVERGE)
	return await _frame_to_frame(ORBIT_STEPS, func(step: int) -> void: look(DEFAULT_YAW + step, DEFAULT_PITCH))


func _frame_to_frame(count: int, move: Callable, worst_pixels: bool = false) -> float:
	var total := 0.0
	var before := await _luminance()
	for step in count:
		move.call(step + 1)
		await process_frame
		var now := await _luminance()
		total += _worst_difference(before, now) if worst_pixels else _difference(before, now, [_vault_area()])
		before = now
	return total / count


## How much brighter the dark room's floor gets when its neighbours' lamps go
## on: the worse of the one next door and the nearest on the same layer.
func _leak(which: GiLab.Candidate) -> float:
	main.visible = false
	main.vault_view.visible = false
	var lab := GiLab.new()
	root.add_child(lab)
	var rooms := lab.build_leak_rig()
	main.lighting.apply(GiLab.look_of(which))
	var look_now := main.lighting.preset
	for room: RoomView in rooms.values():
		room.set_lamp(look_now.lamps, look_now.lamp_energy, look_now.tube_energy)
	lab.set_up(which, main.lighting, rooms, lab)
	for room: RoomView in rooms.values():
		for light in room.find_children("*", "Light3D", true, false):
			(light as Light3D).light_energy *= LEAK_BOOST
	look(DEFAULT_YAW, 60.0, 20.0)
	var worst := 0.0
	if look_now.lamps:
		rooms[GiLab.DARK].lamp.visible = false
		for cell: Vector3i in [GiLab.NEXT_DOOR, GiLab.SAME_LAYER]:
			var levels: Array[float] = []
			for on: bool in [true, false]:
				rooms[GiLab.NEXT_DOOR].lamp.visible = on and cell == GiLab.NEXT_DOOR
				rooms[GiLab.SAME_LAYER].lamp.visible = on and cell == GiLab.SAME_LAYER
				await frames(CONVERGE)
				levels.append(_mean_of(await _luminance(), _dark_floor()))
			worst = maxf(worst, absf(levels[0] - levels[1]))
	lab.queue_free()
	main.visible = true
	main.vault_view.visible = true
	await frames(2)
	return worst


func _set_up(which: GiLab.Candidate) -> void:
	_lab.queue_free()
	_lab = (load("res://scenes/dev/gi_lab.tscn") as PackedScene).instantiate()
	root.add_child(_lab)
	for effect: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "sdfgi_enabled"]:
		main.lighting.environment.set(effect, false)
	main.session.start_level(3)
	_lab.set_up(which, main.lighting, main.vault_view.rooms(), main.vault_view)
	await frames(CONVERGE)


func _title() -> String:
	return GiLab.Candidate.find_key(_lab.candidate)


## People breathe, which has nothing to do with light.
func _hide_what_moves() -> void:
	for figure: FigureView in main.vault_view._guards + [main.vault_view._player]:
		figure.visible = false


func _all_turns() -> Array[VaultMove]:
	var turns: Array[VaultMove] = []
	for axis in AXES:
		for layer in VaultTypes.GRID_SIZE:
			for clockwise: bool in [true, false]:
				turns.append(VaultMove.rotate(axis, layer, clockwise))
	return turns


## One turn about each axis is enough to notice a known-bad control.
func _few_turns() -> Array[VaultMove]:
	return [VaultMove.rotate("x", 2, true), VaultMove.rotate("y", 2, false), VaultMove.rotate("z", 2, true)]


# --- pictures as numbers ------------------------------------------------------------------

func _small_size() -> Vector2i:
	return SIZE / (1 << HALVINGS)


## Brightness of every pixel as it is shown, 0 to 255.
func _luminance() -> PackedFloat32Array:
	var image := await picture()
	for _i in HALVINGS:
		image.shrink_x2()
	var bytes := image.get_data()
	var values := PackedFloat32Array()
	values.resize(bytes.size() / 3)
	for i in values.size():
		values[i] = 0.2126 * bytes[i * 3] + 0.7152 * bytes[i * 3 + 1] + 0.0722 * bytes[i * 3 + 2]
	return values


func _difference(a: PackedFloat32Array, b: PackedFloat32Array, areas: Array[Rect2i]) -> float:
	var width := _small_size().x
	var total := 0.0
	var count := 0
	for area in areas:
		for y in range(area.position.y, area.end.y):
			for i in range(y * width + area.position.x, y * width + area.end.x):
				total += absf(a[i] - b[i])
			count += area.size.x
	return total / maxi(count, 1)


## Mean change of the pixels that changed most.
func _worst_difference(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	if a == b:
		return 0.0
	var changes := PackedFloat32Array()
	changes.resize(a.size())
	for i in a.size():
		changes[i] = absf(a[i] - b[i])
	changes.sort()
	@warning_ignore("integer_division")
	var worst := changes.slice(changes.size() - changes.size() / WORST_SHARE)
	var total := 0.0
	for change in worst:
		total += change
	return total / worst.size()


func _mean_of(values: PackedFloat32Array, area: Rect2i) -> float:
	var nothing := PackedFloat32Array()
	nothing.resize(values.size())
	return _difference(values, nothing, [area])


func _mean(values: Array[float]) -> float:
	return values.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / values.size()


func _area_around(points: Array[Vector3]) -> Rect2i:
	var area := Rect2(on_picture(main.camera, points[0]), Vector2.ZERO)
	for point in points:
		area = area.expand(on_picture(main.camera, point))
	var scale := 1.0 / (1 << HALVINGS)
	return Rect2i(Rect2(area.position * scale, area.size * scale)).intersection(Rect2i(Vector2i.ZERO, _small_size()))


func _corners(centre: Vector3, half: Vector3) -> Array[Vector3]:
	var corners: Array[Vector3] = []
	for i in 8:
		corners.append(centre + half * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))
	return corners


## One area per room of the layer that turned.
func _layer_areas(turn: VaultMove) -> Array[Rect2i]:
	var areas: Array[Rect2i] = []
	for cell in main.vault_view.rooms():
		if VaultMatrix.in_layer(cell, turn.axis, turn.layer_index):
			areas.append(_area_around(_corners(Layout.cell_to_world(cell), Vector3.ONE * Layout.ROOM_SIZE / 2.0)))
	return areas


func _vault_area() -> Rect2i:
	return _area_around(_corners(Vector3.ZERO, Vector3.ONE * (Layout.ROOM_PITCH + Layout.ROOM_SIZE / 2.0)))


func _dark_floor() -> Rect2i:
	var centre := Layout.cell_to_world(GiLab.DARK) + Vector3.DOWN * Layout.FLOOR_OFFSET
	return _area_around(_corners(centre, Vector3(1.2, 0.0, 1.2)))
