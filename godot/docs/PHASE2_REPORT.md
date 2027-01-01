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

## M4: guard feedback and performance

- **Vision beams.** Each guard's beam is a shape built from that guard's `guard_sight` cells, and it stops at walls. The test reads the lit cells back from the shape's vertices and compares them with the golden files. Beams fade out while guards or rooms move, because they would sweep through walls.
- **State cues.** A new alarm flashes the rim light and pops the icon (0.6 s). Calming down shrinks the old icon away, grows the ring and cools the colour (1.1 s). Nothing moves the person.
- **Rim light** gets stronger with each state.
- Phase 1's floor marks are still there, off by default, on `M`.

Planted bugs: beams always two rooms long, 1198 failures. A cue that moves the person, 20 failures.

**What the pictures show** (`docs/screens/m4/`). Who is watching what is now the first thing you see, and a suspicious guard's orange beam lands visibly on the player. An unaware guard facing a closed wall shows only a small stub, so it is easy to forget that they also watch their own room. The unaware beams are faint on purpose. After a loss the catcher's beam is off, since they have left their post.

### Speed

1920x1080, vsync off, level 4, RTX 5050 Laptop GPU, D3D12. "Turning" is 14 turns with the guards walking.

| | Budget (P8) | M0 | Now |
| --- | --- | --- | --- |
| Average frame, standing still | 6 ms or less | 1.17 ms | 2.11 ms |
| Worst second while turning | 90 fps or more | 857 fps | 468 fps |
| Worst frame after the first 3 s | 25 ms or less | 4.9 ms | 5.7 ms |
| Draw calls | | 133 | 533 |
| Video memory | 2 GB or less | 317 MB | 468 MB |

Everything is well inside the budget, so nothing was cut or optimised further.

## Final test output

    PARITY RESULT: 2904 checks, 0 failures
    UNIT RESULT: 182 checks, 0 failures
    SMOKE RESULT: 1675 checks, 0 failures
    PLAY RESULT: 62 checks, 0 failures
    ORBIT RESULT: 1045 checks, 0 failures
    KIT RESULT: 16874 checks, 0 failures
    ASSETS RESULT: 184 checks, 0 failures
    ANIM RESULT: 2904 checks, 0 failures
    VISION RESULT: 3198 checks, 0 failures

`run_play.gd` won and lost level 1 with real key presses, and no beat ended in a snap. A normal start logs no errors or warnings and shows `NVIDIA GeForce RTX 5050 Laptop GPU`.

`run_play.gd` is the only Phase 1 test that was edited (see M1).

## What was wrong in the prompt

1. `V` is not a camera view (see M0).
2. The nearest of 24 axis-aligned views is a tie at the default view (see M0).
3. The goldens are in `tests/golden/` (see M0).
4. "Set the walk clip's speed so feet do not skate" can't be done with a walk at Phase 1's beat lengths. People jog.
5. The character pack names no "Regular" proportion. It has one build.
6. The first animation library holds 43 clips, not 45.

## Questions for you

1. **The exit marker.** It still hangs at the fixed exit face, even when the room there shows a solid wall on that side. Its place is decided in one function, `VaultView._exit_transform`. Should it stay fixed, or should the rules say something about that face?
2. **Should rooms be recognisable after a turn?** All 27 look alike, so it is hard to follow one.
   - Numbers are exact, but they add text to a busy picture and turn upside down.
   - Trim colours are quick to follow, but 27 can't be told apart, and colour is reserved for meaning.
   - A third way is a few muted trim patterns, for example one per starting floor.
3. **More realistic characters.** The cheapest step is real clothes on this same skeleton (CC0 or made for us), which keeps every clip. MakeHuman bodies would need rigging and retargeting. At 50 pixels tall, clothes and silhouette matter far more than faces.
4. **Longer beats?** Steps of 0.36 s rule out walking. About 0.9 s would allow a brisk one, but every turn would take longer.

## Ideas not done

- Labels for "LOCKED" and "GOLD" overlap in the same room.
- Close zoom runs under the HUD.
- A real torch in the hand of a suspicious guard would explain the pose.

## After your answers

1. **Exit ("do the best you can think").** The rules stay as they are and the marker stays on the shell. What wins is standing in that *room* with the gold, so the room's floor now has green brackets too. They are dim at first and light up once you have the gold. A solid wall behind the marker no longer matters.
2. **Rooms.** Each room wears painted marks for the floor it started on: bottom plain, middle rust corners, top slate sides. They travel with the room, and the shapes differ as well as the colours. They tell three groups apart, not 27 rooms.
3. **Clothes.** Jacket, trousers and boots are cut from the model's own skin as separate shells, with gear on top. Guards wear a vest, belt and holster. The player has a backpack.
4. **Slower steps.** Steps and patrols take 0.9 s (were 0.36 and 0.5), and the arrest 1.1 s (was 0.8). **Question 4 above is wrong:** 0.9 s is still about 6 m/s, a jog and not a walk. Walking needs about 3 s. The jog now plays at close to its natural speed.

Tests after these changes, all with 0 failures: PARITY 2904, UNIT 182, SMOKE 1675, PLAY 62, ORBIT 1045, KIT 18812, ASSETS 184, ANIM 2904, VISION 3198. Planted bugs: marks by the wrong axis, 360 failures. Exit brackets in the wrong room, 4 failures.

Speed, same measurement as above:

    PERF still: average 2.22 ms, worst frame 5.4 ms, 99% under 3.30 ms, worst second 439 fps
    PERF turning: average 2.29 ms, worst frame 46.7 ms, 99% under 3.53 ms, worst second 367 fps
    PERF draw calls: 588
    PERF video memory: 465 MB
    PERF RESULT: 3 checks, 0 failures

**Slow frames: the 25 ms limit is not met reliably.** A single frame of 43 to 47 ms turned up in 4 of 10 runs of the new code, including the one above. The commit before had none in 6 runs (worst 15 ms). They came at a different moment each time, with nothing starting or loading.

Split into parts, the only slow frame caught (17.5 ms) had 6.5 ms of script, 0.6 ms of CPU rendering and 1.5 ms of GPU work, so most of it was spent outside the game. Task Manager and a Windows monitoring service were busy on the PC at the time. That points to the PC, but no 44 ms frame was caught in the act, so it is not proven. To settle it, run `tests/run_perf.gd` a few times with other programs closed.

Pictures: `docs/screens/p2b/`, `docs/screens/characters/`.
