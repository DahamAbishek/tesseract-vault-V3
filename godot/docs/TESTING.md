# Testing

    powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\run_tests.ps1

runs everything below except the speed and release checks. It takes about three minutes, four runners at a time, and opens windows that should be left alone. The tests get a profile folder of their own, so your saves are safe.

**Judge a run by its `RESULT` line, never by the exit code.** Godot can end with 0 although a script did not even load. A run without that line has failed.

## Runners

One by one: `& $godot --path godot -s res://tests/run_<name>.gd <engine flags> -- <game flags>`. "Window" means no `--headless`. Each file's first lines hold its exact command.

| Runner | Proves | Checks | Needs |
| --- | --- | --- | --- |
| `run_parity` | Every step of the recorded Python games gives the same answer | 2904 | |
| `run_unit` | Small cases worked out by hand | 182 | |
| `run_scene_smoke` | The real scene ends each turn where the rules say | 1675 | |
| `run_orbit` | Camera maths, and what each key means from every view | 1045 | |
| `run_kit` | Each wall, door and lock shows what the rules say, after every turn | 23770 | |
| `run_anim` | The right clip plays, and feet stay on the floor | 2904 | |
| `run_vision` | Each beam lights exactly the rooms that guard sees | 3198 | |
| `run_lighting` | Every lamp stays in its room | 181077 | |
| `run_assets` | Licence and source for every asset | 279 | |
| `run_save` | Saves and scores, 30 ways to damage one, 500 random ones | 2786 | |
| `run_audio` | Buses, files, and which sound plays when | 1044 | |
| `run_settings` | Each setting does what it says, and bad files do no harm | 278 | window |
| `run_play` | Level 1 with real keys, at High and at Low | 62 each | window |
| `run_ui` | Every screen at six sizes, and the whole way through with real input | 168104 to 168877, and 635 | window, `--part=screens` and `--part=flow` |
| `run_readability` | Everything that matters stands out, on every tier | 753 twice | window |
| `run_quality` | What each tier switches on | 140 | window |
| `run_gi` | No light leaks through walls | 11 | window |
| `run_quality -- --budget` | Speed in the editor | 13 | window, mains power, nothing else running |
| `check_release.ps1 -Plant` | The packed build | 53 | the same |

The number of `run_ui` checks varies a little, because it looks at what is on screen.

`run_save` and `run_audio` want `--fixed-fps 60 -- --deterministic --data-dir=<folder>`. All four Phase 4 runners refuse to start without `--data-dir`.

## Method

- **An independent answer.** The rules are compared with the Python engine, not with themselves. The expected sounds of a whole game were worked out from Python's recordings, and the vision test reads the recordings too.
- **Tests are tested.** For every new runner I planted a bug on a copy of the project and watched it fail:

| Planted | Runner | Failures |
| --- | --- | --- |
| Two texts of the HUD on top of each other | `UI` | 327 |
| Ranges of settings not enforced | `SETTINGS` | 2 |
| The turn count of a save not checked | `SAVE` | 1 |
| An equal score replaces the best | `SAVE` | 2 |
| The key's event missing from the sound table | `AUDIO` | 3 |
| A build without the level file | `RELEASE` | found out |

- **Negative controls.** `run_save` also runs a wrong saver, one that keeps the turn count but not the moves, and requires that it is refused.
- **The same every time.** `--deterministic` holds flicker, dust and grain still, and `--fixed-fps 60` makes each frame the same step in time. Random tests have fixed seeds.
- **Pictures are measured**: contrast against what is really behind a thing, and differences as a mean out of 255.
- **Any engine warning fails a test** in the newer runners, through `LogWatch`.
- **Measured, not assumed.** Saving on another thread, the shader baker, the HUD as rails and haze for pictures only were all decided by numbers, which the phase reports give.

## What no test covers

How it sounds. Whether it is fun. Other computers, graphics cards and screens. Windows' own scaling, alt-tab, sleep, and antivirus programs. `docs/TESTPLAN.md` is for those.
