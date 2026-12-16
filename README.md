# The Tesseract Vault

A 3D isometric puzzle/stealth game built on the matrix logic of a Rubik's Cube.

Full design context lives in [`docs/TESSERACT_VAULT_GDD.md`](docs/TESSERACT_VAULT_GDD.md).

## Structure

- `backend/` — Python reference engine: where rules and levels are designed and tested, with an optional FastAPI service. See `backend/README.md`.
- `frontend/` — the game itself: a React Three Fiber scene with the rules built in, so it runs offline. See `frontend/README.md`.
- `docs/` — design documentation.

## Architecture, in one paragraph

One engine is the single source of truth for game state: the 3×3×3 room-cell matrix, rotation transforms, connectivity, and pathfinding. The scene and HUD send it the player's moves and draw whatever state comes back; they never work out a rule themselves. Turn-based, not real-time, by design.

The GDD has that engine running on a Python server. The game now ships with a TypeScript port of it (`frontend/src/engine/`) so that it can be played offline, for example as an Android app. The Python engine stays the reference: levels are exported from it, and recorded games check that both give exactly the same answer to every move.

## Environment

Windows 11, PowerShell, RTX 5050 laptop GPU (hybrid graphics — see `frontend/README.md` for a one-time setting to make sure the browser actually uses it). Python 3.11+, Node 20+.
