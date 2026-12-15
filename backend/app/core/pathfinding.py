"""
Graph search over the Vault's current connectivity (GDD sections 7, 8, 9).

Does triple duty across the project: player pathing / optimal-solution
scoring, guard patrol-route repair after a rotation, and level-authoring
validation (confirming a level is solvable, including a legal final exit
alignment).

Implemented so far: shortest paths over the CURRENT connectivity graph,
used for guard patrol-route repair. The optimal-solution ("par") solver
lands later.

The graph is never cached: edges come from matrix.get_connections() on
every call, because any rotation can rewire it (GDD sec 4/12).
"""
from collections import deque

from app.core.matrix import get_connections
from app.core.models import Coordinate, VaultState


def shortest_path(state: VaultState, start: Coordinate, goal: Coordinate) -> list[Coordinate] | None:
    """
    Breadth-first search from `start` to `goal` through currently-aligned
    doors. Returns the path including both endpoints, [start] if they are
    equal, or None if the goal is unreachable right now.

    Neighbors are visited in get_connections() order, which follows the
    room's face order, so ties between equal-length paths resolve the same
    way every time. Guards are therefore deterministic, which keeps levels
    and tests reproducible.
    """
    if start == goal:
        return [start]

    came_from: dict[Coordinate, Coordinate] = {}
    frontier: deque[Coordinate] = deque([start])
    seen = {start}

    while frontier:
        current = frontier.popleft()
        for nxt in get_connections(state, current):
            if nxt in seen:
                continue
            seen.add(nxt)
            came_from[nxt] = current
            if nxt == goal:
                path = [goal]
                while path[-1] != start:
                    path.append(came_from[path[-1]])
                return path[::-1]
            frontier.append(nxt)
    return None


def next_step_toward(state: VaultState, start: Coordinate, goal: Coordinate) -> Coordinate | None:
    """
    The first cell to move into on a shortest path from `start` to `goal`.
    Returns None if already there or if the goal is unreachable (a guard in
    that situation is "stranded" and holds position, GDD sec 7).
    """
    path = shortest_path(state, start, goal)
    if path is None or len(path) < 2:
        return None
    return path[1]
