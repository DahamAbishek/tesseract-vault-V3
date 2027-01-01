# The Tesseract Vault: Godot desktop version

Godot 4.8 (standard build, GDScript, Forward+). The rules in `rules/` are a port of the Python reference engine in `../backend/`, and golden tests recorded from Python prove they match. Nothing here needs Python or a server at runtime.

Run these from the repo root in PowerShell. Use Godot's **console** build, because the plain editor exe prints nothing to the terminal:

    $godot = "C:\path\to\Godot_v4.8-stable_win64_console.exe"

## Open and run

    & $godot -e --path godot      # editor
    & $godot --path godot         # game

## Test

On a fresh checkout, build the import cache once, or you get false "Could not find type" errors:

    & $godot --headless --path godot --import

Then:

    & $godot --headless --path godot -s res://tests/run_parity.gd
    & $godot --headless --path godot -s res://tests/run_unit.gd
    & $godot --headless --path godot -s res://tests/run_scene_smoke.gd

This one opens a window for about half a minute, plays level 1 with real key presses, and rewrites `docs/screens/`:

    & $godot --path godot -s res://tests/run_play.gd

**Judge a run by its final `... RESULT: <checks> checks, <failures> failures` line, never by the exit code.** Headless Godot can exit 0 even when a script failed to parse. A run without that line failed.

## After changing a rule or a level in Python

From `backend/`, with its virtual environment active:

    python -m tools.export_godot

This rewrites `data/levels.json` and `tests/golden/`.

## Layout

| Folder | What |
| --- | --- |
| `rules/` | Pure game logic: no nodes, no rendering |
| `scripts/` | The view, HUD, input and `GameSession` |
| `scripts/layout.gd` | Every layout constant |
| `scenes/` | `main.tscn`. The vault itself is built in code |
| `data/` | Levels exported from Python |
| `tests/` | Headless runners and goldens |
