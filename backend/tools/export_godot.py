"""
Writes what the Godot version takes from this project. Run it from the backend
folder after changing a rule or a level:

    python -m tools.export_godot

  godot/data/levels.json            the same level data the web build uses
  godot/tests/golden/replays.json   the same recorded games as the TypeScript
                                    parity test (moves plus hashed answers)
  godot/tests/golden/level-*.json   scripted games with every answer in full,
                                    so a mismatch can be traced to a field
  godot/tests/golden/manifest.json  how many steps a complete run must check

Every answer comes from the real engine. Scenarios are found by a seeded
search, so the output is the same on every run, and the script fails if a
required kind of turn is no longer covered.
"""
import json
import random
from collections.abc import Callable
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from app.core.engine import InvalidMoveError, apply_move
from app.core.models import Axis, Direction, InteractMove, Move, RotateMove, StepMove, VaultState, WaitMove
from app.levels import LEVELS
from app.levels.solutions import SOLUTIONS
from app.main import describe
from tools.export_frontend import _pick, levels_json, replays_json

GODOT = Path(__file__).resolve().parents[2] / "godot"
GOLDEN = GODOT / "tests" / "golden"

ROTATIONS = [RotateMove(axis=a, layer_index=i, clockwise=c) for a in Axis for i in range(3) for c in (True, False)]
STEPS = [StepMove(direction=d) for d in Direction]
SEARCH_GAMES = 1200
SEARCH_LENGTH = 14


def record(level_id: str, name: str, setup: list[Move], moves: list[Move]) -> dict:
    """Plays `setup` silently, then records the full answer to each of `moves`."""
    state = _play(LEVELS[level_id].build(), setup)
    steps = []
    for move in moves:
        step: dict = {"move": move.model_dump(mode="json"), "error": None, "view": None}
        try:
            turn = apply_move(state, move)
            state = turn.state
            step["view"] = describe(state, turn).model_dump(mode="json")
        except InvalidMoveError as error:
            step["error"] = str(error)
        steps.append(step)
    return {"name": name, "setup": [m.model_dump(mode="json") for m in setup], "steps": steps}


def _play(state: VaultState, moves: list[Move]) -> VaultState:
    for move in moves:
        state = apply_move(state, move).state
    return state


def _search(level_id: str, wanted: Callable[[list], bool]) -> list[Move] | None:
    """The shortest of many random games that does what `wanted` asks. A trace is a list of (move, turn)."""
    rng = random.Random(f"{level_id} golden")
    best: list[Move] | None = None
    for _ in range(SEARCH_GAMES):
        state = LEVELS[level_id].build()
        trace: list = []
        for _ in range(SEARCH_LENGTH if best is None else len(best) - 1):
            move = _pick(state, rng)
            try:
                turn = apply_move(state, move)
            except InvalidMoveError:
                continue
            trace.append((move, turn))
            state = turn.state
            if wanted(trace):
                best = [m for m, _ in trace]
                break
            if state.status.value != "in_progress":
                break
        if best is not None and len(best) <= 2:
            break
    return best


def _alarm_raised(trace: list) -> bool:
    return trace[-1][1].events[-1] == "A guard raised the alarm: you lose"


def _guard_in_players_room(trace: list) -> bool:
    state = trace[-1][1].state
    return any(guard.position == state.player_position for guard in state.guards)


def _seen_and_lost(trace: list) -> bool:
    """Lost by sight alone: suspicious first, then alerted from the next room."""
    return _alarm_raised(trace) and not _guard_in_players_room(trace)


def _found_by_guard(trace: list) -> bool:
    return _alarm_raised(trace) and _guard_in_players_room(trace)


def _walked_into_guard(trace: list) -> bool:
    return isinstance(trace[-1][0], StepMove) and "walked into its room" in trace[-1][1].events[-1]


def _calmed_down(trace: list) -> bool:
    return any(event.endswith("is now unaware") for event in trace[-1][1].events)


def _guard_walked_back(trace: list) -> bool:
    """A turn carried a guard off its route, and it took at least two steps to get back on it."""
    final = trace[-1][1].state
    if final.status.value != "in_progress":
        return False
    for start, (move, turn) in enumerate(trace[:-1]):
        if not isinstance(move, RotateMove):
            continue
        for i, guard in enumerate(turn.after_action.guards):
            path = [t.state.guards[i].position for _, t in trace[start:]]
            off_route = [p not in guard.patrol_route for p in [guard.position, *path]]
            if len(path) >= 2 and all(off_route[:-1]) and not off_route[-1]:
                return True
    return False


SEARCHES: dict[str, Callable[[list], bool]] = {
    "loss: seen by a guard": _seen_and_lost,
    "loss: a guard walked in": _found_by_guard,
    "loss: walked into a guard's room": _walked_into_guard,
    "suspicious guard calms down": _calmed_down,
    "guard paths back after a turn": _guard_walked_back,
}


def _illegal_moves(level_id: str, state: VaultState, setup: list[Move]) -> list[dict]:
    """One game per kind of refusal that this position offers."""
    found: dict[str, Move] = {}
    for move in [*STEPS, InteractMove(), RotateMove(axis=Axis.X, layer_index=3, clockwise=True)]:
        try:
            apply_move(state, move)
        except InvalidMoveError as error:
            found.setdefault(_kind(str(error)), move)
    return [record(level_id, f"illegal: {kind}", setup, [move, WaitMove()]) for kind, move in found.items()]


def _kind(message: str) -> str:
    for start, kind in {
        "No open door": "blocked doorway", "Room ": "locked room", "Nothing": "nothing here",
        "The game is over": "game over", "layer_index": "no such layer",
    }.items():
        if message.startswith(start):
            return kind
    raise AssertionError(f"Unknown refusal: {message}")


def _next_to_locked_room(level_id: str) -> list[Move] | None:
    def wanted(trace: list) -> bool:
        state = trace[-1][1].state
        return state.status.value == "in_progress" and _offers_locked_room(state)
    return _search(level_id, wanted)


def _offers_locked_room(state: VaultState) -> bool:
    for move in STEPS:
        try:
            apply_move(state, move)
        except InvalidMoveError as error:
            if str(error).startswith("Room "):
                return True
    return False


def level_games(level_id: str) -> list[dict]:
    solution = SOLUTIONS[level_id]
    start = LEVELS[level_id].build()
    # Three moves in: late enough for the stored face order to have drifted.
    opening = solution[:3]
    games = [record(level_id, "full win, then a move after the end", [], [*solution, WaitMove()])]
    for title, setup in (("start", []), ("three moves in", opening)):
        games += [record(level_id, f"rotation from {title}", setup, [move]) for move in ROTATIONS]
    games += _illegal_moves(level_id, start, [])
    for title, wanted in SEARCHES.items():
        moves = _search(level_id, wanted)
        if moves is not None:
            games.append(record(level_id, title, [], [*moves, WaitMove()]))
    setup = _next_to_locked_room(level_id)
    if setup is not None:
        games += [g for g in _illegal_moves(level_id, _play(start, setup), setup) if "locked" in g["name"]]
    # Long random walks: every step direction, and many turns piled on top of each other.
    rng = random.Random(f"{level_id} walk")
    games += [_walk(level_id, rng) for _ in range(2)]
    return games


def _walk(level_id: str, rng: random.Random, length: int = 20) -> dict:
    state = LEVELS[level_id].build()
    moves: list[Move] = []
    while len(moves) < length and state.status.value == "in_progress":
        steps = [StepMove(direction=d) for d in describe(state).legal_steps]
        move = rng.choice(steps) if steps and rng.random() < 0.5 else _pick(state, rng)
        moves.append(move)
        try:
            state = apply_move(state, move).state
        except InvalidMoveError:
            pass
    return record(level_id, "random walk", [], moves)


def check_coverage(games_by_level: dict[str, list[dict]]) -> None:
    """Fails loudly if the goldens stop covering something the port must prove."""
    games = [g for level in games_by_level.values() for g in level]
    steps = [s for g in games for s in g["steps"]]
    played = [s for s in steps if s["view"]]
    events = [e for s in played for e in s["view"]["events"]]
    names = {g["name"] for g in games}
    missing = [f"step {d.value}" for d in Direction
               if not any(s["move"].get("direction") == d.value for s in played)]
    missing += [e for e in ("Player waited", "Picked up the key", "Picked up the gold",
                            "Escaped with the gold: you win") if e not in events]
    missing += [title for title in SEARCHES if title not in names]
    refusals = {_kind(s["error"]) for s in steps if s["error"]}
    missing += [k for k in ("blocked doorway", "locked room", "nothing here", "game over", "no such layer")
                if k not in refusals]
    if missing:
        raise SystemExit(f"The goldens no longer cover: {', '.join(missing)}")


def _compact(data: object) -> str:
    return json.dumps(data, separators=(",", ":"), ensure_ascii=False)


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def main() -> None:
    # Levels don't depend on each other, and the searches take a while.
    with ProcessPoolExecutor(max_workers=len(LEVELS)) as pool:
        games_by_level = dict(zip(LEVELS, pool.map(level_games, LEVELS)))
    check_coverage(games_by_level)
    replays = replays_json()
    _write(GODOT / "data" / "levels.json", levels_json())
    _write(GOLDEN / "replays.json", replays)

    counts = {"replays.json": sum(len(r["checks"].split()) for r in json.loads(replays))}
    for level_id, games in games_by_level.items():
        start = describe(LEVELS[level_id].build()).model_dump(mode="json")
        lines = ",\n".join(_compact(game) for game in games)
        _write(GOLDEN / f"{level_id}.json",
               f'{{"level_id":"{level_id}","start":{_compact(start)},"games":[\n{lines}\n]}}\n')
        # The opening position is a step too.
        counts[f"{level_id}.json"] = 1 + sum(len(g["steps"]) for g in games)
    _write(GOLDEN / "manifest.json", json.dumps({"steps": counts, "total": sum(counts.values())}, indent=2) + "\n")
    for name, count in counts.items():
        print(f"{name}: {count} steps")
    print(f"total: {sum(counts.values())} steps")


if __name__ == "__main__":
    main()
