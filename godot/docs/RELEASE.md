# Release

## Build

Needs the Godot 4.8 export templates (only the Windows x86_64 ones are used). From the repository root:

    powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\build_release.ps1

It exports with the preset in `export_presets.cfg`, adds `README.txt` and `THIRD_PARTY.txt`, packs everything into `godot\build\TesseractVault-<version>-windows-x64.zip`, and prints the size and SHA-256. A window opens for a moment, because the shader baker needs the real renderer. `godot\build` is not in git. The hash differs from build to build, even without a change, because the zip holds dates.

For a new version, change `config/version` in `project.godot` and the two version lines in `export_presets.cfg`.

## Check

    powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\check_release.ps1 -Plant

On mains power, with nothing else running. It unpacks the zip into a new folder, starts the game from another one with no Godot on the `PATH` and an empty profile, twice, and reads the report of its self-test. `-Plant` also builds a release without the levels and requires that the check fails on it.

`TesseractVault.exe -- --selftest` does the inner part by hand and takes about 75 seconds. It writes to a temporary folder, never to your saves. `--selftest-quick` leaves out the speed.

## What is in the preset, and why

| Option | Value | Reason |
| --- | --- | --- |
| Embed PCK | on | One file to start, none to lose. Both ways worked, with the icon |
| Shader baker | on | Shorter first start, see below |
| Icon | `resources/icon.png` | Godot 4.8 writes it itself. `rcedit` is not needed |
| D3D12 files | automatic | The templates contain none, and the game runs on what Windows has |
| Left out | tests, docs, tools, the editor plugin | |

## Measured

RTX 5050 Laptop, mains power, Windows power plan Balanced, 1920x1080, vsync off.

**Shader baker**, three first starts each with an empty profile. The graphics driver keeps a cache of its own that I did not clear, so the very first run without the baker (9.3 s) is the nearest to a new computer.

| | Off | On |
| --- | --- | --- |
| First start until the menu shows | 9.3, 5.1, 4.7 s | 2.8, 2.7, 2.6 s |
| Second start | 2.5, 2.5, 2.4 s | 3.4, 2.2, 2.1 s |
| Worst frame of the first game | 24 to 36 ms | 23 to 33 ms |
| Size on disk | 139 MB | 149 MB |
| Export | 7 s | 15 to 35 s |

Speed and size of the build are in `PHASE4_REPORT.md`.

## Known issues

- The program is not signed. SmartScreen warns.
- If the levels were missing from the package, the game would crash instead of explaining itself. The check makes sure they are there.
- Cinematic has no speed budget, and is not in the menu.
