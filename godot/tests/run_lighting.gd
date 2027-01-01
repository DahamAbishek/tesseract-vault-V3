extends TestRunner
## Every light is where it belongs, after every turn on every level:
##
##   godot --headless --path godot -s res://tests/run_lighting.gd

const AT_HOME := 0.001

var _main: Main


func label() -> String:
	return "LIGHTING"


func run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	if not _main.is_node_ready():
		await _main.ready
	_main.vault_view.instant = true
	for tier: String in QualityManager.tier_names():
		_main.quality.set_tier(tier)
		_check_everything("%s, level 1" % tier)
	_main.quality.set_tier(QualityManager.DEFAULT)
	for level in _main.session.level_count():
		_main.session.start_level(level)
		_check_everything("level %d" % (level + 1))
		for axis in VaultTypes.AXES:
			for layer in VaultTypes.GRID_SIZE:
				for clockwise: bool in [true, false]:
					_main.session.start_level(level)
					_main.session.play(VaultMove.rotate(axis, layer, clockwise))
					_check_everything("level %d after %s%d %s" % [level + 1, axis, layer, clockwise])
	_test_turns_on_top_of_each_other()
	_test_flicker()
	_test_flat()


func _check_everything(when: String) -> void:
	_check_rooms(when)
	_check_exit(when)
	_check_people(when)
	_check_reach(when)


## A room's lamp is the room's own child, at the same offset as when it was made.
func _check_rooms(when: String) -> void:
	var rooms := _main.vault_view.rooms()
	for cell in rooms:
		var room := rooms[cell]
		var lamp := room.lamp
		check(lamp != null and lamp.get_parent() == room, "%s: room %s has its own lamp" % [when, cell])
		if lamp == null:
			continue
		check(lamp.global_transform.is_equal_approx(room.global_transform), "%s: the lamp of %s is somewhere else" % [when, cell])
		var nearest := Vector3i((lamp.light.global_position / Layout.ROOM_PITCH).round()) + Vector3i.ONE
		check(nearest == cell, "%s: the lamp of %s shines from %s" % [when, cell, nearest])
		var parity := RoomLamp.EVEN_LAYER if (cell.x + cell.y + cell.z) % 2 == 0 else RoomLamp.ODD_LAYER
		check(lamp.light.light_cull_mask == RoomLamp.SHARED_LAYER | parity, "%s: room %s is on the wrong light layer" % [when, cell])
	# Anything else that lights, reflects or hazes must sit in a room as well.
	for kind: String in ["ReflectionProbe", "FogVolume", "Decal"]:
		for node in _main.find_children("*", kind, true, false):
			check(_room_of(node) != null, "%s: a %s belongs to no room" % [when, kind])


func _check_exit(when: String) -> void:
	var glow := _main.lighting._exit_glow
	var exit := _main.session.view.state.exit_position
	check(glow.is_inside_tree(), "%s: the exit glows" % when)
	check(_room_of(glow) == _main.vault_view.rooms()[exit], "%s: the exit's glow belongs to the room there" % when)
	var below := glow.global_position - Layout.cell_to_world(exit)
	check(below.distance_to(Vector3.DOWN * LightingRig.EXIT_GLOW_DROP) < AT_HOME, "%s: the exit's glow is at %s" % [when, below])


## Guards and beams carry no light: a light would show cells they don't watch.
func _check_people(when: String) -> void:
	var people := _main.vault_view.people()
	for i in people.size():
		var carried := people[i].find_children("*", "Light3D", true, false).size()
		check(carried <= (1 if i == 0 else 0), "%s: person %d carries %d lights" % [when, i, carried])
	for cone in _main.vault_view._cones:
		check(cone.find_children("*", "Light3D", true, false).is_empty(), "%s: a beam carries a light" % when)
	check(_main.lighting._player_fill.light_cull_mask == RoomLamp.SHARED_LAYER, "%s: the player's light reaches walls" % when)


func _check_reach(when: String) -> void:
	for light in _main.find_children("*", "Light3D", true, false):
		if light is DirectionalLight3D:
			check(light == _main.lighting.key, "%s: only the key light is fixed to the world" % when)
		else:
			check(light is OmniLight3D and (light as OmniLight3D).omni_range <= Layout.ROOM_PITCH, "%s: %s reaches too far" % [when, light])


func _room_of(node: Node) -> RoomView:
	while node != null and not node is RoomView:
		node = node.get_parent()
	return node as RoomView


func _test_turns_on_top_of_each_other() -> void:
	_main.session.start_level(0)
	var state := _main.session.view.state.copy()
	state.set_guards([] as Array[VaultGuard])
	_main.session.start_from(GameView.describe(state))
	for i in 40:
		_main.session.play(VaultMove.rotate(VaultTypes.AXES[i % 3], (i * 2) % 3, i % 4 != 0))
		_check_everything("turn %d in a row" % (i + 1))


## It moves in play and stands still with the flag, and stays with its room.
func _test_flicker() -> void:
	var tired: Array[RoomLamp] = []
	for room: RoomView in _main.vault_view.rooms().values():
		if room.lamp.is_tired():
			tired.append(room.lamp)
	check(tired.size() >= 2 and tired.size() <= 4, "%d rooms flicker" % tired.size())
	for still: bool in [true, false]:
		RoomLamp.is_still = still
		var dimmest := INF
		var brightest := 0.0
		for _step in 1200:
			tired[0]._process(1.0 / 20.0)
			dimmest = minf(dimmest, tired[0].light.light_energy)
			brightest = maxf(brightest, tired[0].light.light_energy)
		var sag := 1.0 - dimmest / brightest
		check(sag == 0.0 if still else sag > 0.1 and sag <= RoomLamp.SAG + AT_HOME, "still %s: the light sags by %.2f" % [still, sag])
	RoomLamp.is_still = Determinism.is_on()


## The baseline must stay Phase 2's: one light and nothing else.
func _test_flat() -> void:
	_main.quality.set_tier(LookPresets.FLAT)
	check(_main.vault_view.rooms().values().all(func(room: RoomView) -> bool: return room.lamp == null), "Flat has no lamps")
	check(not _main.lighting._exit_glow.is_inside_tree() and not _main.lighting._player_fill.is_inside_tree(), "Flat has no other lights")
