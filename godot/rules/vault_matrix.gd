class_name VaultMatrix
extends RefCounted
## Layer rotation and door connectivity. Port of backend/app/core/matrix.py,
## which explains the maths in full. Pure: states go in, new states come out.

# --- rotation ---------------------------------------------------------------

## The one rotation formula there is: +90 degrees about `axis`, right-hand
## rule, for a vector centred on zero.
static func _quarter_turn(v: Vector3i, axis: String) -> Vector3i:
	match axis:
		"x":
			return Vector3i(v.x, -v.z, v.y)
		"y":
			return Vector3i(v.z, v.y, -v.x)
	return Vector3i(-v.y, v.x, v.z)


## Counter-clockwise is three clockwise turns, so there is no second formula
## for a sign error to hide in.
static func _rotate_vector(v: Vector3i, axis: String, clockwise: bool) -> Vector3i:
	for _turn in (1 if clockwise else 3):
		v = _quarter_turn(v, axis)
	return v


## Grid positions run 0..2, so they are centred on zero for the turn.
static func rotate_coordinate(coord: Vector3i, axis: String, clockwise: bool) -> Vector3i:
	return _rotate_vector(coord - Vector3i.ONE, axis, clockwise) + Vector3i.ONE


## Directions are unit vectors, already centred, so they need no shift.
static func rotate_direction(direction: String, axis: String, clockwise: bool) -> String:
	var turned := _rotate_vector(VaultTypes.DIRECTION_VECTOR[direction], axis, clockwise)
	return VaultTypes.DIRECTION_VECTOR.find_key(turned)


## People look straight ahead, never at the floor or ceiling, so a vertical
## direction leaves them looking the way they already were.
static func level_facing(wanted: String, current: String) -> String:
	return current if wanted == "+y" or wanted == "-y" else wanted


static func in_layer(coord: Vector3i, axis: String, layer_index: int) -> bool:
	return coord[VaultTypes.AXIS_INDEX[axis]] == layer_index


## Turns one layer by 90 degrees, carrying its rooms and everyone in them.
##
## The insertion order is deliberate. Rooms and faces are walked in STORED
## order and re-inserted under their new keys, so the order drifts as turns
## add up. Python does the same, and guards' choices depend on it.
static func rotate_layer(state: VaultState, axis: String, layer_index: int, clockwise: bool) -> VaultState:
	var rooms: Dictionary[String, VaultRoom] = {}
	for key in state.rooms:
		var coord := VaultTypes.key_to_coord(key)
		if not in_layer(coord, axis, layer_index):
			rooms[key] = state.rooms[key]
			continue
		var moved_key := VaultTypes.coord_to_key(rotate_coordinate(coord, axis, clockwise))
		rooms[moved_key] = _turn_room(state.rooms[key], axis, clockwise)

	var guards: Array[VaultGuard] = []
	for guard in state.guards:
		guards.append(_carry_guard(guard, axis, clockwise) if in_layer(guard.position, axis, layer_index) else guard)

	var next := state.copy()
	next.set_rooms(rooms)
	next.set_guards(guards)
	if in_layer(state.player_position, axis, layer_index):
		next.player_position = rotate_coordinate(state.player_position, axis, clockwise)
		next.player_facing = _turn_facing(state.player_facing, axis, clockwise)
	# exit_position and exit_face belong to the shell, so they stay.
	return next


static func _turn_room(room: VaultRoom, axis: String, clockwise: bool) -> VaultRoom:
	var faces: Dictionary[String, String] = {}
	for direction in room.faces:
		faces[rotate_direction(direction, axis, clockwise)] = room.faces[direction]
	return room.with_faces(faces)


static func _carry_guard(guard: VaultGuard, axis: String, clockwise: bool) -> VaultGuard:
	var carried := guard.copy()
	carried.position = rotate_coordinate(guard.position, axis, clockwise)
	carried.facing = _turn_facing(guard.facing, axis, clockwise)
	return carried


static func _turn_facing(facing: String, axis: String, clockwise: bool) -> String:
	return level_facing(rotate_direction(facing, axis, clockwise), facing)


# --- connectivity -------------------------------------------------------------

## The cell one step away. May be off the grid.
static func neighbor(coord: Vector3i, direction: String) -> Vector3i:
	return coord + VaultTypes.DIRECTION_VECTOR[direction]


static func direction_between(from: Vector3i, to: Vector3i) -> String:
	return VaultTypes.DIRECTION_VECTOR.find_key(to - from)


## Cells directly reachable from `coord` right now. Both sides have to be
## doors. Always worked out fresh, because any turn can change it.
##
## Walks the faces in stored order, which decides ties in pathfinding.
static func connections(state: VaultState, coord: Vector3i) -> Array[Vector3i]:
	var reachable: Array[Vector3i] = []
	var faces := state.room_at(coord).faces
	for direction in faces:
		if faces[direction] != VaultTypes.DOOR:
			continue
		var next := neighbor(coord, direction)
		# Off the grid there is no room, so the shell seals itself.
		var next_room: VaultRoom = state.rooms.get(VaultTypes.coord_to_key(next))
		if next_room != null and next_room.faces[VaultTypes.OPPOSITE[direction]] == VaultTypes.DOOR:
			reachable.append(next)
	return reachable


## Every pair of rooms joined by an open doorway, each pair once, in stored
## room order. Vector3i compares by x, then y, then z, like a Python tuple.
static func open_doorways(state: VaultState) -> Array[Array]:
	var pairs: Array[Array] = []
	for key in state.rooms:
		var coord := VaultTypes.key_to_coord(key)
		for next in connections(state, coord):
			if coord < next:
				pairs.append([coord, next])
	return pairs
