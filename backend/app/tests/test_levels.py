"""
Level sanity checks (GDD sec 9): every registered level builds a valid
VaultState, and level 1 can actually be won.
"""
import pytest

from app.core.engine import InvalidMoveError, apply_move
from app.core.models import Axis, Direction, GameStatus, InteractMove, RotateMove, StepMove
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
    from app.core.matrix import get_connections

    state = LEVELS["level-01"].build()
    assert get_connections(state, (0, 2, 2)) == []


def test_level_01_rejects_walking_through_walls():
    state = LEVELS["level-01"].build()
    with pytest.raises(InvalidMoveError):
        apply_move(state, StepMove(direction=Direction.POS_Y))
