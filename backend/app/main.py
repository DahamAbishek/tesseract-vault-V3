"""
FastAPI entrypoint for The Tesseract Vault backend.

This process is the single source of truth for game state (see
docs/TESSERACT_VAULT_GDD.md). The frontend never mutates state directly:
it sends intents (moves) here and renders whatever state comes back.

Routes:
  GET  /health                  liveness check
  GET  /levels                  available levels
  POST /games                   start a game on a level
  GET  /games/{game_id}         current state of a game
  POST /games/{game_id}/moves   play one turn
"""
from fastapi import FastAPI, HTTPException, WebSocket
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from app.core.engine import (
    GameOverError,
    InvalidMoveError,
    TurnResult,
    apply_move,
    can_interact,
    guard_sight,
    legal_steps,
)
from app.core.matrix import open_doorways
from app.core.models import Coordinate, Direction, Move, VaultState
from app.levels import LEVELS
from app.sessions import GameSession, SessionStore

app = FastAPI(title="Tesseract Vault Engine", version="0.2.0")

# The Vite dev server runs on a different port, so the browser needs CORS
# permission to call this API during development.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173", "http://127.0.0.1:5173"],
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type"],
)

sessions = SessionStore()


# --- response / request schemas ----------------------------------------------

class LevelSummary(BaseModel):
    level_id: str
    name: str


class NewGameRequest(BaseModel):
    level_id: str


class GameView(BaseModel):
    """A state and everything the rules make of it. Mirrored by frontend/src/engine/game.ts."""
    state: VaultState
    # What happened on the turn that produced this state (empty for a new
    # game or a plain GET).
    events: list[str] = []
    # The vault after the player's action but before the guards responded, for
    # animating the turn in two beats. Only set in the reply to a move.
    after_action: VaultState | None = None
    # What the player can do from here, so clients can enable controls
    # without computing door connectivity themselves.
    legal_steps: list[Direction]
    can_interact: bool
    # What the rules make of `state`, so clients can show which doors lead
    # somewhere and which rooms are being watched.
    open_doorways: list[tuple[Coordinate, Coordinate]]
    guard_sight: dict[str, list[Coordinate]]


class GameResponse(GameView):
    game_id: str
    level_id: str


def describe(state: VaultState, turn: TurnResult | None = None) -> GameView:
    """`turn` is the one that led to `state`, if any."""
    return GameView(
        state=state,
        events=turn.events if turn else [],
        after_action=turn.after_action if turn else None,
        legal_steps=legal_steps(state),
        can_interact=can_interact(state),
        open_doorways=open_doorways(state),
        guard_sight=guard_sight(state),
    )


def _response(session: GameSession, turn: TurnResult | None = None) -> GameResponse:
    return GameResponse(game_id=session.game_id, level_id=session.level_id, **dict(describe(session.state, turn)))


def _get_session(game_id: str) -> GameSession:
    session = sessions.get(game_id)
    if session is None:
        raise HTTPException(status_code=404, detail=f"No game with id {game_id}")
    return session


# --- routes ----------------------------------------------------------------------

@app.get("/health")
async def health_check() -> dict[str, str]:
    """Basic liveness check so we can confirm the server is reachable from the frontend."""
    return {"status": "ok"}


@app.get("/levels")
async def list_levels() -> list[LevelSummary]:
    return [LevelSummary(level_id=info.level_id, name=info.name) for info in LEVELS.values()]


@app.post("/games", status_code=201)
async def new_game(request: NewGameRequest) -> GameResponse:
    info = LEVELS.get(request.level_id)
    if info is None:
        raise HTTPException(status_code=404, detail=f"No level with id {request.level_id}")
    return _response(sessions.create(info.level_id, info.build()))


@app.get("/games/{game_id}")
async def get_game(game_id: str) -> GameResponse:
    return _response(_get_session(game_id))


@app.post("/games/{game_id}/moves")
async def play_move(game_id: str, move: Move) -> GameResponse:
    """
    Play one full turn. The body is one move, tagged by "action":
      {"action": "step", "direction": "+x"}
      {"action": "rotate", "axis": "y", "layer_index": 2, "clockwise": false}
      {"action": "wait"}
      {"action": "interact"}

    An illegal move returns 400 and consumes no turn. Any move after the
    game has ended returns 409.
    """
    session = _get_session(game_id)
    try:
        result = apply_move(session.state, move)
    except GameOverError as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from exc
    except InvalidMoveError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    sessions.record(session, result.state)
    return _response(session, result)


@app.websocket("/ws/vault")
async def vault_stream(websocket: WebSocket) -> None:
    """
    Placeholder. The game is turn-based request/response (POST /moves), so a
    stream is only needed if the server ever pushes changes the client
    didn't ask for.
    """
    await websocket.accept()
    await websocket.send_json({"type": "connected", "message": "Tesseract Vault stream placeholder"})
    await websocket.close()
