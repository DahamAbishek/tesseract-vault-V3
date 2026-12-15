# Backend — Tesseract Vault Engine

FastAPI service that owns game state, rotation math, and pathfinding. See `../docs/TESSERACT_VAULT_GDD.md`.

## Setup (Windows / PowerShell)

    cd backend
    python -m venv .venv
    .\.venv\Scripts\Activate.ps1
    pip install -e ".[dev]"

If activation fails with a script-execution error, run once (per machine, not per project):

    Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

## Run

    uvicorn app.main:app --reload

Confirm it's up at http://127.0.0.1:8000/health

## Test

    pytest
