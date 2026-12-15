"""
Test suite for core/pathfinding.py: shortest paths over the CURRENT
connectivity graph (used for guard patrol-route repair, GDD sec 7).
"""
from app.core.pathfinding import next_step_toward, shortest_path
from app.tests.factories import corridor, make_state, walled_rooms


def test_path_to_self_is_just_the_start():
    assert shortest_path(make_state(), (1, 1, 1), (1, 1, 1)) == [(1, 1, 1)]


def test_path_follows_aligned_doors():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0), (1, 1, 0), (1, 1, 1))
    assert shortest_path(make_state(rooms), (0, 0, 0), (1, 1, 1)) == [
        (0, 0, 0), (1, 0, 0), (1, 1, 0), (1, 1, 1),
    ]


def test_path_prefers_the_shortest_route():
    rooms = walled_rooms()
    # Long way round and a direct door: BFS must take the direct one.
    corridor(rooms, (0, 0, 0), (0, 0, 1), (1, 0, 1), (1, 0, 0))
    corridor(rooms, (0, 0, 0), (1, 0, 0))
    assert shortest_path(make_state(rooms), (0, 0, 0), (1, 0, 0)) == [(0, 0, 0), (1, 0, 0)]


def test_unreachable_goal_returns_none():
    assert shortest_path(make_state(), (0, 0, 0), (2, 2, 2)) is None


def test_next_step_toward():
    rooms = walled_rooms()
    corridor(rooms, (0, 0, 0), (1, 0, 0), (2, 0, 0))
    state = make_state(rooms)
    assert next_step_toward(state, (0, 0, 0), (2, 0, 0)) == (1, 0, 0)
    assert next_step_toward(state, (2, 0, 0), (2, 0, 0)) is None
    assert next_step_toward(state, (0, 0, 0), (2, 2, 2)) is None
