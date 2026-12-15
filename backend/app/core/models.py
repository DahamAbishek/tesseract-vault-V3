"""
Pydantic schemas for game state (GDD section 10).

Room, Guard, and VaultState are frozen (immutable) on purpose: matrix.py
never mutates a state in place, it builds and returns a new one
(model_copy). Freezing makes "never mutate in place" a rule the type
system helps enforce, not just a convention to remember.
"""
from enum import Enum
from typing import Literal

from pydantic import BaseModel, ConfigDict, field_validator

Coordinate = tuple[int, int, int]


class Axis(str, Enum):
    X = "x"
    Y = "y"
    Z = "z"


class Direction(str, Enum):
    """One of the 6 axis-aligned faces of a room-cell (also used for a
    player/guard's anchor face)."""
    POS_X = "+x"
    NEG_X = "-x"
    POS_Y = "+y"
    NEG_Y = "-y"
    POS_Z = "+z"
    NEG_Z = "-z"


class FaceType(str, Enum):
    WALL = "wall"
    DOOR = "door"
    # No BOUNDARY member. Sealing the vault's outer shell is positional,
    # derived at connectivity time from grid position (GDD sec 5) -- not
    # something a room's own data can hold or a rotation could carry away.


class RoomType(str, Enum):
    EMPTY = "empty"
    PLAYER_START = "player_start"
    OBJECTIVE = "objective"
    GUARD_POST = "guard_post"
    LOCKED = "locked"
    SENSOR = "sensor"


class Room(BaseModel):
    model_config = ConfigDict(frozen=True)

    room_type: RoomType = RoomType.EMPTY
    faces: dict[Direction, FaceType]
    locked: bool = False

    @field_validator("faces")
    @classmethod
    def _all_six_faces_present(cls, faces: dict[Direction, FaceType]) -> dict[Direction, FaceType]:
        missing = set(Direction) - set(faces)
        if missing:
            raise ValueError(f"Room is missing face data for: {sorted(d.value for d in missing)}")
        return faces


class Guard(BaseModel):
    """
    Deliberately minimal for now -- position and anchor_face are all
    matrix.rotate_layer() needs to touch. Patrol routes and the
    Unaware/Suspicious/Alerted state machine (GDD sec 7) get added
    alongside pathfinding.py, not guessed at here.
    """
    model_config = ConfigDict(frozen=True)

    guard_id: str
    position: Coordinate
    anchor_face: Direction


class VaultState(BaseModel):
    model_config = ConfigDict(frozen=True)

    rooms: dict[str, Room]  # keyed "x,y,z" -- see coord_to_key() / key_to_coord()
    player_position: Coordinate
    player_anchor_face: Direction
    guards: list[Guard] = []
    turn_count: int = 0

    @field_validator("rooms")
    @classmethod
    def _exactly_27_valid_cells(cls, rooms: dict[str, Room]) -> dict[str, Room]:
        expected = {f"{x},{y},{z}" for x in range(3) for y in range(3) for z in range(3)}
        if set(rooms) != expected:
            missing = expected - set(rooms)
            extra = set(rooms) - expected
            raise ValueError(
                f"VaultState.rooms must have exactly the 27 cells (0..2 per axis). "
                f"Missing: {sorted(missing)}, unexpected: {sorted(extra)}"
            )
        return rooms


def coord_to_key(coord: Coordinate) -> str:
    return f"{coord[0]},{coord[1]},{coord[2]}"


def key_to_coord(key: str) -> Coordinate:
    x, y, z = key.split(",")
    return (int(x), int(y), int(z))


# --- Moves (GDD sec 6) ------------------------------------------------
# Only Rotate has a handler yet (matrix.rotate_layer). Step/Wait/Interact
# are defined now so the contract is settled, but they route through
# pathfinding.py and the turn-resolution loop once those exist.

class RotateMove(BaseModel):
    action: Literal["rotate"] = "rotate"
    axis: Axis
    layer_index: int
    clockwise: bool


class StepMove(BaseModel):
    action: Literal["step"] = "step"
    direction: Direction


class WaitMove(BaseModel):
    action: Literal["wait"] = "wait"


class InteractMove(BaseModel):
    action: Literal["interact"] = "interact"


Move = RotateMove | StepMove | WaitMove | InteractMove
