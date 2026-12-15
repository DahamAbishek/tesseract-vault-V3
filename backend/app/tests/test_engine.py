"""
Test suite for core/engine.py -- one full turn of the game loop: player
actions, win/loss, guard patrols (including route repair) and detection.
"""
import pytest

from app.core.engine import GameOverError, InvalidMoveError, apply_move, can_interact, legal_steps, visible_cells
from app.core.matrix import rotate_layer
from app.core.models import (
    Axis,
    DetectionState,
    Direction,
    GameStatus,
    InteractMove,
    RoomType,
    RotateMove,
    StepMove,
    WaitMove,
)
from app.tests.factories import corridor, guard, make_state, set_type, walled_rooms

STEP_PX = StepMove(direction=Direction.POS_X)
STEP_NX = StepMove(direction=Direction.NEG_X)
WAIT = WaitMove()


# --- player actions --------------------------------------------------------------

def test_step_through_an_aligned_door_moves_the_player_and_counts_the_turn():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    result = apply_move(make_state(rooms), STEP_PX)
    assert result.state.player_position == (1, 0, 0)
    assert result.state.turn_count == 1


def test_player_faces_the_way_they_step_but_not_when_climbing():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (0, 0, 1), (0, 1, 1))
    state = apply_move(make_state(rooms), StepMove(direction=Direction.POS_Z)).state
    assert state.player_facing == Direction.POS_Z
    state = apply_move(state, StepMove(direction=Direction.POS_Y)).state
    assert state.player_facing == Direction.POS_Z


def test_step_into_a_wall_is_rejected_and_leaves_state_untouched():
    state = make_state()
    with pytest.raises(InvalidMoveError):
        apply_move(state, STEP_PX)
    assert state.player_position == (0, 0, 0)
    assert state.turn_count == 0


def test_step_off_the_grid_is_rejected():
    with pytest.raises(InvalidMoveError):
        apply_move(make_state(), STEP_NX)


def test_step_into_a_locked_room_is_rejected():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    set_type(rooms, (1, 0, 0), RoomType.LOCKED, locked=True)
    with pytest.raises(InvalidMoveError, match="locked"):
        apply_move(make_state(rooms), STEP_PX)


def test_rotate_move_turns_the_layer():
    rooms = walled_rooms()
    result = apply_move(make_state(rooms, player=(2, 2, 2)), RotateMove(axis=Axis.X, layer_index=2, clockwise=True))
    assert result.state.player_position == (2, 0, 2)  # same transform matrix.py tests prove


def test_wait_only_advances_the_turn():
    result = apply_move(make_state(), WAIT)
    assert result.state.player_position == (0, 0, 0)
    assert result.state.turn_count == 1


def test_interact_picks_up_the_objective():
    rooms = walled_rooms()
    set_type(rooms, (1, 1, 1), RoomType.OBJECTIVE)
    result = apply_move(make_state(rooms, player=(1, 1, 1)), InteractMove())
    assert result.state.has_objective


def test_interact_with_nothing_here_is_rejected():
    with pytest.raises(InvalidMoveError):
        apply_move(make_state(), InteractMove())


def test_key_opens_a_locked_room():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    set_type(rooms, (0, 0, 0), RoomType.EMPTY, has_key=True)
    set_type(rooms, (1, 0, 0), RoomType.OBJECTIVE, locked=True)
    state = make_state(rooms, exit_position=(2, 2, 2), exit_face=Direction.POS_X)
    assert legal_steps(state) == []

    result = apply_move(state, InteractMove())
    assert result.events[0] == "Picked up the key"
    assert result.state.has_key and not result.state.has_objective
    assert not can_interact(result.state)
    assert legal_steps(result.state) == [Direction.POS_X]

    inside = apply_move(result.state, StepMove(direction=Direction.POS_X)).state
    assert apply_move(inside, InteractMove()).state.has_objective


def test_key_moves_with_its_room():
    rooms = walled_rooms()
    set_type(rooms, (2, 2, 2), RoomType.EMPTY, has_key=True)
    state = make_state(rooms)
    turned = apply_move(state, RotateMove(axis=Axis.X, layer_index=2, clockwise=True)).state
    assert [key for key, room in turned.rooms.items() if room.has_key] == ["2,0,2"]


def test_interact_twice_on_the_objective_is_rejected():
    rooms = walled_rooms()
    set_type(rooms, (1, 1, 1), RoomType.OBJECTIVE)
    state = make_state(rooms, player=(1, 1, 1), has_objective=True)
    with pytest.raises(InvalidMoveError):
        apply_move(state, InteractMove())


def test_legal_steps_lists_open_unlocked_doors_only():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    corridor(rooms, (0, 0, 0), (0, 0, 1))
    set_type(rooms, (0, 0, 1), RoomType.LOCKED, locked=True)
    assert legal_steps(make_state(rooms)) == [Direction.POS_X]


def test_nothing_is_offered_once_the_game_is_over():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    set_type(rooms, (0, 0, 0), RoomType.OBJECTIVE)
    assert can_interact(make_state(rooms))
    over = make_state(rooms, status=GameStatus.LOST)
    assert legal_steps(over) == []
    assert not can_interact(over)


# --- win / loss ------------------------------------------------------------------------

def test_reaching_the_exit_with_the_objective_wins():
    rooms = walled_rooms()
    corridor(rooms, (1, 0, 0), (0, 0, 0))
    state = make_state(rooms, player=(1, 0, 0), has_objective=True)
    assert apply_move(state, STEP_NX).state.status == GameStatus.WON


def test_reaching_the_exit_without_the_objective_does_not_win():
    rooms = walled_rooms()
    corridor(rooms, (1, 0, 0), (0, 0, 0))
    state = make_state(rooms, player=(1, 0, 0))
    assert apply_move(state, STEP_NX).state.status == GameStatus.IN_PROGRESS


def test_moves_after_the_game_ends_are_rejected():
    with pytest.raises(GameOverError):
        apply_move(make_state(status=GameStatus.WON), WAIT)


def test_walking_into_a_guards_room_is_an_instant_loss():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    g = guard(position=(1, 0, 0), facing=Direction.POS_Z)  # looking away
    result = apply_move(make_state(rooms, guards=[g]), STEP_PX)
    assert result.state.status == GameStatus.LOST
    assert result.state.guards[0].detection == DetectionState.ALERTED


def test_win_is_checked_before_guards_act():
    """Escaping on the same turn a guard would have spotted you still wins."""
    rooms = walled_rooms()
    corridor(rooms, (1, 0, 0), (0, 0, 0), (0, 0, 1))
    g = guard(position=(0, 0, 1), facing=Direction.NEG_Z, route=[(0, 0, 1), (0, 0, 0)])
    state = make_state(rooms, player=(1, 0, 0), guards=[g], has_objective=True)
    assert apply_move(state, STEP_NX).state.status == GameStatus.WON


# --- guard patrol ------------------------------------------------------------------------

def test_guard_walks_its_route_back_and_forth():
    rooms = walled_rooms()
    corridor(rooms, (2, 2, 0), (2, 2, 1), (2, 2, 2))
    g = guard(position=(2, 2, 0), facing=Direction.POS_Z, route=[(2, 2, 0), (2, 2, 2)])
    state = make_state(rooms, guards=[g])

    positions = []
    for _ in range(5):
        state = apply_move(state, WAIT).state
        positions.append(state.guards[0].position)
    assert positions == [(2, 2, 1), (2, 2, 2), (2, 2, 1), (2, 2, 0), (2, 2, 1)]


def test_after_action_shows_the_rotation_before_guards_respond():
    """The middle beat of a turn: guards have ridden the layer but not walked yet."""
    rooms = walled_rooms()
    corridor(rooms, (2, 2, 2), (2, 2, 1))
    g = guard(position=(2, 2, 2), facing=Direction.NEG_Z, route=[(2, 2, 2), (2, 2, 1)])
    start = make_state(rooms, guards=[g])
    move = RotateMove(axis=Axis.X, layer_index=2, clockwise=True)

    result = apply_move(start, move)
    assert result.after_action == rotate_layer(start, Axis.X, 2, True)
    assert result.after_action.turn_count == 0
    assert result.state.turn_count == 1


def test_guard_faces_the_way_it_walked():
    rooms = walled_rooms()
    corridor(rooms, (2, 2, 0), (2, 2, 1))
    g = guard(position=(2, 2, 0), facing=Direction.NEG_X, route=[(2, 2, 0), (2, 2, 1)])
    moved = apply_move(make_state(rooms, guards=[g]), WAIT).state.guards[0]
    assert moved.facing == Direction.POS_Z


def test_stationary_guard_stays_put():
    g = guard(position=(2, 2, 2), route=[(2, 2, 2)])
    assert apply_move(make_state(guards=[g]), WAIT).state.guards[0].position == (2, 2, 2)


def test_guard_with_no_path_is_stranded_until_one_opens():
    """No door between the guard and its next waypoint: it holds position."""
    g = guard(position=(2, 2, 0), route=[(2, 2, 0), (2, 2, 1)])
    state = apply_move(make_state(guards=[g]), WAIT).state
    assert state.guards[0].position == (2, 2, 0)


def test_guard_carried_off_its_route_by_a_rotation_paths_back():
    """
    Route repair (GDD sec 7): the guard's cell rotates away, carrying it.
    Its waypoints are world positions, so it walks back toward them along
    whatever connectivity now exists.
    """
    rooms = walled_rooms()
    # Ring of doors around the y=2 layer, so the guard can walk back from
    # wherever the turn drops it.
    corridor(rooms, (0, 2, 0), (1, 2, 0), (2, 2, 0), (2, 2, 1), (2, 2, 2), (1, 2, 2), (0, 2, 2), (0, 2, 1), (0, 2, 0))
    g = guard(position=(0, 2, 0), facing=Direction.POS_X, route=[(0, 2, 0), (1, 2, 0)])
    state = make_state(rooms, player=(1, 0, 1), guards=[g])

    state = apply_move(state, RotateMove(axis=Axis.Y, layer_index=2, clockwise=True)).state
    carried_to = state.guards[0].position
    assert carried_to not in [(0, 2, 0), (1, 2, 0)]  # knocked off its beat...

    for _ in range(4):
        state = apply_move(state, WAIT).state
    assert state.guards[0].position in [(0, 2, 0), (1, 2, 0)]  # ...and back on it


def test_rotation_carries_a_guards_facing():
    g = guard(position=(2, 2, 2), facing=Direction.POS_X)
    state = apply_move(make_state(guards=[g]), RotateMove(axis=Axis.Y, layer_index=2, clockwise=True)).state
    assert state.guards[0].facing == Direction.NEG_Z


@pytest.mark.parametrize("axis", list(Axis))
@pytest.mark.parametrize("clockwise", [True, False])
@pytest.mark.parametrize("facing", [Direction.POS_X, Direction.NEG_X, Direction.POS_Z, Direction.NEG_Z])
def test_guards_never_look_at_the_floor_or_ceiling_after_a_turn(axis, clockwise, facing):
    g = guard(position=(2, 2, 2), facing=facing)
    state = apply_move(make_state(guards=[g]), RotateMove(axis=axis, layer_index=2, clockwise=clockwise)).state
    assert state.guards[0].facing not in (Direction.POS_Y, Direction.NEG_Y)


def test_climbing_to_another_floor_leaves_a_guard_looking_level():
    rooms = walled_rooms()
    corridor(rooms, (2, 2, 2), (2, 1, 2))
    g = guard(position=(2, 2, 2), facing=Direction.NEG_X, route=[(2, 2, 2), (2, 1, 2)])
    moved = apply_move(make_state(rooms, guards=[g]), WAIT).state.guards[0]
    assert moved.position == (2, 1, 2)
    assert moved.facing == Direction.NEG_X


# --- vision & detection ---------------------------------------------------------------------

def test_guard_sees_through_an_aligned_door_it_is_facing():
    rooms = walled_rooms()
    corridor(rooms, (1, 1, 1), (2, 1, 1))
    state = make_state(rooms)
    assert visible_cells(state, guard(position=(1, 1, 1), facing=Direction.POS_X)) == {(1, 1, 1), (2, 1, 1)}


def test_guard_does_not_see_behind_itself_or_through_walls():
    rooms = walled_rooms()
    corridor(rooms, (1, 1, 1), (2, 1, 1))
    state = make_state(rooms)
    assert visible_cells(state, guard(position=(1, 1, 1), facing=Direction.NEG_X)) == {(1, 1, 1)}


def _watched_state(**overrides):
    """Player at (0,0,0); a stationary guard next door looking straight at them."""
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    g = guard(position=(1, 0, 0), facing=Direction.NEG_X)
    return make_state(rooms, guards=[g], **overrides)


def test_seen_once_makes_a_guard_suspicious():
    state = apply_move(_watched_state(), WAIT).state
    assert state.guards[0].detection == DetectionState.SUSPICIOUS
    assert state.status == GameStatus.IN_PROGRESS


def test_seen_twice_in_a_row_is_alerted_and_loses():
    state = apply_move(_watched_state(), WAIT).state
    state = apply_move(state, WAIT).state
    assert state.guards[0].detection == DetectionState.ALERTED
    assert state.status == GameStatus.LOST


def test_suspicion_cools_down_when_out_of_sight():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    g = guard(position=(1, 0, 0), facing=Direction.POS_Z).model_copy(update={"detection": DetectionState.SUSPICIOUS})
    state = apply_move(make_state(rooms, guards=[g]), WAIT).state
    assert state.guards[0].detection == DetectionState.UNAWARE


def test_rotating_a_door_out_of_alignment_breaks_line_of_sight():
    """The core stealth move: turn a layer so the guard's door no longer lines up."""
    state = _watched_state()
    # Turning the x=1 layer carries the guard's room and reorients its doors.
    state = apply_move(state, RotateMove(axis=Axis.X, layer_index=1, clockwise=True)).state
    assert state.guards[0].detection == DetectionState.UNAWARE
