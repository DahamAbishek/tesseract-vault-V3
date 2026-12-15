# The Tesseract Vault

A 3D isometric puzzle/stealth game built on the matrix logic of a Rubik's Cube.

Full design context lives in [`docs/TESSERACT_VAULT_GDD.md`](docs/TESSERACT_VAULT_GDD.md).

## Structure

- `backend/` — FastAPI service; owns all game state, rotation math, and pathfinding. See `backend/README.md`.
- `frontend/` — React Three Fiber rendering client. See `frontend/README.md`.
- `docs/` — design documentation.

## Architecture, in one paragraph

The backend is the single source of truth for game state: the 3×3×3 room-cell matrix, rotation transforms, connectivity, and pathfinding all live and execute there. The frontend renders whatever state the backend reports and sends player intents back over REST/WebSocket — it never mutates state locally. Turn-based, not real-time, by design. See the GDD for the full reasoning.

## Environment

Windows 11, PowerShell, RTX 5050 laptop GPU (hybrid graphics — see `frontend/README.md` for a one-time setting to make sure the browser actually uses it). Python 3.11+, Node 20+.
