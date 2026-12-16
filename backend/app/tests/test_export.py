"""The frontend plays from exported files. These fail if a rule or level changed and nobody re-exported."""
import pytest

from tools.export_frontend import LEVELS_FILE, REPLAYS_FILE, levels_json, replays_json


@pytest.mark.parametrize("path, expected", [(LEVELS_FILE, levels_json), (REPLAYS_FILE, replays_json)])
def test_exported_files_are_up_to_date(path, expected):
    assert path.read_text(encoding="utf-8") == expected(), "run: python -m tools.export_frontend"
