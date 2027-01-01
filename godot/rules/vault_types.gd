class_name VaultTypes
extends RefCounted
## Shared vocabulary of the rules: port of the enums and key helpers in
## backend/app/core/models.py. Enum values stay strings so states map 1:1 to
## the JSON the Python and TypeScript engines use.

## The fixed order of the six directions. It decides the order of legal_steps.
const DIRECTIONS: Array[String] = ["+x", "-x", "+y", "-y", "+z", "-z"]
const DIRECTION_VECTOR: Dictionary[String, Vector3i] = {
	"+x": Vector3i(1, 0, 0),
	"-x": Vector3i(-1, 0, 0),
	"+y": Vector3i(0, 1, 0),
	"-y": Vector3i(0, -1, 0),
	"+z": Vector3i(0, 0, 1),
	"-z": Vector3i(0, 0, -1),
}
const OPPOSITE: Dictionary[String, String] = {
	"+x": "-x", "-x": "+x", "+y": "-y", "-y": "+y", "+z": "-z", "-z": "+z",
}
const AXES: Array[String] = ["x", "y", "z"]
const AXIS_INDEX: Dictionary[String, int] = {"x": 0, "y": 1, "z": 2}
## Layers per axis, and cells along each edge of the vault.
const GRID_SIZE := 3

# There is no "boundary" face: the outer shell is sealed by position.
const WALL := "wall"
const DOOR := "door"

const ROOM_OBJECTIVE := "objective"

const UNAWARE := "unaware"
const SUSPICIOUS := "suspicious"
const ALERTED := "alerted"

const IN_PROGRESS := "in_progress"
const WON := "won"
const LOST := "lost"


static func coord_to_key(coord: Vector3i) -> String:
	return "%d,%d,%d" % [coord.x, coord.y, coord.z]


static func key_to_coord(key: String) -> Vector3i:
	var parts := key.split(",")
	return Vector3i(int(parts[0]), int(parts[1]), int(parts[2]))


static func coord_to_array(coord: Vector3i) -> Array:
	return [coord.x, coord.y, coord.z]


## JSON numbers arrive as floats, so they are made integers here.
static func array_to_coord(values: Array) -> Vector3i:
	return Vector3i(int(values[0]), int(values[1]), int(values[2]))


## A cell as Python prints a tuple. Error and event texts depend on it.
static func show_coord(coord: Vector3i) -> String:
	return "(%d, %d, %d)" % [coord.x, coord.y, coord.z]
