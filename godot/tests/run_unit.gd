extends "res://tests/test_runner.gd"
## Small hand-checked tests, mirroring backend/app/tests/test_matrix.py, plus
## the engine behaviour the port relies on (dictionary order).


func label() -> String:
	return "UNIT"


func run() -> void:
	_test_dictionary_order()
	_test_quarter_turns()
	_test_coordinates()
	_test_directions()
	_test_rotate_layer()
	_test_face_order_through_a_turn()
	_test_connectivity()


func _state() -> VaultState:
	return VaultGame.start_game("level-01").state


func _test_dictionary_order() -> void:
	var order: Dictionary[String, int] = {}
	for key: String in ["c", "a", "b"]:
		order[key] = 0
	check(order.keys() == ["c", "a", "b"], "keys keep insertion order")
	order["a"] = 1
	check(order.keys() == ["c", "a", "b"], "overwriting keeps a key's place")
	check(order.duplicate().keys() == ["c", "a", "b"], "duplicate() keeps the order")
	order.erase("c")
	order["c"] = 2
	check(order.keys() == ["a", "b", "c"], "a re-inserted key goes last")
	var parsed: Dictionary = JSON.parse_string('{"z":1,"y":2,"x":3}')
	check(parsed.keys() == ["z", "y", "x"], "JSON keeps the file's order")


func _test_quarter_turns() -> void:
	# The hand-derived values from the Python test.
	check(VaultMatrix._quarter_turn(Vector3i(1, 1, 0), "x") == Vector3i(1, 0, 1), "quarter turn about x")
	check(VaultMatrix._quarter_turn(Vector3i(1, 1, 0), "y") == Vector3i(0, 1, -1), "quarter turn about y")
	check(VaultMatrix._quarter_turn(Vector3i(1, 1, 0), "z") == Vector3i(-1, 1, 0), "quarter turn about z")
	for axis in VaultTypes.AXES:
		var v := Vector3i(1, -1, 1)
		for _turn in 4:
			v = VaultMatrix._quarter_turn(v, axis)
		check(v == Vector3i(1, -1, 1), "four quarter turns about %s are the identity" % axis)


func _test_coordinates() -> void:
	var cycle: Array[Vector3i] = [Vector3i(2, 2, 2), Vector3i(2, 0, 2), Vector3i(2, 0, 0), Vector3i(2, 2, 0)]
	for i in cycle.size():
		check(VaultMatrix.rotate_coordinate(cycle[i], "x", true) == cycle[(i + 1) % 4], "corner cycle %d" % i)
	for axis in VaultTypes.AXES:
		for layer in VaultTypes.GRID_SIZE:
			var center := Vector3i.ONE
			center[VaultTypes.AXIS_INDEX[axis]] = layer
			check(VaultMatrix.rotate_coordinate(center, axis, true) == center, "slice centre %s%d is fixed" % [axis, layer])
		var there := VaultMatrix.rotate_coordinate(Vector3i(0, 2, 1), axis, true)
		check(VaultMatrix.rotate_coordinate(there, axis, false) == Vector3i(0, 2, 1), "there and back about %s" % axis)


func _test_directions() -> void:
	check(VaultMatrix.rotate_direction("+y", "x", true) == "+z", "up becomes +z about x")
	check(VaultMatrix.level_facing("+y", "-x") == "-x", "nobody looks at the ceiling")
	check(VaultMatrix.level_facing("+z", "-x") == "+z", "a level facing is taken over")


func _test_rotate_layer() -> void:
	var state := _state()
	for axis in VaultTypes.AXES:
		for layer in VaultTypes.GRID_SIZE:
			var back := VaultMatrix.rotate_layer(VaultMatrix.rotate_layer(state, axis, layer, true), axis, layer, false)
			check(_same_rooms(state, back), "%s%d clockwise then back" % [axis, layer])
			var turned := state
			for _turn in 4:
				turned = VaultMatrix.rotate_layer(turned, axis, layer, true)
			check(_same_rooms(state, turned), "%s%d four times" % [axis, layer])
			check(turned.exit_position == state.exit_position and turned.exit_face == state.exit_face, "the exit stays")


## Same contents, whatever the order. Order is checked on its own below.
func _same_rooms(a: VaultState, b: VaultState) -> bool:
	for key in a.rooms:
		for face in a.rooms[key].faces:
			if a.rooms[key].faces[face] != b.rooms[key].faces[face]:
				return false
	return a.player_position == b.player_position and a.rooms.size() == b.rooms.size()


func _test_face_order_through_a_turn() -> void:
	var state := _state()
	check(state.rooms["2,1,1"].faces.keys() == ["+x", "-x", "+y", "-y", "+z", "-z"], "faces start in the usual order")
	# About x: +y -> +z, -y -> -z, +z -> -y, -z -> +y. Worked out by hand.
	var once := VaultMatrix.rotate_layer(state, "x", 2, true)
	check(once.rooms["2,1,1"].faces.keys() == ["+x", "-x", "+z", "-z", "-y", "+y"], "faces keep their stored order through a turn")
	var twice := VaultMatrix.rotate_layer(once, "x", 2, true)
	check(twice.rooms["2,1,1"].faces.keys() == ["+x", "-x", "-y", "+y", "-z", "+z"], "the order keeps drifting")
	var walked: Array[String] = []
	for key in state.rooms:
		var coord := VaultTypes.key_to_coord(key)
		walked.append(VaultTypes.coord_to_key(VaultMatrix.rotate_coordinate(coord, "x", true)) if coord.x == 2 else key)
	check(once.rooms.keys() == walked, "rooms are re-inserted in stored order")


func _test_connectivity() -> void:
	var state := _state()
	# Level 1, by hand: room 1,0,0 has doors -x +x +y, all matched.
	var expected: Array[Vector3i] = [Vector3i(2, 0, 0), Vector3i(0, 0, 0), Vector3i(1, 1, 0)]
	check(VaultMatrix.connections(state, Vector3i(1, 0, 0)) == expected, "connections follow the faces' order")
	for key in state.rooms:
		var coord := VaultTypes.key_to_coord(key)
		for next in VaultMatrix.connections(state, coord):
			check(state.rooms.has(VaultTypes.coord_to_key(next)), "%s never leads off the grid" % key)
			check(coord in VaultMatrix.connections(state, next), "%s: doors work both ways" % key)

