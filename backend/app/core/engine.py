"""
Turn resolution: the game loop (GDD sec 6, 7, 8).

One call to apply_move() is one full turn:

  1. The player's action (Rotate / Step / Wait / Interact). An illegal
     action raises InvalidMoveError and consumes NO turn: the state is
     unchanged.
  2. Same-room check: walking into a guard's room is an instant alert, so
     the player can't slip past by stepping in just before the guard leaves.
  3. Win check: standing on the exit while carrying the objective ends the
     game before the guards act.
  4. Each guard takes one patrol step (with route repair via pathfinding),
     then updates its detection state from what it can now see.
  5. Loss check (any guard Alerted), then the turn counter advances.

Like matrix.rotate_layer(), this is pure: it never mutates a state, it
returns a new one. That keeps it trivial to test, and undo/replay later is
just a list of states.
"""
from dataclasses import dataclass, field

from app.core.matrix import (
    direction_between,
    get_connections,
    neighbor_coordinate,
    rotate_layer,
)
from app.core.models import (
    Coordinate,
    DetectionState,
    Direction,
    GameStatus,
    Guard,
    InteractMove,
    Move,
    RoomType,
    RotateMove,
    StepMove,
    VaultState,
    WaitMove,
    coord_to_key,
)
from app.core.pathfinding import next_step_toward


class InvalidMoveError(ValueError):
    """The requested action isn't legal in the current state. No turn is consumed."""


class GameOverError(InvalidMoveError):
    """A move was sent after the game already ended."""


@dataclass
class TurnResult:
    state: VaultState
    # The vault right after the player's action, before any guard responded.
    # A turn has two visible beats (player, then guards). Clients animate
    # previous state -> after_action -> state instead of deriving the middle.
    after_action: VaultState
    # Human-readable log of what happened this turn, in order. Handy for a
    # UI message feed. Animation should compare states, not parse these.
    events: list[str] = field(default_factory=list)


# --- vision (GDD sec 7, v1 graph-based model) --------------------------------

def visible_cells(state: VaultState, guard: Guard) -> set[Coordinate]:
    """
    What a guard can see: its own room, plus the room through its facing
    face if that face is currently a connected (doubly-aligned) door.
    Deliberately exactly as complex as the connectivity graph; raycast
    vision cones are a stretch goal.
    """
    seen = {guard.position}
    ahead = neighbor_coordinate(guard.position, guard.facing)
    if ahead in get_connections(state, guard.position):
        seen.add(ahead)
    return seen


def _escalate(level: DetectionState) -> DetectionState:
    if level == DetectionState.UNAWARE:
        return DetectionState.SUSPICIOUS
    return DetectionState.ALERTED


def _update_detection(state: VaultState, guard: Guard) -> DetectionState:
    """
    Escalate one level for each turn the player is in view. Being in the
    guard's own room is an instant alert. Out of view, Suspicious cools
    back to Unaware.
    """
    if state.player_position == guard.position:
        return DetectionState.ALERTED
    if state.player_position in visible_cells(state, guard):
        return _escalate(guard.detection)
    if guard.detection == DetectionState.SUSPICIOUS:
        return DetectionState.UNAWARE
    return guard.detection


def guard_sight(state: VaultState) -> dict[str, list[Coordinate]]:
    """The cells each guard can see right now, by guard_id, for clients to show."""
    return {guard.guard_id: sorted(visible_cells(state, guard)) for guard in state.guards}


# --- guard movement ------------------------------------------------------------

def _patrol_step(state: VaultState, guard: Guard) -> Guard:
    """
    Advance a guard one step along its patrol route.

    The guard heads for patrol_route[route_index]. On arrival it moves on to
    the next waypoint (cyclic). It moves along a shortest path over the
    CURRENT connectivity, so a guard carried off its beat by a rotation
    walks back. If no path exists it is stranded and holds position until
    one opens up. A step also turns the guard to face where it went.
    """
    route = guard.patrol_route
    if len(route) < 2:
        return guard  # stationary sentry

    index = guard.route_index % len(route)
    if guard.position == route[index]:
        index = (index + 1) % len(route)

    nxt = next_step_toward(state, guard.position, route[index])
    if nxt is None:
        return guard.model_copy(update={"route_index": index})  # stranded

    return guard.model_copy(update={
        "position": nxt,
        "facing": direction_between(guard.position, nxt),
        "route_index": index,
    })


# --- player actions --------------------------------------------------------------

def _blocked_reason(state: VaultState, direction: Direction) -> str | None:
    """Why the player can't step in `direction` right now, or None if they can."""
    here = state.player_position
    target = neighbor_coordinate(here, direction)
    if target not in get_connections(state, here):
        return f"No open door toward {direction.value} from {here}"
    if state.rooms[coord_to_key(target)].locked and not state.has_key:
        return f"Room {target} is locked"
    return None


def legal_steps(state: VaultState) -> list[Direction]:
    """
    Directions the player may step in right now. Sent to clients so they can
    enable controls without working out connectivity themselves. Says nothing
    about safety: a step into a guard's room is legal, and loses.
    """
    if state.status != GameStatus.IN_PROGRESS:
        return []
    return [d for d in Direction if _blocked_reason(state, d) is None]


def can_interact(state: VaultState) -> bool:
    """Whether Interact would do something in the player's current room."""
    if state.status != GameStatus.IN_PROGRESS:
        return False
    room = state.rooms[coord_to_key(state.player_position)]
    return room.has_key or (room.room_type == RoomType.OBJECTIVE and not state.has_objective)


def _apply_player_action(state: VaultState, move: Move, events: list[str]) -> VaultState:
    if isinstance(move, RotateMove):
        if move.layer_index not in (0, 1, 2):
            raise InvalidMoveError(f"layer_index must be 0, 1 or 2, got {move.layer_index}")
        events.append(
            f"Rotated {move.axis.value}-layer {move.layer_index} "
            f"{'clockwise' if move.clockwise else 'counter-clockwise'}"
        )
        return rotate_layer(state, move.axis, move.layer_index, move.clockwise)

    if isinstance(move, StepMove):
        blocked = _blocked_reason(state, move.direction)
        if blocked is not None:
            raise InvalidMoveError(blocked)
        target = neighbor_coordinate(state.player_position, move.direction)
        events.append(f"Player moved to {target}")
        facing = state.player_facing
        # Climbing through the floor or ceiling doesn't change which way they face.
        if move.direction not in (Direction.POS_Y, Direction.NEG_Y):
            facing = move.direction
        return state.model_copy(update={"player_position": target, "player_facing": facing})

    if isinstance(move, WaitMove):
        events.append("Player waited")
        return state

    if isinstance(move, InteractMove):
        if not can_interact(state):
            raise InvalidMoveError("Nothing to interact with here")
        here = coord_to_key(state.player_position)
        room = state.rooms[here]
        if room.has_key:
            events.append("Picked up the key")
            rooms = {**state.rooms, here: room.model_copy(update={"has_key": False})}
            return state.model_copy(update={"rooms": rooms, "has_key": True})
        events.append("Picked up the gold")
        return state.model_copy(update={"has_objective": True})

    raise InvalidMoveError(f"Unknown move: {move!r}")  # pragma: no cover


# --- the turn ----------------------------------------------------------------------

def apply_move(state: VaultState, move: Move) -> TurnResult:
    """Resolve one full turn. See the module docstring for the order of steps."""
    if state.status != GameStatus.IN_PROGRESS:
        raise GameOverError(f"The game is over ({state.status.value})")

    events: list[str] = []
    state = after_action = _apply_player_action(state, move, events)

    # Walking into a guard's room is an instant alert, before guards move.
    for guard in state.guards:
        if guard.position == state.player_position:
            events.append(f"{guard.guard_id} is alerted: you walked into its room")
            alerted = [
                g.model_copy(update={"detection": DetectionState.ALERTED}) if g.guard_id == guard.guard_id else g
                for g in state.guards
            ]
            return _finish(state.model_copy(update={"guards": alerted, "status": GameStatus.LOST}), after_action, events)

    if state.has_objective and state.player_position == state.exit_position:
        events.append("Escaped with the gold: you win")
        return _finish(state.model_copy(update={"status": GameStatus.WON}), after_action, events)

    # Guards move first, then look. Each guard looks at the post-move world.
    moved = [_patrol_step(state, g) for g in state.guards]
    state = state.model_copy(update={"guards": moved})

    new_guards = []
    for guard in state.guards:
        level = _update_detection(state, guard)
        if level != guard.detection:
            events.append(f"{guard.guard_id} is now {level.value}")
        new_guards.append(guard.model_copy(update={"detection": level}))
    state = state.model_copy(update={"guards": new_guards})

    if any(g.detection == DetectionState.ALERTED for g in state.guards):
        events.append("A guard raised the alarm: you lose")
        state = state.model_copy(update={"status": GameStatus.LOST})

    return _finish(state, after_action, events)


def _finish(state: VaultState, after_action: VaultState, events: list[str]) -> TurnResult:
    return TurnResult(
        state=state.model_copy(update={"turn_count": state.turn_count + 1}),
        after_action=after_action,
        events=events,
    )
