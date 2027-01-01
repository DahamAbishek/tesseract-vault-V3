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

## M2: room kit

All geometry is built in code (`scripts/kit/`), with five CC0 texture sets at 1K and one 1K HDRI for reflections. The architecture uses 8 shared materials of the 12 allowed.

    KIT RESULT: 16874 checks, 0 failures
    ASSETS RESULT: 122 checks, 0 failures

Planted bugs: closed doors never drawn shut, 460 failures. A ledger row removed, 1 failure naming the folder.

**Choices**

- **Fade: an instance shader uniform**, not `GeometryInstance3D.transparency`. The docs say `transparency` is one number per object and "will not disable shadow rendering". Our fade depends on which way a surface faces, and it changes smoothly while a layer turns, so it belongs in the shader. One shared material still serves every room.
- **No architecture casts a shadow**, so a faded wall can't darken the room behind it. People and props do.
- **Every piece looks the same after a quarter turn.** A turn can bring a face round sideways, and it must not look different from a fresh one. Rooms also keep the orientation they were turned to, so no texture jumps.
- **Floor is a look, not a piece.** Whichever wall faces down turns into floor plate, and an opening that faces down gets a grating, so nobody stands on air.
- **Doorways at the edge of a turning layer shut before it swings** and the new ones open after it. Connectors inside the layer ride along.
- **`Layout.DOORWAY` went from 1.76 m to 3.2 m.** Openings sit in the middle of a wall, and through the old one a person walked waist-deep in the sill.
- "You can step here" is now a white glow on the connector instead of green, because saturated colour is reserved. Green marks the exit.

**What the pictures show** (`docs/screens/m2/`, `docs/screens/lineup/`)

- The solid blocks are gone and the vault is far calmer. Everyone can be seen from the default view.
- The looks differ without reading: a flat grey slab, a dark leaf with an X, an empty frame with a bridge. Gratings mark the way down.
- Closed doors on the three near sides are faint, because those sides fade. The X is still there if you look for it.
- The walls read as smoky glass rather than concrete. That is the price of seeing 27 rooms at once (P6). The concrete only shows close up.
- The "LOCKED" and "GOLD" labels overlap when the gold is in a locked room.

Speed at 1920x1080, vsync off, level 4:

| | M0 | M2 |
| --- | --- | --- |
| Standing still, average | 1.17 ms | 2.01 ms |
| Turning, worst second | 857 fps | 489 fps |
| Draw calls | 133 | 502 |
| Video memory | 317 MB | 381 MB |

**Edits to Phase 1's tests:** none.

## M3: characters and animation

One player look and two guard looks from the two CC0 base models, dressed in code. Nine clips, chosen by looking at them, not by name. What each one stands in for is in `docs/ANIMATIONS.md`.

    ANIM RESULT: 2904 checks, 0 failures
    ANIM Female: a planted foot slides 10% of the distance
    ANIM Male: a planted foot slides 4% of the distance

Planted bugs: the catcher stands idle, 29 failures. A wrong jog speed, 3 failures ("the feet skate, 30%").

**How they read at the default view.** A person is about 50 pixels tall. Guards read as uniformed figures with a cap, in navy or olive. The player reads by dark jacket, light trousers and the white pointer, which still does most of the work. Jogging, holding and the slumped player can be told apart. `SUSPECT` and `ALARM` look alike at this size: both are one raised arm, so the icon and colour have to carry that difference. Faces only matter when zoomed in.

**What is ugly or missing**

- People jog between rooms. A walk can't cover 5.36 m in 0.36 s (see `ANIMATIONS.md`).
- No clip raises both hands or turns on the spot.
- Clothes are painted on and a little puffed out, so they look like tight suits close up.
- Two guards lined up with the camera still overlap at the default view. One press of `Left` or `Right` separates them.
- Climbing goes straight through the grating.

**A bug found by looking:** the X on closed doors was bright in some games and dim in others. The door leaf and the X were two see-through surfaces at the same depth, which have no fixed drawing order. They are one surface now.

The assets folder is 53 MB, of which 40 MB is the packs' own `.glb` files.

**Edits to Phase 1's tests:** none.
