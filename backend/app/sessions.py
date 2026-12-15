"""
In-memory game sessions.

The backend is the single authority on state (GDD sec 6), so each game
lives here, keyed by game_id, and clients only ever send moves. Kept in
process memory for now: restarting the server clears all games. A
persistent store can replace this class without touching the routes.
"""
import uuid
from dataclasses import dataclass, field

from app.core.models import VaultState


@dataclass
class GameSession:
    game_id: str
    level_id: str
    # Every state the game has passed through, oldest first. The last entry
    # is the current state. Keeping the history makes undo/replay cheap later.
    history: list[VaultState] = field(default_factory=list)

    @property
    def state(self) -> VaultState:
        return self.history[-1]


class SessionStore:
    def __init__(self) -> None:
        self._games: dict[str, GameSession] = {}

    def create(self, level_id: str, initial: VaultState) -> GameSession:
        session = GameSession(game_id=uuid.uuid4().hex, level_id=level_id, history=[initial])
        self._games[session.game_id] = session
        return session

    def get(self, game_id: str) -> GameSession | None:
        return self._games.get(game_id)

    def record(self, session: GameSession, new_state: VaultState) -> None:
        session.history.append(new_state)
