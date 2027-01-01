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

**Budget: not measured at this point** (it was later, see M5). The laptop was on battery (Balanced plan). In that state something outside the game holds it at 60 fps, as at the end of Phase 3, so a run would fail for a reason that is not the game's. It has to be repeated on mains power.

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

## Your answers to Phase 3

**One lamp colour per floor (your answer 5).** Rooms that start on the bottom floor have sodium lamps (`#ffb67c`), the middle floor bulbs (`#f4e8d2`), the top floor daylight tubes (`#b6d0f0`). The colour belongs to the room, like the painted marks, so a room that has been turned to another floor shows where it came from. It replaces the old mix of warm and cool lamps.

**Real haze in Cinematic, for pictures (your answer 6).** Each room holds its own haze, which catches its lamp and turns with it. **It is not on when you just choose Cinematic**: start with `--quality=cinematic --haze`, or use `capture_hero.gd`, which now does. The reason is measured. READABILITY allows open doorways and far walls to lose 10% of the difference they have in Flat (10.1). With haze they lost more at every density I tried:

| Density | 0.005 | 0.008 | 0.012 | 0.025 |
| --- | --- | --- | --- | --- |
| Difference (needs 9.1) | 8.5 | 8.2 | 7.8 | 6.9 |

Pictures use 0.03. I did not touch the limit. People, icons, treasure and the exit are kept out of the haze. The text labels are not (the engine has no switch for it), so they look a little paler in pictures.

    LIGHTING RESULT: 181077 checks, 0 failures
    GI RESULT: 11 checks, 0 failures
    READABILITY RESULT: 753 checks, 0 failures   (low and medium)
    READABILITY RESULT: 753 checks, 0 failures   (high and cinematic)
    QUALITY RESULT: 140 checks, 0 failures

QUALITY has 13 checks more: haze is off in every tier, and the switch only works in Cinematic.

The six hero shots were taken again. The floors now read as three bands, cool on top, neutral, warm at the bottom, with a soft glow around the vault. In the win shot two rooms on the left of the top floor glow warm: they were turned up from below.

## M1: app shell, theme, HUD

**What there is now.** `scenes/app.tscn` is the main scene. `App` owns one state machine (`AppFlow`, a table with no nodes in it), the screens, and the only instance of `scenes/main.tscn`, which also serves as the picture behind the menu. `main.tscn` started on its own still behaves as before, and all the older runners use it that way.

**The HUD is now two rails** beside the picture, as tall as the window, built from containers. I chose reserved bands over clamping the zoom, by this sum: at the default view the vault already fills the window's height, so a clamp that keeps it clear of the HUD would allow no zooming in at all. Between the rails there are 740 units at 16:9, and the vault needs 734. The rails are solid, not 88% like the other panels: through 88% a bright guard icon would still glimmer.

**Keys.** Every key is in one table (`GameKeys`), goes from there into the `InputMap`, and both the HUD and the controls screen are written from that. Two things changed in the app, not in `main.tscn` on its own: `Esc` pauses, so "pick no layer" moved to `0`, and `T` asks first once the run has moves.

**LOCKED and GOLD** no longer touch: LOCKED is raised on screen, not in the world, so it holds from every side.

**What the pictures show** (`docs/screens/p4/m1/`). Dark rails with thin lines, condensed capitals, a large turn number. The amber triangle for "a guard sees you" is the only colour in the rails. At the closest zoom the picture is simply cut by the rails. The first version had menu text 30 units from the edge, which was too close on a 21:9 window. `run_ui` found that, not I. At 21:9 there is a lot of black beside the vault.

    UI RESULT: 91980 checks, 0 failures   (screens)
    UI RESULT: 580 checks, 0 failures     (flow)
    planted (goal text laid over the level name): UI RESULT: 83832 checks, 327 failures

UI runs in two halves, `--part=screens` and `--part=flow`, which can run side by side.

**Edits to older tests**

- `run_quality.gd` compares the Flat tier with Phase 2's pictures, and those contain the old HUD. It now compares only the part that neither HUD covers (x 480-1440, y 0-930 of 1920x1080). The limit of 2.0 is unchanged. Worst: 1.94.
- `run_assets.gd` accepts "OFL 1.1", only under `assets/fonts/`, and only with `OFL.txt` next to the font.

## M2: menus, settings, credits

**Settings.** `AppSettings` holds every setting, its default and what is allowed. A file is checked value by value. A file with `Object(...)` or `Resource(...)` in it is refused unread, because Godot's `ConfigFile` can create objects from those.

- **The window** starts as the largest 16:9 size that fits. Changing its size or mode asks "Keep these settings?" and goes back after 10 s.
- **Interface size** is 100, 115 or 130%. A larger interface makes the rails wider, so the lens widens to keep the whole vault in view, and the key list goes (it is on the controls screen). The vault gets smaller.
- **Pace** is in: all beat lengths come from one table. A whole game at Fast passes the no-snap check.
- **Reduce motion** stops lamp flicker, dust, grain and the turning menu picture.
- Values have arrows on both sides instead of drop-down lists.

**Your data folder** is now `%APPDATA%\TesseractVault`. Nothing depended on the old one, which only held the engine's logs and caches. I left it where it is.

**Credits** come from `ASSETS.md` through `tools/make_credits.gd`. A test fails if the ledger has changed since.

**A bug worth knowing:** Godot switches `_process` back on when a node becomes ready. The "Keep these settings?" countdown started by itself and opened the settings over the menu. `run_ui` caught it.

**What the pictures show** (`docs/screens/p4/m2/`). The menu is a panel on the left with the dimmed vault on the right. Settings fit on one page with room to spare on the right. The credits scroll.

    SETTINGS RESULT: 236 checks, 0 failures
    planted (ranges not enforced): SETTINGS RESULT: 236 checks, 2 failures
    UI RESULT: 152896 checks, 0 failures  (screens, now also at 130%)

Switching tiers in the menu against starting at that tier differs by 0.011, 0.003 and 0.004 of 255 (Low, Medium, High). The limit is 1. `run_settings.gd` needs a window, because it reads the real window back.

## M3: saves, scores, level select

**A save is a list of moves**, with the level, the level's fingerprint (SHA-256 of its data), the turn count, the time and the format. It is loaded by playing the moves through the rules, so a file can only ever produce a state the rules can reach. The best score is stored the same way: the record counts only if replaying its moves really wins in that many turns.

**Writing.** The new file is written beside the old one, read back, checked, and only then takes its place. The old one stays as `.bak`. Loading falls back to it. Creating a file took 15 to 30 ms on this laptop, which would be a visible hitch in a beat, so saving happens on another thread. The frame it happens in now loses at most 0.1 ms. Loading, deleting and quitting wait for it.

**A loaded run looks like the played one.** Which way each room lies and which lamp it brought along are not in the rules' state. Loading therefore runs every turn to its end pose while the picture is black. A test compares every room, doorway, person and item with the same run played live, in all four levels.

**Choices I made**

- `N` and `B` go on with the other level's saved run if it has one. A single key should not throw a run away.
- A run counts as "in progress" on its card only after its first turn.
- A save may have at most 2000 moves, which still load in about a second.
- Scores written by a newer version are left alone, and the game then runs without saving scores.

**What the pictures show** (`docs/screens/p4/m3/`). Four equal cards in one row: name, best turns in large figures, and one grey line with the state. The state is words only, so "Completed" does not stand out much. The two questions are the same small dialog as in the pause menu. The level behind is dimmed and does not disturb.

    SAVE RESULT: 2786 checks, 0 failures
    SAVE fuzz: 500 damaged files in 1080 ms, 5 still good, 495 refused
    SAVE speed: 300 saves, median 0.0 ms, worst 0.1 ms
    planted (turn count not checked): SAVE RESULT: 2731 checks, 1 failures
    planted (a tie replaces the best): SAVE RESULT: 2731 checks, 2 failures
    UI RESULT: 157008 checks, 0 failures   (screens)
    UI RESULT: 635 checks, 0 failures      (flow, with Continue after closing the app)

**One test was changed after it failed.** The fuzz pass took 11.3 s on a busy machine, over its limit of 10 s. Nearly all of that was opening files that had just been written, 10 ms each and more under load. Now all 500 damaged saves go through the same loading code in memory, and every tenth also through a real file, where both must agree. The limit is still 10 s.

## M4: audio

**Nothing was listened to.** I cannot hear. What is checked is which cue plays when, and that each file has a sane length and level. **Please spend ten minutes with `scenes/dev/sound_test.tscn`** (open it in the editor, F6). The table of cues is in `docs/AUDIO.md`.

- **21 cues and a room tone**, 2 MB, all computed by `tools/make_sounds.gd`. I looked at Kenney's packs (their pages do say CC0) but used none: one family of synthesised sounds was simpler than mixing two sources I cannot compare by ear.
- **No music**, and no slider for it. The bus and the setting exist.
- **Sound follows the picture.** A step is heard when the walk begins, after the turn on the spot; the arrest when the hand falls.
- **Every event is in one table.** The test reads the rules' source for sentences and the app's for announced events, and fails on any the table does not know.
- **The expected sequences** for a win, a suspicion and an arrest were worked out from the golden files and the Python rules, not from the game. The game matched on the first run.

`run_ui` found that the settings, once longer than the window at 130%, opened halfway down where they were last left. They now open at the top.

    AUDIO RESULT: 1044 checks, 0 failures
    planted (the key's event missing from the table): AUDIO RESULT: 1042 checks, 3 failures
    SETTINGS RESULT: 274 checks, 0 failures
    UI RESULT: 168104 checks, 0 failures  (screens)

**What the pictures show** (`docs/screens/p4/m4/`): only Settings changed. Camera moved to the left column, Sound is at the top right. The left column is now full.

## M5: Windows release, release check, documents

**The release** is `godot/build/TesseractVault-0.1.0-windows-x64.zip` (not in git): 80.7 MB, SHA-256

    7E0ED8D8B0762EA6E3638DDD374AEB3B3D14B8209694BF3C8EA54D1D61994B52

It holds one program, `README.txt` and `THIRD_PARTY.txt`. How to build and check it: `docs/RELEASE.md`.

- **Embedded package: on.** With and without it, the icon and the version details were right and the game ran. One file cannot be separated from its data. Nothing needed `rcedit`: Godot 4.8 writes the icon itself, so no tool was installed and no editor setting changed.
- **Shader baker: on.** First start until the menu shows, three runs each with an empty profile: 9.3, 5.1, 4.7 s without, 2.8, 2.7, 2.6 s with. The middle values differ by 47% (the limit was 25%), for 11 MB more (the limit was 100). Second starts are about the same, and so is the worst frame of the first game (24 to 36 ms without, 23 to 33 ms with). The graphics driver keeps its own cache, which I did not clear.
- **D3D12 files:** the export makes none, so none are in the zip. The check would notice if that changed.
- **The icon** is drawn by `tools/make_icon.gd`: three floors, the top one turning. At 32 pixels it is still clear.
- **Demo video: not made.** It was optional, and there is no `ffmpeg` here to turn it into an MP4.

### Speed

Mains power, Windows power plan Balanced, RTX 5050 Laptop, 1920x1080, vsync off. Limits in brackets.

| | Average, still | Worst second, turning | Worst frame | Video memory |
| --- | --- | --- | --- | --- |
| Editor, Low | 2.69 ms (3.5) | 359 fps (120) | 8.9 ms (20) | 491 MB (2 GB) |
| Editor, Medium | 3.77 ms (6) | 258 fps (90) | 10.0 ms (25) | 565 MB (2 GB) |
| Editor, High | 3.79 ms (10) | 260 fps (60) | 9.4 ms (30) | 572 MB (3 GB) |
| Build, Low | 2.95 ms (3.5) | 331 fps (120) | 8.0 ms (20) | 478 MB (2 GB) |
| Build, Medium | 3.90 ms (6) | 252 fps (90) | 8.9 ms (25) | 553 MB (2 GB) |
| Build, High | 3.88 ms (10) | 253 fps (60) | 8.6 ms (30) | 559 MB (3 GB) |
| Build, Cinematic | 7.69 ms | 128 fps | 12.4 ms | 1027 MB |

All within the limits. "Editor" is the middle one of three rounds of `run_quality.gd -- --budget`. "Build" is the slower of the two runs of the release check, number by number. This is also the budget run that was still owed from Phase 3.

    QUALITY first 3 s: worst frame 47.3 ms; first suspicion, alarm, arrest and win: worst frame 20.7 ms
    QUALITY RESULT: 13 checks, 0 failures

The 47 ms frame is a level being built. In the app the screen is black at that moment.

### Release check

    POWER  mains, Balanced
    first: first menu after 2629 ms, worst frame of the first game 25.9 ms
    first: low       average 2.94 ms, worst second 333 fps, worst frame 7.2 ms, memory 478 MB
    first: medium    average 3.87 ms, worst second 252 fps, worst frame 8.9 ms, memory 553 MB
    first: high      average 3.88 ms, worst second 253 fps, worst frame 8.2 ms, memory 559 MB
    first: cinematic average 7.69 ms, worst second 128 fps, worst frame 12.4 ms, memory 1,027 MB
    second: first menu after 2134 ms, worst frame of the first game 27.5 ms
    second: low       average 2.95 ms, worst second 331 fps, worst frame 8.0 ms, memory 478 MB
    second: medium    average 3.90 ms, worst second 253 fps, worst frame 7.9 ms, memory 553 MB
    second: high      average 3.88 ms, worst second 253 fps, worst frame 8.6 ms, memory 559 MB
    second: cinematic average 7.68 ms, worst second 128 fps, worst frame 12.4 ms, memory 1,027 MB
    PLANTED a build without the levels: exit code -1073741819, found out: True
    RELEASE RESULT: 53 checks, 0 failures

### All tests, one last time

`tools/run_tests.ps1`, which is new. It was run once more after a last change to the script itself, with the same result:

    quality           QUALITY RESULT: 140 checks, 0 failures
    ui_screens        UI RESULT: 168877 checks, 0 failures
    readability_low   READABILITY RESULT: 753 checks, 0 failures
    readability_high  READABILITY RESULT: 753 checks, 0 failures
    ui_flow           UI RESULT: 635 checks, 0 failures
    play_high         PLAY RESULT: 62 checks, 0 failures
    lighting          LIGHTING RESULT: 181077 checks, 0 failures
    audio             AUDIO RESULT: 1044 checks, 0 failures
    kit               KIT RESULT: 23770 checks, 0 failures
    parity            PARITY RESULT: 2904 checks, 0 failures
    unit              UNIT RESULT: 182 checks, 0 failures
    vision            VISION RESULT: 3198 checks, 0 failures
    orbit             ORBIT RESULT: 1045 checks, 0 failures
    assets            ASSETS RESULT: 279 checks, 0 failures
    save              SAVE RESULT: 2786 checks, 0 failures
    play_low          PLAY RESULT: 62 checks, 0 failures
    smoke             SMOKE RESULT: 1675 checks, 0 failures
    anim              ANIM RESULT: 2904 checks, 0 failures
    settings          SETTINGS RESULT: 278 checks, 0 failures
    gi                GI RESULT: 11 checks, 0 failures
    TESTS RESULT: 20 runners, 0 failed

The three `ConfigFile parse error` lines in the output of `run_settings` are the test feeding it damaged files.

**The whole way through with real key presses and clicks** (start, menu, play, win, next level, lose, retry, pause, quit to the menu, close the app, Continue) is the `flow` half of `run_ui`. At High and at Low:

    flow at high: UI RESULT: 635 checks, 0 failures
    flow at low: UI RESULT: 635 checks, 0 failures

No beat ended in a snap, and the log had no errors or warnings.

**Your real data folder**, `%APPDATA%\TesseractVault`, before and after the whole suite: byte for byte the same. It holds no saves, scores or settings, only engine logs from my first exports:

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `logs/godot.log` | 154 | `ee360288026056fc...` |
| `logs/godot2027-01-01T18.23.54.log` | 5504 | `52e3744f776c5c2d...` |
| `logs/godot2027-01-01T18.33.33.log` | 154 | `ee360288026056fc...` |
| `logs/godot2027-01-01T18.36.31.log` | 154 | `ee360288026056fc...` |

The final build and check did not change it either.

### Frozen parts

`git diff --stat godot-phase3..HEAD` is empty for `godot/rules`, `godot/data`, `godot/tests/golden`, and for everything outside `godot/`.

## Edits to older tests

| File | Edit |
| --- | --- |
| `run_quality.gd` | Flat is compared only where neither HUD covers the picture. 13 checks more for haze. Measuring code moved to `FrameMeter` |
| `run_perf.gd` | Measuring code moved to `FrameMeter` |
| `run_assets.gd` | Accepts OFL 1.1, for fonts that have their licence text beside them |

No limit and no expected value was changed.

## Written outside the repository

- `%APPDATA%\Godot\export_templates\4.8.stable`: the Windows export templates. Delete the folder to undo it.
- `%APPDATA%\TesseractVault\logs`: a few engine logs from my exports. They hold nothing of yours and can go. The build script now keeps its logs in `godot/build`.

## What was wrong in the prompt

- **`data/*.json` does not go missing in an export.** Godot packs `.json` files by itself. The filter stays in, to be explicit.
- **No `rcedit` and no D3D12 files.** Both are out of date for 4.8.
- **Events have no types.** The rules announce sentences. The sound table recognises those by their beginning and end, and a test reads the rules' source to catch a new one.
- **Haze in Cinematic** cannot be on while you play without failing the readability test, so it is a switch for pictures.

## Open questions for you

1. **How does it sound?** I can't tell. `scenes/dev/sound_test.tscn`, ten minutes. Which cues should change?
2. **Music:** none, one quiet loop, or never?
3. **Your name** in the credits: `AUTHOR` in `scripts/app/app_info.gd` is empty.
4. **The HDRI's `.import` file**, changed by your open editor and not committed. The release contains that version. Shall I commit it, or put the old one back?
5. **`N` and `B`** go on with the other level's saved run. Would you rather have them start it over?
6. **The level cards** tell their state in words only. Should "Completed" have a mark that is seen faster?

## Not done

Gamepad and key rebinding, signing, an installer, other systems, a better message than a crash if the package is broken, and a check on a second computer.
