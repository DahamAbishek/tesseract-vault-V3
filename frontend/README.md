# Frontend — Tesseract Vault Client

Vite + React + TypeScript + React Three Fiber. Pure rendering client — never
mutates game state directly (see `../docs/TESSERACT_VAULT_GDD.md`, section 6).

## Setup (Windows / PowerShell)

    cd frontend
    npm install

## Run (dev server with HMR)

    npm run dev

## GPU note

This machine has hybrid graphics (Intel iGPU + RTX 5050). If the rotating
cube on load looks laggy, or the fan never spins up under load, check
`chrome://gpu` — the active adapter should read RTX 5050, not Intel. If it
doesn't: Settings -> System -> Display -> Graphics -> set your browser to
High performance, and mirror that assignment in NVIDIA Control Panel ->
Manage 3D Settings -> Program Settings.

## Build

    npm run build
