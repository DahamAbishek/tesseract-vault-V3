"""
Owns the 3x3x3 room-cell array and the layer-rotation transform (GDD sec 4).

Core insight: a 90-degree layer rotation is the SAME underlying 3D rotation
applied to two different things -- room positions (grid indices 0..2) and
face directions (unit vectors, already centered at -1,0,1). Rather than
deriving two families of formulas, everything here is built from one
primitive, _rotate_vector_90(): a rotation formula for a centered vector,
derived from the standard 3D rotation matrices R_x/R_y/R_z at theta=90
degrees (right-hand rule, thumb along the positive axis).

Grid positions get centered (index - 1) before the primitive and
un-centered (+1) after, since indices 0..2 aren't zero-centered. Face
directions are unit vectors already in {-1,0,1}, so they go through the
primitive directly -- no shift needed. That's why one function powers
both room positions and face reorientation.

The other half of "one formula, not many": counter-clockwise is never
independently derived. It's three applications of the clockwise formula
(4 applications = identity, so 3 = the inverse of 1). One formula to get
right instead of two halves the surface area for a sign error to hide in.
"""
from app.core.models import (
    Axis,
    Coordinate,
    Direction,
    FaceType,
    Room,
    VaultState,
    coord_to_key,
    key_to_coord,
)

_AXIS_INDEX: dict[Axis, int] = {Axis.X: 0, Axis.Y: 1, Axis.Z: 2}

_DIRECTION_VECTOR: dict[Direction, Coordinate] = {
    Direction.POS_X: (1, 0, 0),
    Direction.NEG_X: (-1, 0, 0),
    Direction.POS_Y: (0, 1, 0),
    Direction.NEG_Y: (0, -1, 0),
    Direction.POS_Z: (0, 0, 1),
    Direction.NEG_Z: (0, 0, -1),
}
_VECTOR_DIRECTION: dict[Coordinate, Direction] = {v: d for d, v in _DIRECTION_VECTOR.items()}

_OPPOSITE_FACE: dict[Direction, Direction] = {
    Direction.POS_X: Direction.NEG_X, Direction.NEG_X: Direction.POS_X,
    Direction.POS_Y: Direction.NEG_Y, Direction.NEG_Y: Direction.POS_Y,
    Direction.POS_Z: Direction.NEG_Z, Direction.NEG_Z: Direction.POS_Z,
}


def _rotate_vector_90(vec: Coordinate, axis: Axis) -> Coordinate:
    """
    The one rotation formula in this module. Rotates a centered vector
    (components in {-1, 0, 1}) by +90 degrees around `axis`, right-hand
    rule (thumb points along +axis):

      X:  y moves toward z   (x, y, z) -> (x, -z, y)
      Y:  z moves toward x   (x, y, z) -> (z, y, -x)
      Z:  x moves toward y   (x, y, z) -> (-y, x, z)
    """
    x, y, z = vec
    if axis == Axis.X:
        return (x, -z, y)
    if axis == Axis.Y:
        return (z, y, -x)
    return (-y, x, z)  # Axis.Z


def _rotate_vector(vec: Coordinate, axis: Axis, clockwise: bool) -> Coordinate:
    """The +90 primitive, applied once (clockwise) or three times (= -90, counter-clockwise)."""
    turns = 1 if clockwise else 3
    for _ in range(turns):
        vec = _rotate_vector_90(vec, axis)
    return vec


def rotate_coordinate(coord: Coordinate, axis: Axis, clockwise: bool) -> Coordinate:
    """
    Rotates a grid position. Indices (0..2) aren't zero-centered, so: shift
    to {-1,0,1}, rotate, shift back. The component along `axis` itself
    comes back unchanged -- a rotation around an axis never moves points
    along that axis, so no special-casing is needed; the arithmetic
    already leaves it fixed.
    """
    centered = tuple(c - 1 for c in coord)
    rotated = _rotate_vector(centered, axis, clockwise)
    return tuple(c + 1 for c in rotated)


def rotate_direction(direction: Direction, axis: Axis, clockwise: bool) -> Direction:
    """Rotates a face direction. Already a centered unit vector, so it goes
    straight through the same primitive that moves grid positions -- no shift."""
    vec = _DIRECTION_VECTOR[direction]
    rotated = _rotate_vector(vec, axis, clockwise)
    return _VECTOR_DIRECTION[rotated]


def level_facing(wanted: Direction, current: Direction) -> Direction:
    """
    Which way someone faces after being turned toward `wanted`. People stand
    upright and look straight ahead, never at the floor or ceiling, so a
    vertical direction leaves them looking the way they already were.
    """
    return current if wanted in (Direction.POS_Y, Direction.NEG_Y) else wanted


def rotate_layer(state: VaultState, axis: Axis, layer_index: int, clockwise: bool) -> VaultState:
    """
    Rotates one 3x3 layer 90 degrees and returns a NEW VaultState (pure,
    not in-place -- state is frozen anyway). Makes testing trivial (compare
    before/after with no aliasing risk) and undo/replay free later (just
    keep the list of states).

    What moves:
      - every room-cell whose coordinate sits in this layer, to its new position
      - each moved room's face data, reoriented onto its new directions
      - the player's position + facing, if they're standing in this layer
      - each guard's position + facing, if they're standing in this layer

    Gravity always points to world -y: people ride along with their room but
    stay upright, land on whichever face is now the floor, and keep looking
    level (see level_facing).

    Everything outside the layer -- cells and occupants alike -- is untouched.
    """
    if layer_index not in (0, 1, 2):
        raise ValueError(f"layer_index must be 0, 1, or 2; got {layer_index}")

    axis_pos = _AXIS_INDEX[axis]
    new_rooms: dict[str, Room] = {}
    moved: dict[Coordinate, Coordinate] = {}

    for key, room in state.rooms.items():
        coord = key_to_coord(key)
        if coord[axis_pos] != layer_index:
            new_rooms[key] = room
            continue
        new_coord = rotate_coordinate(coord, axis, clockwise)
        new_faces = {
            rotate_direction(direction, axis, clockwise): face_type
            for direction, face_type in room.faces.items()
        }
        new_rooms[coord_to_key(new_coord)] = room.model_copy(update={"faces": new_faces})
        moved[coord] = new_coord

    new_guards = []
    for guard in state.guards:
        if guard.position not in moved:
            new_guards.append(guard)
            continue
        new_guards.append(guard.model_copy(update={
            "position": moved[guard.position],
            "facing": level_facing(rotate_direction(guard.facing, axis, clockwise), guard.facing),
        }))

    new_player_facing = state.player_facing
    if state.player_position in moved:
        turned = rotate_direction(state.player_facing, axis, clockwise)
        new_player_facing = level_facing(turned, state.player_facing)

    return state.model_copy(update={
        "rooms": new_rooms,
        "player_position": moved.get(state.player_position, state.player_position),
        "player_facing": new_player_facing,
        "guards": new_guards,
    })


def neighbor_coordinate(coord: Coordinate, direction: Direction) -> Coordinate:
    """The cell one step from `coord` through face `direction`. May be off-grid."""
    dx, dy, dz = _DIRECTION_VECTOR[direction]
    return (coord[0] + dx, coord[1] + dy, coord[2] + dz)


def open_doorways(state: VaultState) -> list[tuple[Coordinate, Coordinate]]:
    """Every pair of rooms currently joined by a door on both sides, each pair once."""
    return [
        (coord, neighbor)
        for coord in map(key_to_coord, state.rooms)
        for neighbor in get_connections(state, coord)
        if coord < neighbor
    ]


def direction_between(src: Coordinate, dst: Coordinate) -> Direction:
    """Face of `src` that leads to the adjacent cell `dst`."""
    delta = (dst[0] - src[0], dst[1] - src[1], dst[2] - src[2])
    if delta not in _VECTOR_DIRECTION:
        raise ValueError(f"{src} and {dst} are not face-adjacent")
    return _VECTOR_DIRECTION[delta]


def get_connections(state: VaultState, coord: Coordinate) -> list[Coordinate]:
    """
    Coordinates directly reachable from `coord` under the CURRENT rotation
    state. Always recomputed, never cached (GDD sec 4/12) -- a rotation can
    change this every turn.

    Boundary is positional, not a room property (GDD sec 5): a face with no
    neighboring cell is sealed automatically, no matter what that face's
    own Wall/Door data says. A face that does have a neighbor is open only
    if BOTH sides are Door.
    """
    room = state.rooms[coord_to_key(coord)]
    connections: list[Coordinate] = []
    for direction, face_type in room.faces.items():
        if face_type != FaceType.DOOR:
            continue
        dx, dy, dz = _DIRECTION_VECTOR[direction]
        neighbor = (coord[0] + dx, coord[1] + dy, coord[2] + dz)
        if not all(0 <= c <= 2 for c in neighbor):
            continue  # positional boundary: off-grid, sealed regardless of this face's data
        neighbor_room = state.rooms[coord_to_key(neighbor)]
        if neighbor_room.faces.get(_OPPOSITE_FACE[direction]) == FaceType.DOOR:
            connections.append(neighbor)
    return connections
