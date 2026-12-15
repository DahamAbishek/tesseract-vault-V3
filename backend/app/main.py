"""
FastAPI entrypoint for The Tesseract Vault backend.

This process is the single source of truth for game state (see
docs/TESSERACT_VAULT_GDD.md). The frontend never mutates state directly —
it sends intents here and renders whatever state comes back.

Routes are stubbed out for now; real logic lands once core/matrix.py and
core/pathfinding.py exist.
"""
from fastapi import FastAPI, WebSocket

app = FastAPI(title="Tesseract Vault Engine", version="0.1.0")


@app.get("/health")
async def health_check() -> dict[str, str]:
    """Basic liveness check so we can confirm the server is reachable from the frontend."""
    return {"status": "ok"}


@app.websocket("/ws/vault")
async def vault_stream(websocket: WebSocket) -> None:
    """
    Streams VaultState deltas to the frontend (guard ticks, door state changes)
    so the client doesn't have to poll. Placeholder until VaultState
    (core/models.py) and the turn-resolution loop exist.
    """
    await websocket.accept()
    await websocket.send_json({"type": "connected", "message": "Tesseract Vault stream placeholder"})
    await websocket.close()
