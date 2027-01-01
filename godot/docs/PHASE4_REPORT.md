# Phase 4 report: app shell, settings, saves, audio, release

Branch `godot-phase4`, from `godot-phase3` at `4e93e35`. Godot 4.8.stable.official.6b1d9928d, Windows 11, D3D12, Forward+, NVIDIA GeForce RTX 5050 Laptop GPU.

## M0: starting point

    PARITY RESULT: 2904 checks, 0 failures
    UNIT RESULT: 182 checks, 0 failures
    SMOKE RESULT: 1675 checks, 0 failures
    PLAY RESULT: 62 checks, 0 failures          (high, and again at low)
    ORBIT RESULT: 1045 checks, 0 failures
    KIT RESULT: 23770 checks, 0 failures
    ASSETS RESULT: 200 checks, 0 failures
    ANIM RESULT: 2904 checks, 0 failures
    VISION RESULT: 3198 checks, 0 failures
    LIGHTING RESULT: 181077 checks, 0 failures
    GI RESULT: 11 checks, 0 failures
    READABILITY RESULT: 753 checks, 0 failures  (low and medium, and again high and cinematic)
    QUALITY RESULT: 127 checks, 0 failures

**Budget: not measured.** The laptop was on battery (Balanced plan). In that state something outside the game holds it at 60 fps, as at the end of Phase 3, so a run would fail for a reason that is not the game's. It has to be repeated on mains power.

**Working tree:** one unexpected change, in the HDRI's `.import` file, made by your open editor. Shown in `PHASE4_PROGRESS.md` and left alone.

**The old HUD** (`docs/screens/p4/before/`, six resolutions, four situations):

- No two panels overlap and none is cut off.
- LOCKED and GOLD touch, in every view.
- At the closest zoom the key list covers a guard, and the status panel covers the player and the exit.
- The win and loss message covers the lowest room of the vault.

### Trial export

Templates were not installed. I downloaded the official 4.8 package (1.35 GB, SHA-512 checked) and put only the Windows x86_64 files in `%APPDATA%\Godot\export_templates\4.8.stable`. To undo: delete that folder.

| | No filter | Planned filters | Level file left out on purpose |
| --- | --- | --- | --- |
| Starts | yes | yes | **crashes** (segmentation fault) |
| Level files | found | found | missing |
| Size, exe + pck | 104 + 45 MB | 104 + 39 MB | |

- **The expected failure did not happen.** Godot treats `.json` as a resource, so `data/levels.json` is exported without any filter. The filter stays in the preset to make it explicit. When the file really is missing, the log has one line and then the game crashes, because the rules read the levels without a check:

        ERROR: Parse JSON failed. Error at line 0: Unknown error getting token
           at: parse_string (core/io/json.cpp:601)

- **Dangling plugin entries: none that matter.** The plugin takes its own autoload out of the package while exporting and puts it back afterwards. `project.godot` was unchanged. The name of the editor plugin stays in the exported settings, and nothing is logged about it.
- **D3D12:** no extra file came with the export, and the official template package contains none. The game runs on Windows' own D3D12: `D3D12 12_0 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 5050 Laptop GPU`.
- **HDRI:** in the package.
- **Start to first frame, then quit:** 7.4 s the first time, 2.8 s the second (on battery).
- Needed to get it to run: nothing.
