# Phase 2 report: orbit camera, room kit, characters

Branch `godot-phase2`, from `godot-port` at `965047e`. Godot 4.8.stable.official.6b1d9928d, Windows 11.

## M0: starting point

    PARITY RESULT: 2904 checks, 0 failures
    UNIT RESULT: 182 checks, 0 failures
    SMOKE RESULT: 1675 checks, 0 failures
    PLAY RESULT: 58 checks, 0 failures

Baseline at 1920x1080, vsync off, level 4 (`tests/run_perf.gd`):

    PERF still: average 1.17 ms, worst frame 4.0 ms, 99% under 2.52 ms, worst second 840 fps
    PERF turning: average 1.15 ms, worst frame 4.9 ms, 99% under 2.71 ms, worst second 857 fps
    PERF draw calls: 133
    PERF video memory: 317 MB

Fingerprint of the uncommitted `frontend/` work: status `87e99dd8a15f0fc99a99e9d428035b7f698ab812`, diff `aa3fa2008ac09df77ec8d2fb92fde0bd2d28e25d`.

**Where the prompt and the repo differed**

1. `V` is not a camera view: it *is* "my floor only". It keeps doing that, and turning it on now also glides to the nearest corner view. At the default view that changes nothing.
2. "The nearest of the 24 axis-aligned views" is a tie at the default view, which looks along a diagonal. The control frame is therefore measured relative to the default view, where it is exactly the identity.
3. The goldens are in `tests/golden/`, not in `data/`.

## M1: orbit camera

`OrbitRig` holds the maths, `ViewOrientation` the meaning of the keys, `AxisGizmo` the compass. The wall fade already depended on the camera, but floors stayed solid from below. They now fade like any other front panel.

    ORBIT RESULT: 1045 checks, 0 failures

Planted bug (camera height mirrored): 348 failures.

**What the pictures show** (`docs/screens/orbit/`, `docs/screens/m1/`)

- No pose hides a person completely.
- The straight-on yaws (0, 90, 180, 270) separate the guards who overlap at the default view, and the rooms read as clear columns.
- Corner yaws (45, 135, 225, 315) still line people up along the view: at yaw 135 and 225 one guard stands partly in front of another.
- At yaw 315 the exit frame overlaps the player.
- Straight on, the compass labels for the steps toward and away from the camera crowd together.
- The closest zoom fills the screen and runs under the HUD.
- The solid passage blocks are still the main clutter from every angle. M2 replaces them.

**Edits to Phase 1's tests:** `run_play.gd` saves to `docs/screens/play/`, so that Phase 1's pictures stay as evidence, and has four more checks (real mouse drag, wheel, `C`). No check was removed or changed.
