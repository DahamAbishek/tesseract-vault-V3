# Backend — Tesseract Vault Engine

The reference engine: game state, rotation math, pathfinding and the levels. See `../docs/TESSERACT_VAULT_GDD.md`.

The game itself runs on a TypeScript port of this engine (`../frontend/src/engine/`) and doesn't need this service. Rules and levels are still designed and tested here first.

## After changing a rule or a level

    python -m tools.export_frontend

This writes the levels the game uses and a set of recorded games. `pytest` fails if you forget. If a rule changed, change the TypeScript too, then run `npm test` in `frontend`: it replays the recorded games and fails on any difference. Every level also needs a known solution in `app/levels/solutions.py`.

## Setup (Windows / PowerShell)

    cd backend
    python -m venv .venv
    .\.venv\Scripts\Activate.ps1
    pip install -e ".[dev]"

If activation fails with a script-execution error, run once (per machine, not per project):

    Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

## Run

    uvicorn app.main:app --reload

Confirm it's up at http://127.0.0.1:8000/health. Interactive API docs: http://127.0.0.1:8000/docs

## API

The service is optional, for playing or testing over HTTP. It owns all game state; clients only send moves. Games live in memory, so restarting the server clears them.

| Route | What it does |
| --- | --- |
| `GET /levels` | List levels (`level_id`, `name`) |
| `POST /games` `{"level_id": "level-01"}` | Start a game, returns `{game_id, level_id, state, events, legal_steps, can_interact, open_doorways, guard_sight}` |
| `GET /games/{game_id}` | Current state |
| `POST /games/{game_id}/moves` | Play one turn, returns the same shape with the new state and an `events` log |

Move bodies, tagged by `action`:

    {"action": "step", "direction": "+x"}
    {"action": "rotate", "axis": "y", "layer_index": 2, "clockwise": false}
    {"action": "wait"}
    {"action": "interact"}

The reply to a move also has `after_action`: the vault after the player's action but before the guards responded, so a client can animate the turn in two beats.

An illegal move returns 400 and uses no turn. A move after the game ends returns 409.

## Turn rules (core/engine.py)

1. The player acts (step through an aligned door, rotate a layer, wait, or pick up the key or the gold). Locked rooms need the key. One key opens them all, and guards don't need it.
2. Walking into a guard's room is an instant loss.
3. Standing on the exit while carrying the objective wins, before guards act.
4. Each guard takes one patrol step (pathing back to its route if a rotation carried it off), then looks: its own room plus the room through an aligned door it's facing. Seen = one level up (Unaware → Suspicious → Alerted); out of sight, Suspicious cools to Unaware.
5. Any guard Alerted = loss.

A turn carries the people in its layer along with their rooms, but they stay upright: gravity always points down (world -y). A guard's line of sight turns with the room too, but always stays level: guards never look through the floor or ceiling, and a turn or climb that would tip them up or down leaves them looking the way they were.

## Test

    pytest
