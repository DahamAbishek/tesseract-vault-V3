"""
Level 1: "First Turn".

Same door layout as the frontend's preview sample (frontend/src/state/
useVaultStore.ts), so the backend and the scene show the same vault.
Player starts on the exit in the bottom-front corner; the objective is in
the far top corner. Three guards walk short two-cell beats.
"""
from app.core.models import Direction, Guard, RoomType, VaultState
from app.levels._authoring import room

NAME = "First Turn"

E, START, OBJ, POST, LOCK = (
    RoomType.EMPTY, RoomType.PLAYER_START, RoomType.OBJECTIVE, RoomType.GUARD_POST, RoomType.LOCKED,
)


def build() -> VaultState:
    rooms = {
        # --- y = 0 (bottom layer) ---
        "0,0,0": room(START, "+x +z"),
        "1,0,0": room(E, "-x +x +y"),
        "2,0,0": room(E, "-x +z"),
        "0,0,1": room(E, "-z +x"),
        "1,0,1": room(POST, "-x +x +z"),
        "2,0,1": room(E, "-x -z +y"),
        "0,0,2": room(E, "+x"),
        "1,0,2": room(E, "-x -z +x"),
        "2,0,2": room(LOCK, "-x", locked=True),
        # --- y = 1 (middle layer) ---
        "0,1,0": room(E, "+y +z"),
        "1,1,0": room(E, "-y +z +x"),
        "2,1,0": room(E, "-x +y"),
        "0,1,1": room(E, "-z +x"),
        "1,1,1": room(E, "-x +x -z +z +y"),
        "2,1,1": room(POST, "-x -y +z"),
        "0,1,2": room(E, "+x"),
        "1,1,2": room(E, "-x -z"),
        "2,1,2": room(E, "-z +y"),
        # --- y = 2 (top layer) ---
        "0,2,0": room(E, "-y +x"),
        "1,2,0": room(E, "-x +z"),
        "2,2,0": room(E, "-y +z"),
        "0,2,1": room(E, "+x"),
        "1,2,1": room(POST, "-x -y -z +x"),
        "2,2,1": room(E, "-x -z +z"),
        "0,2,2": room(OBJ, "-z -y"),
        "1,2,2": room(E, "+x"),
        "2,2,2": room(E, "-x -z -y"),
    }

    floor = Direction.NEG_Y
    guards = [
        Guard(guard_id="guard-a", position=(1, 0, 1), anchor_face=floor, facing=Direction.POS_Z,
              patrol_route=[(1, 0, 1), (1, 0, 2)]),
        Guard(guard_id="guard-b", position=(2, 1, 1), anchor_face=floor, facing=Direction.POS_Z,
              patrol_route=[(2, 1, 1), (2, 1, 2)]),
        Guard(guard_id="guard-c", position=(1, 2, 1), anchor_face=floor, facing=Direction.NEG_Z,
              patrol_route=[(1, 2, 1), (1, 2, 0)]),
    ]

    return VaultState(
        rooms=rooms,
        player_position=(0, 0, 0),
        player_anchor_face=floor,
        guards=guards,
        exit_position=(0, 0, 0),
        exit_face=Direction.NEG_X,
    )
