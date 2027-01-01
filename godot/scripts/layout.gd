class_name Layout
extends RefCounted
## Every layout constant, and the one mapping from grid cells to world space.
## Decides WHERE things are drawn, never what happens. 1 unit = 1 metre.

## Edge length of one room-cell.
const ROOM_SIZE := 4.0
## Space between neighbouring rooms: the web build's 1 : 0.34 room-to-gap ratio.
const ROOM_GAP := 1.36
## Centre-to-centre distance between neighbouring rooms.
const ROOM_PITCH := ROOM_SIZE + ROOM_GAP
const PANEL_THICKNESS := 0.16
## Side of the square opening in a door.
const DOORWAY := 1.76
## From a room's centre down to the top of its floor panel.
const FLOOR_OFFSET := ROOM_SIZE / 2.0 - PANEL_THICKNESS


## The vault is centred on the world origin, so every layer's axis runs through
## it and a turning layer needs no pivot offset.
static func cell_to_world(cell: Vector3i) -> Vector3:
	return Vector3(cell - Vector3i.ONE) * ROOM_PITCH


## Orientation of a panel whose local +z points out of the room through `direction`.
static func face_basis(direction: String) -> Basis:
	var outward := Vector3(VaultTypes.DIRECTION_VECTOR[direction])
	# looking_at() points -z at its target, and needs an up that isn't parallel.
	var up := Vector3.BACK if absf(outward.y) > 0.5 else Vector3.UP
	return Basis.looking_at(-outward, up)


## Turn around the vertical axis that points a figure, which faces +z, toward `facing`.
static func yaw_of(facing: String) -> float:
	var ahead: Vector3i = VaultTypes.DIRECTION_VECTOR[facing]
	return atan2(ahead.x, ahead.z)
