"""
Test suite for core/matrix.py -- the rotation transform is the highest-risk
piece of logic in the project, so this is where correctness gets proven,
not just asserted.
"""
import pytest

from app.core.matrix import _rotate_vector_90, get_connections, rotate_coordinate, rotate_direction, rotate_layer
from app.core.models import Axis, Direction, FaceType, Room, RoomType, VaultState, key_to_coord


def _empty_room() -> Room:
    return Room(room_type=RoomType.EMPTY, faces={d: FaceType.WALL for d in Direction})


def _fresh_state(**overrides) -> VaultState:
    """A 27-cell VaultState, every face a Wall, player parked at the center."""
    rooms = {f"{x},{y},{z}": _empty_room() for x in range(3) for y in range(3) for z in range(3)}
    defaults = dict(
        rooms=rooms,
        player_position=(1, 1, 1),
        guards=[],
    )
    defaults.update(overrides)
    return VaultState(**defaults)


# --- the core primitive ---------------------------------------------------

def test_four_quarter_turns_are_identity():
    """Rotating any vector 4x around any axis must return the original --
    the single strongest sanity check on the rotation math."""
    for axis in Axis:
        result = vec = (1, -1, 1)
        for _ in range(4):
            result = _rotate_vector_90(result, axis)
        assert result == vec


def test_rotate_vector_90_matches_hand_derivation():
    assert _rotate_vector_90((1, 1, 0), Axis.X) == (1, 0, 1)
    assert _rotate_vector_90((1, 1, 0), Axis.Y) == (0, 1, -1)
    assert _rotate_vector_90((1, 1, 0), Axis.Z) == (-1, 1, 0)


# --- grid coordinates -------------------------------------------------------

def test_rotate_coordinate_corner_cycle_x_axis():
    """The 4 corners of the x=2 layer must cycle through each other in order,
    landing back on the start at the 4th turn."""
    expected_cycle = [(2, 2, 2), (2, 0, 2), (2, 0, 0), (2, 2, 0)]
    coord = expected_cycle[0]
    for i in range(4):
        assert coord == expected_cycle[i]
        coord = rotate_coordinate(coord, Axis.X, clockwise=True)
    assert coord == expected_cycle[0]


def test_rotate_coordinate_slice_center_is_fixed():
    """(2,1,1) is the center of the x=2 layer -- rotating around X can't move it."""
    assert rotate_coordinate((2, 1, 1), Axis.X, clockwise=True) == (2, 1, 1)


def test_clockwise_and_counterclockwise_are_inverses():
    coord = (0, 2, 1)
    forward = rotate_coordinate(coord, Axis.Z, clockwise=True)
    back = rotate_coordinate(forward, Axis.Z, clockwise=False)
    assert back == coord


# --- face direction ----------------------------------------------------------

def test_rotate_direction_up_becomes_forward_around_x():
    assert rotate_direction(Direction.POS_Y, Axis.X, clockwise=True) == Direction.POS_Z


def test_rotate_direction_four_turns_is_identity():
    for axis in Axis:
        d = Direction.POS_Y
        for _ in range(4):
            d = rotate_direction(d, axis, clockwise=True)
        assert d == Direction.POS_Y


# --- rotate_layer: the full state transform ----------------------------------

def test_rotate_layer_leaves_untouched_layers_alone():
    state = _fresh_state()
    untouched_keys = [k for k in state.rooms if key_to_coord(k)[0] != 2]
    rotated = rotate_layer(state, Axis.X, layer_index=2, clockwise=True)
    for key in untouched_keys:
        assert rotated.rooms[key] == state.rooms[key]


def test_rotate_layer_moves_player_when_inside_the_layer():
    state = _fresh_state(player_position=(2, 2, 2))
    rotated = rotate_layer(state, Axis.X, layer_index=2, clockwise=True)
    assert rotated.player_position == (2, 0, 2)


def test_rotate_layer_turns_the_players_facing_with_the_room():
    state = _fresh_state(player_position=(2, 2, 2), player_facing=Direction.POS_X)
    inside = rotate_layer(state, Axis.Y, layer_index=2, clockwise=True)
    outside = rotate_layer(state, Axis.Y, layer_index=0, clockwise=True)
    assert inside.player_facing == Direction.NEG_Z
    assert outside.player_facing == Direction.POS_X


@pytest.mark.parametrize("axis", list(Axis))
@pytest.mark.parametrize("clockwise", [True, False])
@pytest.mark.parametrize("facing", [Direction.POS_X, Direction.NEG_X, Direction.POS_Z, Direction.NEG_Z])
def test_player_never_faces_the_floor_or_ceiling_after_a_turn(axis, clockwise, facing):
    state = _fresh_state(player_position=(2, 2, 2), player_facing=facing)
    rotated = rotate_layer(state, axis, layer_index=2, clockwise=clockwise)
    assert rotated.player_facing not in (Direction.POS_Y, Direction.NEG_Y)


def test_rotate_layer_leaves_player_alone_when_outside_the_layer():
    state = _fresh_state(player_position=(0, 1, 1))
    rotated = rotate_layer(state, Axis.X, layer_index=2, clockwise=True)
    assert rotated.player_position == (0, 1, 1)


def test_rotate_layer_carries_door_faces_to_their_new_orientation():
    rooms = {f"{x},{y},{z}": _empty_room() for x in range(3) for y in range(3) for z in range(3)}
    rooms["2,1,1"] = Room(
        room_type=RoomType.EMPTY,
        faces={**{d: FaceType.WALL for d in Direction}, Direction.POS_Y: FaceType.DOOR},
    )
    state = _fresh_state(rooms=rooms)
    rotated = rotate_layer(state, Axis.X, layer_index=2, clockwise=True)
    moved_room = rotated.rooms["2,1,1"]  # slice-center, doesn't relocate, but its faces do rotate
    assert moved_room.faces[Direction.POS_Z] == FaceType.DOOR
    assert moved_room.faces[Direction.POS_Y] == FaceType.WALL


def test_rotate_layer_clockwise_then_counterclockwise_is_identity():
    state = _fresh_state(player_position=(2, 2, 0))
    forward = rotate_layer(state, Axis.Z, layer_index=0, clockwise=True)
    back = rotate_layer(forward, Axis.Z, layer_index=0, clockwise=False)
    assert back == state


def test_four_layer_rotations_return_to_the_original_state():
    state = _fresh_state(player_position=(2, 0, 1))
    rotated = state
    for _ in range(4):
        rotated = rotate_layer(rotated, Axis.Y, layer_index=0, clockwise=True)
    assert rotated == state


# --- connectivity -------------------------------------------------------------

def test_connectivity_requires_doors_on_both_sides():
    rooms = {f"{x},{y},{z}": _empty_room() for x in range(3) for y in range(3) for z in range(3)}
    rooms["1,1,1"] = Room(room_type=RoomType.EMPTY, faces={**{d: FaceType.WALL for d in Direction}, Direction.POS_X: FaceType.DOOR})
    rooms["2,1,1"] = Room(room_type=RoomType.EMPTY, faces={**{d: FaceType.WALL for d in Direction}, Direction.NEG_X: FaceType.DOOR})
    state = _fresh_state(rooms=rooms)
    assert (2, 1, 1) in get_connections(state, (1, 1, 1))


def test_connectivity_blocked_if_only_one_side_has_a_door():
    rooms = {f"{x},{y},{z}": _empty_room() for x in range(3) for y in range(3) for z in range(3)}
    rooms["1,1,1"] = Room(room_type=RoomType.EMPTY, faces={**{d: FaceType.WALL for d in Direction}, Direction.POS_X: FaceType.DOOR})
    state = _fresh_state(rooms=rooms)
    assert get_connections(state, (1, 1, 1)) == []


def test_connectivity_seals_the_grid_boundary_regardless_of_door_data():
    """A Door facing off-grid is still sealed -- boundary is positional
    (GDD sec 5), not something a room's own face data can override."""
    rooms = {f"{x},{y},{z}": _empty_room() for x in range(3) for y in range(3) for z in range(3)}
    rooms["2,1,1"] = Room(room_type=RoomType.EMPTY, faces={**{d: FaceType.WALL for d in Direction}, Direction.POS_X: FaceType.DOOR})
    state = _fresh_state(rooms=rooms)
    assert get_connections(state, (2, 1, 1)) == []
