"""
Hand-authored levels (GDD sec 9). Each level is a function returning a
fresh starting VaultState; the registry maps a stable level id to it.
"""
from collections.abc import Callable
from dataclasses import dataclass

from app.core.models import VaultState
from app.levels import level_01


@dataclass(frozen=True)
class LevelInfo:
    level_id: str
    name: str
    build: Callable[[], VaultState]


LEVELS: dict[str, LevelInfo] = {
    info.level_id: info
    for info in [
        LevelInfo("level-01", level_01.NAME, level_01.build),
    ]
}
