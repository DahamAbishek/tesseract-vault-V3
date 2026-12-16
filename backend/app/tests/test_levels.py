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
    StepMove,
    WaitMove,
)
from app.levels import LEVELS
from app.levels.solutions import SOLUTIONS


@pytest.mark.parametrize("level_id", list(LEVELS))
def test_level_builds_a_valid_state(level_id):
    state = LEVELS[level_id].build()
    assert len(state.rooms) == 27
    assert state.status == GameStatus.IN_PROGRESS
    assert state.player_position == state.exit_position  # start on the entrance


@pytest.mark.parametrize("level_id, turns", [("level-01", 5), ("level-02", 10), ("level-03", 11), ("level-04", 14)])
def test_known_solution_wins(level_id, turns):
    """The lengths are the shortest possible, checked by exhaustive search when each layout was chosen."""
    state = LEVELS[level_id].build()
    for move in SOLUTIONS[level_id]:
        assert state.status == GameStatus.IN_PROGRESS
        state = apply_move(state, move).state
    assert state.status == GameStatus.WON
    assert state.turn_count == turns


def test_level_01_objective_is_sealed_at_the_start():
    """Level 1 must need at least one rotation: the objective room starts with
    no door that lines up with a neighbor."""
    state = LEVELS["level-01"].build()
    assert get_connections(state, (0, 2, 2)) == []


def test_level_01_rejects_walking_through_walls():
    state = LEVELS["level-01"].build()
    with pytest.raises(InvalidMoveError):
        apply_move(state, StepMove(direction=Direction.POS_Y))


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
