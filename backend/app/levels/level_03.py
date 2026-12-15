"""
Level 3: "The Ride Home".

The exit is up in a top corner, the gold is in the center room again, and
five guards walk the rooms between. The quickest way out has a new idea in
it: the player doesn't walk to the exit, they stand in the right room and
turn a layer so that it carries them there.

The layout came from a search over random ones for a long shortest solution
(11 turns, or 10 if the guards weren't there; see test_levels.py).
"""
from app.core.models import Direction, Guard, RoomType, VaultState
from app.levels._authoring import room

NAME = "The Ride Home"

E, START, OBJ, POST, LOCK = (
    RoomType.EMPTY, RoomType.PLAYER_START, RoomType.OBJECTIVE, RoomType.GUARD_POST, RoomType.LOCKED,
)


def build() -> VaultState:
    rooms = {
        # --- y = 0 (bottom layer) ---
        "0,0,0": room(E, "+x"),
        "1,0,0": room(E, "+x +z"),
        "2,0,0": room(E, "-x"),
        "0,0,1": room(LOCK, "+y +z -z", locked=True),
        "1,0,1": room(E, "+x -z"),
        "2,0,1": room(E, "-x +y"),
        "0,0,2": room(E),
        "1,0,2": room(E),
        "2,0,2": room(E, "-z"),
        # --- y = 1 (middle layer) ---
        "0,1,0": room(E, "+x +y -y"),
        "1,1,0": room(E, "-x -y"),
        "2,1,0": room(E, "+y"),
        "0,1,1": room(POST, "+x +y -y"),
        "1,1,1": room(OBJ, "-x"),
        "2,1,1": room(POST, "-y +z"),
        "0,1,2": room(E, "+x"),
        "1,1,2": room(POST, "+x -x +y"),
        "2,1,2": room(E, "-x"),
        # --- y = 2 (top layer) ---
        "0,2,0": room(POST, "+x -y"),
        "1,2,0": room(E, "-x +z"),
        "2,2,0": room(START, "+z"),
        "0,2,1": room(E, "-y +z"),
        "1,2,1": room(E, "+z -z"),
        "2,2,1": room(E, "+z -z"),
        "0,2,2": room(E, "-z"),
        "1,2,2": room(POST, "-y -z"),
        "2,2,2": room(E, "-z"),
    }

    guards = [
        Guard(guard_id="guard-a", position=(0, 1, 1), facing=Direction.POS_Y,
              patrol_route=[(0, 1, 1), (0, 2, 1), (0, 2, 2), (0, 2, 1)]),
        Guard(guard_id="guard-b", position=(0, 2, 0), facing=Direction.NEG_Y,
              patrol_route=[(0, 2, 0), (0, 1, 0), (1, 1, 0), (0, 1, 0)]),
        Guard(guard_id="guard-c", position=(2, 1, 1), facing=Direction.NEG_Y,
              patrol_route=[(2, 1, 1), (2, 0, 1), (1, 0, 1), (1, 0, 0), (1, 0, 1), (2, 0, 1)]),
        Guard(guard_id="guard-d", position=(1, 2, 2), facing=Direction.NEG_Z,
              patrol_route=[(1, 2, 2), (1, 2, 1)]),
        Guard(guard_id="guard-e", position=(1, 1, 2), facing=Direction.POS_X,
              patrol_route=[(1, 1, 2), (2, 1, 2)]),
    ]

    return VaultState(
        rooms=rooms,
        player_position=(2, 2, 0),
        player_facing=Direction.POS_Z,
        guards=guards,
        exit_position=(2, 2, 0),
        exit_face=Direction.POS_X,
    )
