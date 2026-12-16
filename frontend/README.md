# Frontend — The Tesseract Vault

Vite + React + TypeScript + React Three Fiber. The whole game runs here, with
no server: the rules are in `src/engine/`, and everything else only draws what
the engine says.

## Setup (Windows / PowerShell)

    cd frontend
    npm install

## Run (dev server with HMR)

    npm run dev

Then open http://localhost:5173.

## Test

    npm test

Replays games recorded by the Python engine (`tests/replays.json`) and checks
that this one gives exactly the same answer to every move. For a bigger batch,
from the `backend` folder:

    python -m tools.export_frontend --games 2000 --seed 7 --out big.json
    cd ../frontend; $env:REPLAYS = "../backend/big.json"; npm test; Remove-Item Env:REPLAYS

## Controls

| Action | Keys |
| --- | --- |
| Step along the screen diagonals | `W` up-right, `D` down-right, `S` down-left, `A` up-left |
| Climb up / down | `R` / `F` |
| Pick a layer (outlines it, free) | `1`-`9`, `Esc` to clear |
| Turn the picked layer | `Q` counter-clockwise, `E` clockwise |
| Wait a turn | `Space` |
| Grab the gold or the key | `G` |
| Show only the floor you're on | `V` |

Arrows and turn directions follow what you see, even after orbiting the camera.

## Structure

- `src/engine/`: the rules, ported from `../backend/app/core/`. Pure functions, no React. `levels.json` is generated (see `../backend/README.md`).
- `src/state/`: the store holding the current game and playing turns back as animations.
- `src/scene/`: the 3D vault. `TurnMotion.tsx` animates between the states the engine gives.
- `src/scene/characters/`: the boy, the police officers and the gold, built from simple shapes in code (no model files).
- `src/ui/`: HUD, keyboard and camera-relative controls.

## GPU note

This machine has hybrid graphics (Intel iGPU + RTX 5050). If the vault
looks laggy, or the fan never spins up under load, check
`chrome://gpu` — the active adapter should read RTX 5050, not Intel. If it
doesn't: Settings -> System -> Display -> Graphics -> set your browser to
High performance, and mirror that assignment in NVIDIA Control Panel ->
Manage 3D Settings -> Program Settings.

## Build

    npm run build
