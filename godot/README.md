# The Tesseract Vault: Godot desktop version

A turn-based heist in a 3x3x3 vault whose layers turn like a puzzle cube. Find the gold, bring it to the exit, and stay out of the guards' sight. Nothing moves until you do. Four levels, keyboard and mouse, Windows.

![The vault from the default view](docs/screens/hero/1_default_view.jpg)

| A layer turning | The alarm |
| --- | --- |
| ![A layer in the middle of a turn](docs/screens/hero/3_mid_turn.jpg) | ![A guard raises the alarm](docs/screens/hero/4_alarm.jpg) |

These pictures are taken on the Cinematic tier, with haze that is only for pictures.

## Run it

**From the zip:** unpack `TesseractVault-0.1.0-windows-x64.zip` and start `TesseractVault.exe`. It is not signed, so Windows may warn. `README.txt` in the zip explains. Saves and settings are in `%APPDATA%\TesseractVault`.

**From source:** Godot 4.8, standard build. Use the **console** build on the command line, because the plain one prints nothing. From the repository root, in PowerShell:

    $godot = "C:\path\to\Godot_v4.8-stable_win64_console.exe"
    & $godot --headless --path godot --import    # once, on a fresh checkout
    & $godot --path godot                        # the game
    & $godot -e --path godot                     # the editor

Controls: in the game under Controls, or `docs/CONTROLS.md`.

## How it is built

The rules in `rules/` know nothing about Godot's scenes. They are a port of the Python reference engine in `../backend/`, and 2904 recorded steps prove that both give the same answers. `GameSession` plays moves through them and announces the results, `VaultView` shows each result as a series of beats, and `App` adds menus, saves and settings around that. A save is the list of moves, so loading one cannot produce a state the rules would not allow. More in `docs/ARCHITECTURE.md`.

## Tests

    powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\run_tests.ps1

| Runner | What it proves | Checks |
| --- | --- | --- |
| parity, unit | The rules equal the Python engine's | 2904, 182 |
| smoke, kit, anim, vision | The picture shows exactly what the rules say, after every turn | 1675, 23770, 2904, 3198 |
| orbit | Keys mean the right direction from every view | 1045 |
| lighting, gi | Lamps stay with their rooms, and no light leaks | 181077, 11 |
| readability, quality | Players, guards and items stand out on every tier | 753 twice, 140 |
| play, ui | Whole games and all screens with real key presses and clicks | 62 twice, 168104 and 635 |
| settings, save, audio | Files survive damage, and the right sound plays | 278, 2786, 1044 |
| assets | Every asset has a licence and a source | 279 |
| check_release.ps1 | The packed build works without Godot, and is fast enough | 53 |

Details, and how each test was itself tested: `docs/TESTING.md`.

## Known limits

- Measured on one computer only (RTX 5050 laptop). Cinematic has no speed budget.
- Nobody has checked the sounds by ear. There is no music.
- No gamepad, no key rebinding, English only, Windows only.
- On battery this laptop holds the game at 60 fps.

Every asset and its licence is in `ASSETS.md`.

## Layout

| Folder | What |
| --- | --- |
| `rules/`, `data/` | The game's logic and levels. Exported or ported from Python, never edited here |
| `scripts/app/` | Screens' state machine, settings, saves, scores, self-test |
| `scripts/ui/`, `scripts/audio/` | The screens, the sounds |
| `scripts/kit/`, `scripts/characters/`, `scripts/look/` | Rooms, people, light and quality |
| `scripts/` | The game itself: `main.gd`, `vault_view.gd`, `game_session.gd`, camera, HUD |
| `tests/`, `tools/` | Runners and goldens; scripts that make assets and releases |
| `docs/` | One page per subject, and a report for each phase |

## After changing a rule or a level in Python

From `backend/`, with its virtual environment active, `python -m tools.export_godot` rewrites `data/levels.json` and `tests/golden/`. Saves and scores of a changed level are then refused, because each holds the level's fingerprint.
