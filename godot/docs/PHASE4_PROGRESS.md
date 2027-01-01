# Phase 4 progress

| Milestone | State |
| --- | --- |
| M0 Orient, baseline, inventory, trial export | done. Open: the budget run needs mains power |
| Your answers to Phase 3 (lamp colour per layer, haze for pictures) | done |
| M1 App shell, theme, HUD | done |
| M2 Menus, settings, credits | done |
| M3 Saves, scores, level select | done |
| M4 Audio | done. Nobody has listened to it |
| M5 Windows export, release check, documents | next |

**Open problems**

- The budget has not been measured since Phase 3: the laptop has been on battery, where every tier is held at 60 fps.
- `assets/hdri/.../empty_warehouse_01_1k.hdr.import` is modified and not committed. Your open Godot editor changed it at 16:32 (the HDRI is now compressed, with mipmaps), not me. All tests pass with it. Left alone, as you asked for anything unexpected.

## Inventory (as Phase 3 left it)

**UI and flow.** `scenes/main.tscn` is one node with `scripts/main.gd` (`Main`). It makes the camera, `OrbitRig`, `LightingRig`, `QualityManager`, `VaultView` and `Hud`, all in code. `scripts/hud.gd` is the only UI, and `scripts/axis_gizmo.gd` the compass in it. There are no menus.

**HUD, element by element** (all `PanelContainer`s pinned to a corner, 20 units from the edge, on a 1280x720 canvas)

| Element | Where | Shows |
| --- | --- | --- |
| Status | top left, 300 wide | level number and name, turn, goal, whether a guard sees you |
| Log | bottom left, 300 wide | the last three events, newest first |
| Layer and keys | top right, 300 wide | the picked layer, 11 lines of keys |
| Compass | bottom right | the six step keys and the axis each stands for |
| Message | bottom centre, 560 wide | win or loss, with the keys to go on |

In the world, as `Label3D`: EXIT, GOLD, KEY and LOCKED.

**Level flow.** `GameSession.start_level(number)` with a 0-based number that wraps around. The game always starts at level 1. `N` and `B` go to the next and previous level. Levels have ids `level-01` to `level-04`, a name and a start state. Win and loss are only the message panel.

**Input.** No input map: keys are constants in `main.gd`, by physical position. W A S D R F step, 1-9 (also number pad) pick a layer, Esc picks none, E and Q turn, Space waits, G grabs, V floor only, M watched rooms, T restart, N B level, C default view, Left Right corner, F1-F10 effects, F11 tier, left-drag and wheel for the camera. No key does two things. In menus, Esc, Space and the arrows will also mean back, press and move focus.

**Window.** 1280x720 canvas, stretch `canvas_items` / `expand`. No window mode, minimum size, DPI or vsync setting of its own. The screen here is 1920x1080 at 125%.

**Autoloads and plugins.** `_mcp_game_helper` and the editor plugin `godot_ai`. Nothing of the game's own.

**`user://`.** The game writes nothing. The engine writes `logs/`, `shader_cache/` and `vulkan/`, and the plugin `objectdb_snapshots/`.

**`GameSession`.** `start_level`, `start_from(view)` (any state, no animation), `play(move)`, `restart`. Signals `game_started`, `turn_played`, `move_rejected`. The rules have `VaultGame.resume_game(level_id, moves)`, which replays a list and stops at the first illegal move.

**Actions** (as in the goldens): `{"action":"step","direction":"+x"}`, `{"action":"rotate","axis":"x","layer_index":0,"clockwise":true}`, `{"action":"wait"}`, `{"action":"interact"}`. `VaultMove` can read this but not write it.

**Events** are sentences, not types: `Rotated x-layer 0 clockwise`, `Player moved to (..)`, `Player waited`, `Picked up the gold`, `Picked up the key`, `Escaped with the gold: you win`, `<guard> is alerted: you walked into its room`, `<guard> is now unaware|suspicious|alerted`, `A guard raised the alarm: you lose`.

**`res://data`** is read in one place, `rules/vault_game.gd`, with `FileAccess` and a `res://` path.

**Randomness or a clock in the rules:** none.
