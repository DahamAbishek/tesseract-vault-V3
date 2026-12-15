"""Helpers for building small, readable VaultStates in tests."""
from app.core.matrix import direction_between
from app.core.models import (
    Coordinate,
    Direction,
    FaceType,
    Guard,
    Room,
    RoomType,
    VaultState,
    coord_to_key,
)

_OPPOSITE = {
    Direction.POS_X: Direction.NEG_X, Direction.NEG_X: Direction.POS_X,
    Direction.POS_Y: Direction.NEG_Y, Direction.NEG_Y: Direction.POS_Y,
    Direction.POS_Z: Direction.NEG_Z, Direction.NEG_Z: Direction.POS_Z,
}


def walled_rooms() -> dict[str, Room]:
    """All 27 cells, every face a wall."""
    walls = {d: FaceType.WALL for d in Direction}
    return {f"{x},{y},{z}": Room(faces=walls) for x in range(3) for y in range(3) for z in range(3)}


def connect(rooms: dict[str, Room], a: Coordinate, b: Coordinate) -> None:
    """Put matching doors on the shared face of adjacent cells a and b (in place)."""
    d = direction_between(a, b)
    for coord, face in ((a, d), (b, _OPPOSITE[d])):
        key = coord_to_key(coord)
        room = rooms[key]
        rooms[key] = room.model_copy(update={"faces": {**room.faces, face: FaceType.DOOR}})


def corridor(rooms: dict[str, Room], *cells: Coordinate) -> None:
    """Connect each consecutive pair of cells."""
    for a, b in zip(cells, cells[1:]):
        connect(rooms, a, b)


def set_type(rooms: dict[str, Room], coord: Coordinate, room_type: RoomType, locked: bool = False) -> None:
    key = coord_to_key(coord)
    rooms[key] = rooms[key].model_copy(update={"room_type": room_type, "locked": locked})


def guard(guard_id: str = "g", position: Coordinate = (2, 2, 2), facing: Direction = Direction.NEG_X,
          route: list[Coordinate] | None = None) -> Guard:
    return Guard(guard_id=guard_id, position=position, anchor_face=Direction.NEG_Y, facing=facing,
                 patrol_route=route or [])


def make_state(rooms: dict[str, Room] | None = None, player: Coordinate = (0, 0, 0),
               guards: list[Guard] | None = None, **overrides) -> VaultState:
    fields = dict(
        rooms=rooms or walled_rooms(),
        player_position=player,
        player_anchor_face=Direction.NEG_Y,
        guards=guards or [],
        exit_position=(0, 0, 0),
        exit_face=Direction.NEG_X,
    )
    fields.update(overrides)
    return VaultState(**fields)
