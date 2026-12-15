"""
Hand-authored levels (GDD sec 9). Each level is a function returning a
fresh starting VaultState; the registry maps a stable level id to it.
"""
from collections.abc import Callable
from dataclasses import dataclass

from app.core.models import VaultState
from app.levels import level_01, level_02, level_03, level_04


@dataclass(frozen=True)
class LevelInfo:
    level_id: str
    name: str
    build: Callable[[], VaultState]


LEVELS: dict[str, LevelInfo] = {
    info.level_id: info
    for info in [
        LevelInfo("level-01", level_01.NAME, level_01.build),
        LevelInfo("level-02", level_02.NAME, level_02.build),
        LevelInfo("level-03", level_03.NAME, level_03.build),
        LevelInfo("level-04", level_04.NAME, level_04.build),
    ]
}
