"""
Level 2: "Heart of the Vault".

The gold sits in the center room. A layer turn only ever swaps rooms of the
same kind (corner, edge, face, center), so unlike in level 1 it can never be
turned onto the exit: the player has to walk in, grab it, and carry it out.

Player starts on the exit in the corner nearest the default camera. The
layout came from a search over random ones for a long shortest solution
(10 turns, with 3 layer turns; see test_levels.py).
"""
from app.core.models import Direction, Guard, RoomType, VaultState
from app.levels._authoring import room

NAME = "Heart of the Vault"

E, START, OBJ, POST, LOCK = (
    RoomType.EMPTY, RoomType.PLAYER_START, RoomType.OBJECTIVE, RoomType.GUARD_POST, RoomType.LOCKED,
)


def build() -> VaultState:
    rooms = {
        # --- y = 0 (bottom layer) ---
        "0,0,0": room(E, "+x +z"),
        "1,0,0": room(E, "+x -x +y"),
        "2,0,0": room(POST, "-x +z"),
        "0,0,1": room(E, "+y +z -z"),
        "1,0,1": room(E, "+x -x +y"),
        "2,0,1": room(E, "-x -z"),
        "0,0,2": room(E, "+x +y -z"),
        "1,0,2": room(E, "+x"),
        "2,0,2": room(START, "-x"),
        # --- y = 1 (middle layer) ---
        "0,1,0": room(POST, "+y +z"),
        "1,1,0": room(POST, "+y"),
        "2,1,0": room(E, "+y"),
        "0,1,1": room(E, "-y"),
        "1,1,1": room(OBJ, "-y"),
        "2,1,1": room(E),
        "0,1,2": room(LOCK, "+x -y", locked=True),
        "1,1,2": room(E, "+x -x -y"),
        "2,1,2": room(E, "-x +y"),
        # --- y = 2 (top layer) ---
        "0,2,0": room(E, "-y +z"),
        "1,2,0": room(E, "+x -y"),
        "2,2,0": room(E, "-x -y"),
        "0,2,1": room(E, "-z"),
        "1,2,1": room(E, "+z"),
        "2,2,1": room(E),
        "0,2,2": room(E),
        "1,2,2": room(POST, "-z"),
        "2,2,2": room(E, "-y"),
    }

    floor = Direction.NEG_Y
    guards = [
        Guard(guard_id="guard-a", position=(1, 1, 0), anchor_face=floor, facing=Direction.POS_Y,
              patrol_route=[(1, 1, 0), (1, 2, 0), (2, 2, 0), (2, 1, 0), (2, 2, 0), (1, 2, 0)]),
        Guard(guard_id="guard-b", position=(2, 0, 0), anchor_face=floor, facing=Direction.NEG_X,
              patrol_route=[(2, 0, 0), (1, 0, 0), (0, 0, 0), (0, 0, 1), (0, 0, 0), (1, 0, 0)]),
        Guard(guard_id="guard-c", position=(0, 1, 0), anchor_face=floor, facing=Direction.POS_Y,
              patrol_route=[(0, 1, 0), (0, 2, 0), (0, 2, 1), (0, 2, 0)]),
        Guard(guard_id="guard-d", position=(1, 2, 2), anchor_face=floor, facing=Direction.NEG_Z,
              patrol_route=[(1, 2, 2), (1, 2, 1)]),
    ]

    return VaultState(
        rooms=rooms,
        player_position=(2, 0, 2),
        player_anchor_face=floor,
        player_facing=Direction.NEG_X,
        guards=guards,
        exit_position=(2, 0, 2),
        exit_face=Direction.POS_X,
    )
