# Frontend — Tesseract Vault Client

Vite + React + TypeScript + React Three Fiber. Pure rendering client — never
mutates game state directly (see `../docs/TESSERACT_VAULT_GDD.md`, section 6).

## Setup (Windows / PowerShell)

    cd frontend
    npm install

## Run (dev server with HMR)

The game needs the backend running too (see `../backend/README.md`). In a
second terminal:

    npm run dev

Then open http://localhost:5173. The API address defaults to
`http://127.0.0.1:8000`; set `VITE_API_URL` to change it.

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

- `src/api/`: HTTP client for the backend.
- `src/state/`: types mirroring the backend, and the store holding its latest answer.
- `src/scene/`: the 3D vault. `TurnMotion.tsx` animates between the states the backend sends.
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
