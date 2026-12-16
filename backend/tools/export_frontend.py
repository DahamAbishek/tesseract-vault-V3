"""
Writes the two files the frontend takes from this project. Run it from the
backend folder after changing a rule or a level:

    python -m tools.export_frontend

  frontend/src/engine/levels.json   every level's starting state
  frontend/tests/replays.json       recorded games, to check that the
                                    TypeScript engine plays exactly like this one

A replay stores the moves and, for each one, a short hash of the full answer
this engine gave (or of its error message). `--games 5000 --out some.json`
records a bigger batch without touching the committed files.
"""
import argparse
import hashlib
import json
import random
from pathlib import Path

from app.core.engine import InvalidMoveError, TurnResult, apply_move
from app.core.models import (
    Axis,
    Direction,
    GameStatus,
    InteractMove,
    Move,
    RotateMove,
    StepMove,
    VaultState,
    WaitMove,
)
from app.levels import LEVELS
from app.levels.solutions import SOLUTIONS
from app.main import describe

FRONTEND = Path(__file__).resolve().parents[2] / "frontend"
LEVELS_FILE = FRONTEND / "src" / "engine" / "levels.json"
REPLAYS_FILE = FRONTEND / "tests" / "replays.json"
GAMES = 120

ALL_MOVES: list[Move] = [
    *(StepMove(direction=d) for d in Direction),
    WaitMove(),
    InteractMove(),
    *(RotateMove(axis=a, layer_index=i, clockwise=c) for a in Axis for i in range(3) for c in (True, False)),
]


def levels_json() -> str:
    levels = [
        {"level_id": info.level_id, "name": info.name, "start": info.build().model_dump(mode="json")}
        for info in LEVELS.values()
    ]
    # One level per line keeps the file small but still gives readable diffs.
    return "[\n" + ",\n".join(_compact(level) for level in levels) + "\n]\n"


def _compact(data: object) -> str:
    """The same text JavaScript's JSON.stringify gives."""
    return json.dumps(data, separators=(",", ":"), ensure_ascii=False)


def _check(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()[:8]


def _check_view(state: VaultState, turn: TurnResult | None = None) -> str:
    return _check(_compact(describe(state, turn).model_dump(mode="json")))


def _write_move(move: Move) -> str:
    if isinstance(move, StepMove):
        return move.direction.value
    if isinstance(move, RotateMove):
        return f"{move.axis.value}{move.layer_index}{'+' if move.clockwise else '-'}"
    return move.action


def record_game(level_id: str, rng: random.Random, length: int = 25) -> dict:
    """Plays part of the known solution, then random moves: mostly careful ones, some illegal, some fatal."""
    state = LEVELS[level_id].build()
    opening = SOLUTIONS[level_id]
    opening = opening[: rng.randint(0, len(opening))]
    moves: list[str] = []
    checks = [_check_view(state)]

    for i in range(length):
        move = opening[i] if i < len(opening) else _pick(state, rng)
        moves.append(_write_move(move))
        try:
            turn = apply_move(state, move)
        except InvalidMoveError as error:
            checks.append(_check(str(error)))
            if state.status != GameStatus.IN_PROGRESS:
                break  # one move after the end is enough to check it's refused
            continue
        state = turn.state
        checks.append(_check_view(state, turn))
    return {"level": level_id, "moves": " ".join(moves), "checks": " ".join(checks)}


def _pick(state: VaultState, rng: random.Random) -> Move:
    shuffled = rng.sample(ALL_MOVES, len(ALL_MOVES))
    mood = rng.random()
    if mood < 0.15:
        return shuffled[0]
    wants_to_lose = mood < 0.25
    for move in shuffled:
        try:
            if (apply_move(state, move).state.status == GameStatus.LOST) == wants_to_lose:
                return move
        except InvalidMoveError:
            continue
    return shuffled[0]


def replays_json(games: int = GAMES, seed: int = 1) -> str:
    rng = random.Random(seed)
    ids = list(LEVELS)
    lines = [_compact(record_game(ids[i % len(ids)], rng)) for i in range(games)]
    return "[\n" + ",\n".join(lines) + "\n]\n"


def main() -> None:
    parser = argparse.ArgumentParser(description="Export levels and recorded games for the frontend.")
    parser.add_argument("--games", type=int, default=GAMES)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--out", type=Path, help="write only the replays, to this file")
    args = parser.parse_args()

    if args.out is None:
        LEVELS_FILE.write_text(levels_json(), encoding="utf-8", newline="\n")
    replays = args.out or REPLAYS_FILE
    replays.write_text(replays_json(args.games, args.seed), encoding="utf-8", newline="\n")
    print(f"Wrote {args.games} games to {replays}")


if __name__ == "__main__":
    main()
