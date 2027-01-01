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
##
## Wide enough to walk through: a person stands 2 m tall on the floor, and the
## opening has to sit in the middle of the wall, because a turn can bring any
## side of it to the bottom.
const DOORWAY := 3.2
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


# --- people and things ------------------------------------------------------------

const FIGURE_HEIGHT := 2.0
const FIGURE_RADIUS := 0.45
## Height of the state icon above the floor.
const ICON_HEIGHT := 2.75
## How far two people in the same room stand from its middle.
const SIDESTEP := 0.84
## Screen-right from the fixed camera, along the floor.
const ASIDE := Vector3(SIDESTEP / sqrt(2.0), 0.0, -SIDESTEP / sqrt(2.0))
## Gap between the rotation outline and the walls, so they don't fight.
const OUTLINE_MARGIN := 0.12
## Distance from a wall to the exit frame just outside it.
const EXIT_OFFSET := 0.32

# --- the arrest, as in the web build's Vault.tsx. Seen from the fixed camera. ---------

## Share of SIDESTEP that the two stand apart: close enough to hold on.
const ARREST_SIDE := 0.65
## The player faces the camera.
const HELD_YAW := PI / 4.0
## The guard is turned toward the player, but still shows their face.
const HOLDING_YAW := HELD_YAW + 1.0

# --- camera -----------------------------------------------------------------------

## Same framing as the web build: on the (1,1,1) diagonal, 45 degree lens.
const CAMERA_POSITION := Vector3(20.0, 20.0, 20.0)
const CAMERA_FOV := 45.0

# The same default view as an orbit pose.
const ORBIT_YAW := PI / 4.0
## atan(1 / sqrt(2)): the height of a cube's corner seen from its centre.
const ORBIT_PITCH := 0.6154797086703874
const ORBIT_DISTANCE := 34.64101615137755
## Short of straight up or down, where "up" on screen has no meaning.
const ORBIT_PITCH_LIMIT := PI * 80.0 / 180.0
## Corner of the vault's outermost room: (pitch + half a room) * sqrt(3).
const VAULT_RADIUS := (ROOM_PITCH + ROOM_SIZE / 2.0) * 1.7320508075688772
## Keeps the camera, and its near plane, out of the vault from every side.
const ORBIT_MIN_DISTANCE := VAULT_RADIUS + 2.0
const ORBIT_MAX_DISTANCE := 60.0
## Distance ratio per wheel notch.
const ORBIT_ZOOM_STEP := 0.9
## Radians per pixel dragged.
const ORBIT_DRAG_SPEED := 0.006
## Spring rate of the smoothing, per second. Settles in about half a second.
const ORBIT_STIFFNESS := 14.0
