"""
Pydantic schemas for game state (GDD section 10).

Room, Guard, and VaultState are frozen (immutable) on purpose: matrix.py
never mutates a state in place, it builds and returns a new one
(model_copy). Freezing makes "never mutate in place" a rule the type
system helps enforce, not just a convention to remember.
"""
from enum import Enum
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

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
    # The player can't enter without the key. Guards carry their own.
    locked: bool = False
    # The key is lying here. Like everything in a room, it moves when the room does.
    has_key: bool = False

    @field_validator("faces")
    @classmethod
    def _all_six_faces_present(cls, faces: dict[Direction, FaceType]) -> dict[Direction, FaceType]:
        missing = set(Direction) - set(faces)
        if missing:
            raise ValueError(f"Room is missing face data for: {sorted(d.value for d in missing)}")
        return faces


class DetectionState(str, Enum):
    """Guard awareness of the player (GDD sec 7). ALERTED is the loss condition."""
    UNAWARE = "unaware"
    SUSPICIOUS = "suspicious"
    ALERTED = "alerted"


class GameStatus(str, Enum):
    IN_PROGRESS = "in_progress"
    WON = "won"
    LOST = "lost"


class Guard(BaseModel):
    """
    A patrolling guard (GDD sec 7).

    `position` and `facing` are physical: a rotation of the guard's layer
    carries both (matrix.rotate_layer). `patrol_route`
    is a beat in WORLD positions and does not rotate. A guard carried off
    its route by a rotation paths back to it (pathfinding.next_step_toward)
    -- the GDD's "patrol-route repair".
    """
    model_config = ConfigDict(frozen=True)

    guard_id: str
    position: Coordinate
    # Direction the guard is looking. Vision is graph-based: its own room
    # plus the room through an aligned door on this face (GDD sec 7). Always
    # level, never +y or -y: guards stand upright and look straight ahead.
    facing: Direction
    # Ordered waypoints cycled through, one step per turn. Empty or a single
    # waypoint = a stationary sentry.
    patrol_route: list[Coordinate] = []
    # Index into patrol_route of the waypoint the guard is heading for.
    route_index: int = 0
    detection: DetectionState = DetectionState.UNAWARE


class VaultState(BaseModel):
    model_config = ConfigDict(frozen=True)

    rooms: dict[str, Room]  # keyed "x,y,z" -- see coord_to_key() / key_to_coord()
    player_position: Coordinate
    # Which way the player is looking, always horizontal. No rule depends on
    # it: it lets clients draw a character with a front.
    player_facing: Direction = Direction.POS_X
    guards: list[Guard] = []
    turn_count: int = 0

    # Entrance/Exit (GDD sec 5/8/12.5): fixed to the vault's outer SHELL, not
    # to a room-cell, so rotations never move it. A world position plus the
    # outward face it opens through; the face must point off-grid. The
    # player wins by standing here while carrying the objective item.
    exit_position: Coordinate = (0, 0, 0)
    exit_face: Direction = Direction.NEG_X
    # Whether the player has picked up the objective item.
    has_objective: bool = False
    # Whether the player has picked up the key, which opens every locked room.
    has_key: bool = False
    status: GameStatus = GameStatus.IN_PROGRESS

    @model_validator(mode="after")
    def _exit_is_on_the_shell(self) -> "VaultState":
        offsets = {
            Direction.POS_X: (1, 0, 0), Direction.NEG_X: (-1, 0, 0),
            Direction.POS_Y: (0, 1, 0), Direction.NEG_Y: (0, -1, 0),
            Direction.POS_Z: (0, 0, 1), Direction.NEG_Z: (0, 0, -1),
        }
        outside = tuple(p + d for p, d in zip(self.exit_position, offsets[self.exit_face]))
        if all(0 <= c <= 2 for c in outside):
            raise ValueError(
                f"exit_face {self.exit_face.value} at {self.exit_position} points into the "
                f"grid; the exit must open through the outer shell"
            )
        return self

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
# Resolved by engine.apply_move(). The "action" field is the tag the API
# uses to tell the four move types apart (see Move below).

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


Move = Annotated[
    RotateMove | StepMove | WaitMove | InteractMove,
    Field(discriminator="action"),
]
