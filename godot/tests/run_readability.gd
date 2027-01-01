extends Stage
## The readability gate: after lighting and grading, can everything that
## matters still be told apart? Needs a screen.
##
##   godot --path godot -s res://tests/run_readability.gd --fixed-fps 60 \
##       --resolution 1920x1080 -- --deterministic [--tiers=high,low]
##
## Flat (Phase 2's look) is measured in the same run and is the yardstick.

const LEVELS: Array[int] = [0, 3]
const POSES: Array[Vector2] = [Vector2(45.0, 35.264), Vector2(0.0, 20.0), Vector2(90.0, 20.0), Vector2(180.0, 20.0), Vector2(270.0, 20.0)]
const STATES: Array[String] = [VaultTypes.UNAWARE, VaultTypes.SUSPICIOUS, VaultTypes.ALERTED]
## WCAG's limit for graphics.
const CONTRAST := 3.0
const SHARE_OF_FLAT := 0.9
## Colour difference (CIE76) a loud beam and a quiet beam must make.
const LOUD_BEAM := 10.0
const QUIET_BEAM := 2.5
## Fewer visible pixels than this means it is hidden behind something, or off screen.
const ENOUGH_PIXELS := 40
const ICON_SIZE := 0.45
const EYES: Dictionary[String, Array] = {
	"normal": [], "protanopia": Readability.PROTANOPIA, "deuteranopia": Readability.DEUTERANOPIA}

## name -> every value measured, per tier.
var _numbers: Dictionary[String, PackedFloat64Array] = {}


func label() -> String:
	return "READABILITY"


func run() -> void:
	check(Determinism.is_on(), "run this with -- --deterministic")
	await open_game()
	main._hud.visible = false
	var flat := await _measure(LookPresets.by_name(LookPresets.FLAT))
	_report("flat", flat)
	for tier in _tiers():
		var numbers := await _measure(LookPresets.by_name(tier))
		_report(tier, numbers)
		for problem in _problems(numbers, flat):
			check(false, "%s: %s" % [tier, problem])
		checks += _how_many(numbers)
	var bad := await _measure(_bad_grade(), true)
	_report("bad grade", bad)
	var caught := _problems(bad, flat)
	for part: String in ["colours of", "icon"]:
		check(caught.any(func(problem: String) -> bool: return problem.contains(part)), "the bad grade passed the check on '%s'" % part)
	print("READABILITY the bad grade fails %d checks, such as: %s" % [caught.size(), caught.slice(0, 3)])
	finish()


func _tiers() -> Array[String]:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--tiers="):
			var tiers: Array[String] = []
			tiers.assign(argument.trim_prefix("--tiers=").split(","))
			return tiers
	return QualityManager.tier_names()


func _bad_grade() -> LookPreset:
	var look := LookPresets.by_name(QualityManager.DEFAULT)
	look.grade = false
	return look


# --- measuring ----------------------------------------------------------------------------

func _measure(look: LookPreset, ruin_it: bool = false) -> Dictionary[String, PackedFloat64Array]:
	_numbers = {}
	main.lighting.apply(look)
	var world := main.lighting.environment
	if ruin_it:
		world.adjustment_enabled = true
		world.adjustment_saturation = 0.0
		world.fog_enabled = true
		world.fog_density = 0.05
	for level in LEVELS:
		main.session.start_level(level)
		for pose in POSES:
			look(pose.x, pose.y)
			await _measure_pose()
	world.fog_enabled = false
	world.adjustment_saturation = 1.0
	var numbers := _numbers
	return numbers


func _note(what: String, value: float) -> void:
	if not _numbers.has(what):
		_numbers[what] = PackedFloat64Array()
	_numbers[what].append(value)


## Time stands still, or people would breathe between two pictures.
func _measure_pose() -> void:
	Engine.time_scale = 0.0
	var view := main.vault_view
	var people := view.people()
	var things: Dictionary[String, Node3D] = {"gold": view._gold, "key": view._key, "exit": view._exit}
	var shown: Dictionary[String, bool] = {}
	for thing in things:
		shown[thing] = things[thing].visible
		things[thing].visible = false
	view._exit_floor.visible = false
	for person in people:
		person.visible = false
	_show_beams(false)
	var empty := await _shot()

	for person in people:
		person.visible = true
		person._icon.visible = false
		person._backing.visible = false
		person.model.visible = false
	# Halos are background too, so they are in both pictures.
	empty = await _shot()
	for person in people:
		person.model.visible = true
	var bodies := await _shot()
	for i in people.size():
		var body := Readability.patch(bodies, empty, _window(people[i].global_position, Vector3(0.5, Layout.FIGURE_HEIGHT, 0.5)))
		if body.pixels >= ENOUGH_PIXELS:
			_note("player" if i == 0 else "guard", body.best_contrast())
			if body.best_contrast() < CONTRAST and OS.is_stdout_verbose():
				print("LOW person %d at yaw %d: %.2f, light %.3f dark %.3f on %.3f, %d pixels" % [i, rad_to_deg(main.orbit.yaw),
						body.best_contrast(), body.light, body.dark, Readability.luminance(body.background), body.pixels])

	# The dark plate behind an icon is its background, not part of it.
	for person in people:
		person._backing.visible = true
	await _measure_icons(people, await _shot())

	for person in people:
		person.visible = false
	empty = await _shot()
	for thing in things:
		if not shown[thing]:
			continue
		things[thing].visible = true
		# Not its label: that is text, and always on top.
		for child in things[thing].get_children():
			if child is Label3D:
				(child as Label3D).visible = false
		if thing != "exit":
			# Its halo is background.
			(things[thing].get_child(0) as Node3D).visible = false
			empty = await _shot()
			(things[thing].get_child(0) as Node3D).visible = true
		var size := Vector3(1.4, 1.6, 1.4) if thing != "exit" else Vector3(4.2, 4.2, 4.2)
		var at := things[thing].global_position - (Vector3.UP * size.y / 2.0 if thing == "exit" else Vector3.ZERO)
		var patch := Readability.patch(await _shot(), empty, _window(at, size))
		if patch.pixels >= ENOUGH_PIXELS:
			_note(thing, patch.contrast())
		for child in things[thing].get_children():
			if child is Label3D:
				(child as Label3D).visible = true
		things[thing].visible = false
		empty = await _shot()

	await _measure_beams(empty)
	await _measure_faces()

	for thing in things:
		things[thing].visible = shown[thing]
	view._exit_floor.visible = true
	for person in people:
		person.visible = true
		person._icon.visible = true
	Engine.time_scale = 1.0


func _measure_icons(people: Array[FigureView], without: Image) -> void:
	var colors: Dictionary[String, Vector3] = {}
	for state in STATES:
		for i in range(1, people.size()):
			people[i]._icon.visible = true
			people[i].show_detection(state, false)
		var pictures := await _shot()
		var total := Vector3.ZERO
		var seen := 0
		for i in range(1, people.size()):
			var at := people[i].global_position + Vector3.UP * (Layout.ICON_HEIGHT - ICON_SIZE)
			var icon := Readability.patch(pictures, without, _window(at, Vector3.ONE * ICON_SIZE * 2.0))
			if icon.pixels >= ENOUGH_PIXELS:
				_note("icon %s" % state, icon.contrast())
				total += icon.color
				seen += 1
		colors[state] = total / maxi(seen, 1)
		for i in range(1, people.size()):
			people[i]._icon.visible = false
	for eyes: String in EYES:
		for pair: Array in [[0, 1], [0, 2], [1, 2]]:
			var matrix: Array[Vector3] = []
			matrix.assign(EYES[eyes])
			_note("colours of %s and %s, %s" % [STATES[pair[0]], STATES[pair[1]], eyes], Readability.delta_e(
					Readability.seen_with(colors[STATES[pair[0]]], matrix), Readability.seen_with(colors[STATES[pair[1]]], matrix)))
	for i in range(1, people.size()):
		people[i].show_detection(main.session.view.state.guards[i - 1].detection, false)


func _show_beams(shown: bool) -> void:
	for cone in main.vault_view._cones:
		cone.wanted = shown
		cone.finish_fade()


func _measure_beams(empty: Image) -> void:
	_show_beams(true)
	for state in STATES:
		for cone in main.vault_view._cones:
			cone.set_instance_shader_parameter("beam", Color(Palette.STATE[state], VisionCone.STRENGTH[state]))
		_note("beam %s" % state, Readability.mean_delta_e(_small(await _shot()), _small(empty)))
	main.vault_view._refresh_cones()
	_show_beams(false)


## The same faces drawn as wall, as closed door and as open doorway, near ones
## and far ones apart. How different do the three pictures look?
func _measure_faces() -> void:
	var toward := main.camera.global_position.normalized()
	for near: bool in [false, true]:
		var faces: Array[Array] = []
		for room: RoomView in main.vault_view.rooms().values():
			for face in room._faces:
				var outward := room.basis * Vector3(VaultTypes.DIRECTION_VECTOR[face])
				# Floors and ceilings show gratings, which are another matter.
				if absf(outward.y) < 0.5 and absf(outward.dot(toward)) > 0.3 and (outward.dot(toward) > 0.0) == near:
					faces.append([room, face, room._faces[face].mesh, room._leaf_amounts[face]])
		var looks: Array[Image] = []
		for look_index in 3:
			for entry in faces:
				var room: RoomView = entry[0]
				room._faces[entry[1]].mesh = KitMeshes.wall(room.pattern) if look_index == 0 else KitMeshes.door_frame(room.pattern)
				room.set_leaf(entry[1], 1.0 if look_index == 1 else 0.0)
			looks.append(_small(await _shot()))
		for entry in faces:
			(entry[0] as RoomView)._faces[entry[1]].mesh = entry[2]
			(entry[0] as RoomView).set_leaf(entry[1], entry[3])
		var side := "near" if near else "far"
		_note("%s wall and closed door" % side, Readability.mean_delta_e(looks[0], looks[1]))
		_note("%s wall and open doorway" % side, Readability.mean_delta_e(looks[0], looks[2]))
		_note("%s closed door and open doorway" % side, Readability.mean_delta_e(looks[1], looks[2]))


func _shot() -> Image:
	# New nodes and instance colours need a frame to arrive.
	await frames(3)
	return await picture()


func _small(image: Image) -> Image:
	var small := image.duplicate() as Image
	small.shrink_x2()
	small.shrink_x2()
	return small


## Where a box standing on `base` lands in the picture.
func _window(base: Vector3, size: Vector3) -> Rect2i:
	var area := Rect2(on_picture(main.camera, base), Vector2.ZERO)
	for i in 8:
		area = area.expand(on_picture(main.camera, base + size * Vector3(
				0.5 if i & 1 else -0.5, 1.0 if i & 2 else 0.0, 0.5 if i & 4 else -0.5)))
	return Rect2i(area)


# --- judging ------------------------------------------------------------------------------

func _problems(numbers: Dictionary[String, PackedFloat64Array], flat: Dictionary[String, PackedFloat64Array]) -> Array[String]:
	var problems: Array[String] = []
	for what in numbers:
		var worst := _lowest(numbers[what])
		var mean := _mean(numbers[what])
		var usual := _mean(flat[what])
		if what.begins_with("icon") or what in ["player", "guard", "gold", "key", "exit"]:
			if worst < CONTRAST:
				problems.append("%s has a contrast of %.2f somewhere" % [what, worst])
		elif what.begins_with("colours of") or what.begins_with("far"):
			if mean < usual * SHARE_OF_FLAT:
				problems.append("%s differ by %.1f, in Flat %.1f" % [what, mean, usual])
		elif what.begins_with("near"):
			if mean <= usual:
				problems.append("%s differ by %.1f, in Flat %.1f" % [what, mean, usual])
		elif what.begins_with("beam"):
			var limit := QUIET_BEAM if what.ends_with(VaultTypes.UNAWARE) else LOUD_BEAM
			if worst < limit:
				problems.append("%s changes the picture by only %.1f" % [what, worst])
	return problems


func _how_many(numbers: Dictionary[String, PackedFloat64Array]) -> int:
	var total := 0
	for what in numbers:
		total += numbers[what].size()
	return total


func _report(title: String, numbers: Dictionary[String, PackedFloat64Array]) -> void:
	for what in numbers:
		print("READ %-10s %-52s lowest %6.2f  mean %6.2f  (%d)" % [title, what, _lowest(numbers[what]), _mean(numbers[what]), numbers[what].size()])


func _lowest(values: PackedFloat64Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[0]


func _mean(values: PackedFloat64Array) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total / values.size()
