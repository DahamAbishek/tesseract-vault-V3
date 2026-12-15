"""Small helpers that keep hand-written level files short and readable."""
from app.core.models import Direction, FaceType, Room, RoomType


def room(room_type: RoomType = RoomType.EMPTY, doors: str = "", locked: bool = False, key: bool = False) -> Room:
    """
    A room whose faces are all walls except the ones listed in `doors`, a
    space-separated string of direction values, e.g. room(doors="+x -z").
    """
    door_set = {Direction(d) for d in doors.split()}
    return Room(
        room_type=room_type,
        faces={d: FaceType.DOOR if d in door_set else FaceType.WALL for d in Direction},
        locked=locked,
        has_key=key,
    )
