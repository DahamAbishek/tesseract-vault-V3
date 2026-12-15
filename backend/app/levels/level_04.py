"""
Level 4: "Under Lock and Key".

The first level with a key. The gold is in the center room as before, but
that room is locked, and the key lies in a corner at the back of the vault
that can't be reached at the start. Corner rooms move with almost every turn, so part of the puzzle is
turning the key's room to somewhere the player can reach.

The layout came from a search over random ones for a long shortest solution
(14 turns, or 13 if the guards weren't there; see test_levels.py).
"""
from app.core.models import Direction, Guard, RoomType, VaultState
from app.levels._authoring import room

NAME = "Under Lock and Key"

E, START, OBJ, POST = RoomType.EMPTY, RoomType.PLAYER_START, RoomType.OBJECTIVE, RoomType.GUARD_POST


def build() -> VaultState:
    rooms = {
        # --- y = 0 (bottom layer) ---
        "0,0,0": room(E, "+y"),
        "1,0,0": room(E, "-x +y +z"),
        "2,0,0": room(E),
        "0,0,1": room(E, "+x +z -z"),
        "1,0,1": room(E, "+x -x -z"),
        "2,0,1": room(E, "+y -z"),
        "0,0,2": room(E, "+x +y -z"),
        "1,0,2": room(POST, "-x -z"),
        "2,0,2": room(POST, "+y"),
        # --- y = 1 (middle layer) ---
        "0,1,0": room(POST, "+x -y"),
        "1,1,0": room(E, "+x -x -y"),
        "2,1,0": room(POST, "-x +z"),
        "0,1,1": room(E, "+x +y -y"),
        "1,1,1": room(OBJ, "-x", locked=True),
        "2,1,1": room(E, "-y +z"),
        "0,1,2": room(E, "+y -y"),
        "1,1,2": room(E, "-x +y"),
        "2,1,2": room(E, "-y -z"),
        # --- y = 2 (top layer) ---
        "0,2,0": room(E, "+x", key=True),
        "1,2,0": room(E, "+x"),
        "2,2,0": room(POST, "-x"),
        "0,2,1": room(E, "+x +z"),
        "1,2,1": room(E, "+x -x +z"),
        "2,2,1": room(E),
        "0,2,2": room(START, "+x -y -z"),
        "1,2,2": room(E, "+x -y"),
        "2,2,2": room(E, "-x -z"),
    }

    guards = [
        Guard(guard_id="guard-a", position=(2, 0, 2), facing=Direction.POS_Y,
              patrol_route=[(2, 0, 2), (2, 1, 2), (2, 1, 1), (2, 0, 1), (2, 1, 1), (2, 1, 2)]),
        Guard(guard_id="guard-b", position=(1, 0, 2), facing=Direction.NEG_X,
              patrol_route=[(1, 0, 2), (0, 0, 2), (0, 0, 1), (1, 0, 1), (0, 0, 1), (0, 0, 2)]),
        Guard(guard_id="guard-c", position=(2, 2, 0), facing=Direction.NEG_X,
              patrol_route=[(2, 2, 0), (1, 2, 0)]),
        Guard(guard_id="guard-d", position=(0, 1, 0), facing=Direction.NEG_Y,
              patrol_route=[(0, 1, 0), (0, 0, 0)]),
        Guard(guard_id="guard-e", position=(2, 1, 0), facing=Direction.NEG_X,
              patrol_route=[(2, 1, 0), (1, 1, 0), (1, 0, 0), (1, 1, 0)]),
    ]

    return VaultState(
        rooms=rooms,
        player_position=(0, 2, 2),
        player_facing=Direction.POS_X,
        guards=guards,
        exit_position=(0, 2, 2),
        exit_face=Direction.POS_Z,
    )
