# Phase 1 report: rules port, parity tests, playable graybox

Branch `godot-port`, from `main` at `48d228a`. Godot 4.8.stable.official.6b1d9928d, Windows 11.

## What was built

- **Rules** (`rules/`): a GDScript port of the Python engine with no nodes or rendering. States are copied, never changed, and their dictionaries and arrays are read-only, so a stray in-place edit fails loudly.
- **Goldens** (`backend/tools/export_godot.py`, new): full Python answers for scripted games on all 4 levels. The web build's `replays.json` and `levels.json` are reproduced byte for byte.
- **Graybox** (`scripts/`, `scenes/main.tscn`): the vault built from the state, turns played back in beats, keyboard controls and HUD. All game flow goes through `GameSession`.

## Test output

    replays.json: 2489 steps
    level-01.json: 92 steps
    level-02.json: 120 steps
    level-03.json: 120 steps
    level-04.json: 83 steps
    PARITY RESULT: 2904 checks, 0 failures
    UNIT RESULT: 182 checks, 0 failures
    SMOKE RESULT: 1675 checks, 0 failures
    PLAY RESULT: 58 checks, 0 failures

Python: 138 passed before the work and after the rules and graybox were finished. `backend/app` was not changed.

Command used, from the repo root (`godot` on PATH is the GUI build, which prints nothing):

    & "$HOME\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" --headless --path godot -s res://tests/run_parity.gd

**The parity test can fail.** Four bugs were planted in throwaway copies, and each failed the run: fixed face order (1,558 failures), no cool-down from suspicious (134), an exit that turns (2,018), and a script crash (2,650, with the result line still printed).

**No snap.** At the end of every animated beat, the pose on screen is compared with the next state: rooms, faces, people, gold and key. This covers all 18 turns, and scripted games on all 4 levels.

## Playthrough

`tests/run_play.gd` played level 1 in a real window with real key events, to a win (5 turns) and to a loss by sight. Every state matched the Python golden. The log had no errors or warnings.

- GPU: `D3D12 12_0 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 5050 Laptop GPU`
- Average FPS at 1280x720: 61 with vsync, about 1,350 to 1,700 without. Measured on level 4, standing still.

Screenshots in `docs/screens/`: start, layer selected, mid-rotation, guard suspicious, guard walking over, guard alerted and holding the player, win, my floor only, level 4.

## Where the prompt and the repo differed

1. `godot/project.godot` did not exist, so it was created with the settings of the `3d-tesseract` project.
2. The existing Python fixture holds only hashes, so it can't say where a mismatch is. It is reused unchanged, next to new full goldens.
3. The Godot AI plugin uses ports 8643/8644 on this machine, not 8000/9500.
4. Python also refuses a layer index outside 0..2, which the TypeScript port doesn't check. The GDScript port follows Python.

## Choices to know about

- Screenshots and input came from `run_play.gd`, not MCP: the connected editor had another project open.
- In the "caught" beat the guard who raised the alarm walks over and takes hold of the player, as in the web build. This is drawn on top of the final state, which still has the guard where they raised the alarm. Unlike the web build, the camera doesn't zoom in and the other guards stay visible.
- New keys: `T` restart, `N` / `B` next and previous level.
- How see-through a wall is depends on its direction in the world, worked out every frame, so walls fade smoothly during a turn.

## Known limits

- From the (1,1,1) diagonal, people in cells along that diagonal overlap. Orbit (Phase 2) is the real fix; `V` helps until then.
- Open passages are drawn as solid-looking blocks and make the middle of the vault busy.
- The exit marker question from decision 8 is unchanged.
- A Windows export (Phase 4) must include `data/*.json`, which Godot leaves out by default.

## Open questions

1. `main` has uncommitted frontend work. It was left alone, so it is still uncommitted on this branch.
