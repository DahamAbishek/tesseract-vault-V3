"""
Level sanity checks (GDD sec 9): every registered level builds a valid
VaultState and can actually be won, but not without turning a layer.
"""
import pytest

from app.core.engine import InvalidMoveError, apply_move
from app.core.matrix import get_connections, rotate_layer
from app.core.models import (
    Axis,
    Direction,
    GameStatus,
    InteractMove,
    RoomType,
    RotateMove,
    StepMove,
    WaitMove,
)
from app.levels import LEVELS


@pytest.mark.parametrize("level_id", list(LEVELS))
def test_level_builds_a_valid_state(level_id):
    state = LEVELS[level_id].build()
    assert len(state.rooms) == 27
    assert state.status == GameStatus.IN_PROGRESS
    assert state.player_position == state.exit_position  # start on the entrance


def test_level_01_known_solution_wins():
    """
    A shortest solution found by brute-force search over all moves. It turns
    the objective room onto the exit cell rather than walking there: a
    legal consequence of the exit belonging to the shell, not to a room.
    """
    state = LEVELS["level-01"].build()
    solution = [
        StepMove(direction=Direction.POS_X),
        RotateMove(axis=Axis.Y, layer_index=2, clockwise=False),
        RotateMove(axis=Axis.X, layer_index=0, clockwise=False),
        StepMove(direction=Direction.NEG_X),
        InteractMove(),
    ]
    for move in solution:
        state = apply_move(state, move).state
    assert state.status == GameStatus.WON


def test_level_01_objective_is_sealed_at_the_start():
    """Level 1 must need at least one rotation: the objective room starts with
    no door that lines up with a neighbor."""
    state = LEVELS["level-01"].build()
    assert get_connections(state, (0, 2, 2)) == []


def test_level_01_rejects_walking_through_walls():
    state = LEVELS["level-01"].build()
    with pytest.raises(InvalidMoveError):
        apply_move(state, StepMove(direction=Direction.POS_Y))


def test_level_02_known_solution_wins():
    """The 10-turn solution the layout was chosen for."""
    state = LEVELS["level-02"].build()
    solution = [
        RotateMove(axis=Axis.X, layer_index=1, clockwise=False),
        StepMove(direction=Direction.NEG_X),
        RotateMove(axis=Axis.Y, layer_index=0, clockwise=True),
        RotateMove(axis=Axis.X, layer_index=1, clockwise=True),
        StepMove(direction=Direction.NEG_X),
        StepMove(direction=Direction.POS_Y),
        InteractMove(),
        StepMove(direction=Direction.NEG_Y),
        StepMove(direction=Direction.POS_X),
        StepMove(direction=Direction.POS_Z),
    ]
    for move in solution:
        assert state.status == GameStatus.IN_PROGRESS
        state = apply_move(state, move).state
    assert state.status == GameStatus.WON


def test_level_03_known_solution_wins():
    """The 11-turn solution the layout was chosen for. The last move rides a layer onto the exit."""
    state = LEVELS["level-03"].build()
    solution = [
        StepMove(direction=Direction.POS_Z),
        StepMove(direction=Direction.POS_Z),
        RotateMove(axis=Axis.Z, layer_index=1, clockwise=False),
        StepMove(direction=Direction.NEG_Z),
        StepMove(direction=Direction.NEG_X),
        StepMove(direction=Direction.NEG_Y),
        InteractMove(),
        StepMove(direction=Direction.POS_Y),
        StepMove(direction=Direction.POS_X),
        StepMove(direction=Direction.POS_Z),
        RotateMove(axis=Axis.X, layer_index=2, clockwise=False),
    ]
    for move in solution:
        assert state.status == GameStatus.IN_PROGRESS
        state = apply_move(state, move).state
    assert state.status == GameStatus.WON


def test_level_04_known_solution_wins():
    """The 14-turn solution the layout was chosen for: the key first, then the gold."""
    state = LEVELS["level-04"].build()
    solution = [
        StepMove(direction=Direction.NEG_Y),
        RotateMove(axis=Axis.Z, layer_index=2, clockwise=False),
        RotateMove(axis=Axis.X, layer_index=0, clockwise=True),
        StepMove(direction=Direction.NEG_X),
        InteractMove(),
        RotateMove(axis=Axis.Z, layer_index=1, clockwise=True),
        RotateMove(axis=Axis.X, layer_index=1, clockwise=False),
        StepMove(direction=Direction.POS_X),
        StepMove(direction=Direction.NEG_Y),
        StepMove(direction=Direction.NEG_Z),
        InteractMove(),
        StepMove(direction=Direction.POS_Z),
        StepMove(direction=Direction.POS_Y),
        StepMove(direction=Direction.NEG_X),
    ]
    for move in solution:
        assert state.status == GameStatus.IN_PROGRESS
        state = apply_move(state, move).state
    assert state.status == GameStatus.WON


def test_level_04_gold_room_is_locked_and_the_key_is_elsewhere():
    rooms = LEVELS["level-04"].build().rooms
    assert rooms["1,1,1"].locked and rooms["1,1,1"].room_type == RoomType.OBJECTIVE
    assert [key for key, room in rooms.items() if room.has_key] == ["0,2,0"]


def test_level_02_gold_can_never_be_turned_onto_the_exit():
    """It sits in the center room, which no layer turn moves."""
    state = LEVELS["level-02"].build()
    assert state.rooms["1,1,1"].room_type == RoomType.OBJECTIVE
    for axis in Axis:
        for layer in range(3):
            assert rotate_layer(state, axis, layer, True).rooms["1,1,1"].room_type == RoomType.OBJECTIVE


@pytest.mark.parametrize("level_id", list(LEVELS))
def test_level_cannot_be_won_without_turning_a_layer(level_id):
    """Exhaustive: explore every state reachable by stepping, waiting and grabbing."""
    moves = [StepMove(direction=d) for d in Direction] + [WaitMove(), InteractMove()]

    def key(state):
        return state.player_position, state.has_objective, state.has_key, tuple(
            (g.position, g.facing, g.route_index, g.detection) for g in state.guards
        )

    frontier = [LEVELS[level_id].build()]
    seen = {key(frontier[0])}
    while frontier:
        state = frontier.pop()
        for move in moves:
            try:
                after = apply_move(state, move).state
            except InvalidMoveError:
                continue
            assert after.status != GameStatus.WON
            if after.status == GameStatus.IN_PROGRESS and key(after) not in seen:
                seen.add(key(after))
                frontier.append(after)


@pytest.mark.parametrize("level_id", list(LEVELS))
def test_guards_start_out_looking_level(level_id):
    for guard in LEVELS[level_id].build().guards:
        assert guard.facing not in (Direction.POS_Y, Direction.NEG_Y)


@pytest.mark.parametrize("level_id", list(LEVELS))
def test_every_patrol_can_be_walked_from_the_start(level_id):
    state = LEVELS[level_id].build()
    for guard in state.guards:
        assert guard.position == guard.patrol_route[0]
        for here, there in zip(guard.patrol_route, guard.patrol_route[1:] + guard.patrol_route[:1]):
            assert there in get_connections(state, here)
