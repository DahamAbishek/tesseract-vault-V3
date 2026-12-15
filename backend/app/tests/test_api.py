"""
HTTP API tests: the request/response contract the frontend will use.
"""
from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def _new_game() -> dict:
    response = client.post("/games", json={"level_id": "level-01"})
    assert response.status_code == 201
    return response.json()


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_levels_are_listed():
    levels = client.get("/levels").json()
    assert {"level_id": "level-01", "name": "First Turn"} in levels


def test_new_game_returns_the_starting_state():
    game = _new_game()
    assert game["state"]["turn_count"] == 0
    assert game["state"]["player_position"] == [0, 0, 0]
    assert len(game["state"]["rooms"]) == 27
    assert sorted(game["legal_steps"]) == ["+x", "+z"]
    assert game["can_interact"] is False
    assert game["after_action"] is None  # no turn has been played
    assert client.get(f"/games/{game['game_id']}").json()["state"] == game["state"]


def test_unknown_level_and_game_are_404():
    assert client.post("/games", json={"level_id": "nope"}).status_code == 404
    assert client.get("/games/nope").status_code == 404


def test_legal_move_advances_the_game():
    game = _new_game()
    response = client.post(f"/games/{game['game_id']}/moves", json={"action": "step", "direction": "+x"})
    assert response.status_code == 200
    body = response.json()
    assert body["state"]["player_position"] == [1, 0, 0]
    assert body["state"]["turn_count"] == 1
    assert body["events"]
    assert body["after_action"]["player_position"] == [1, 0, 0]


def test_illegal_move_is_400_and_consumes_no_turn():
    game = _new_game()
    response = client.post(f"/games/{game['game_id']}/moves", json={"action": "step", "direction": "+y"})
    assert response.status_code == 400
    assert client.get(f"/games/{game['game_id']}").json()["state"]["turn_count"] == 0


def test_malformed_move_is_422():
    game = _new_game()
    response = client.post(f"/games/{game['game_id']}/moves", json={"action": "teleport"})
    assert response.status_code == 422


def test_full_game_to_a_win_then_409():
    game_id = _new_game()["game_id"]
    moves = [
        {"action": "step", "direction": "+x"},
        {"action": "rotate", "axis": "y", "layer_index": 2, "clockwise": False},
        {"action": "rotate", "axis": "x", "layer_index": 0, "clockwise": False},
        {"action": "step", "direction": "-x"},
        {"action": "interact"},
    ]
    for move in moves:
        response = client.post(f"/games/{game_id}/moves", json=move)
        assert response.status_code == 200, response.text
    assert response.json()["state"]["status"] == "won"
    assert client.post(f"/games/{game_id}/moves", json={"action": "wait"}).status_code == 409


def test_response_says_which_doors_are_open_and_what_guards_see():
    game = client.post("/games", json={"level_id": "level-01"}).json()
    state = game["state"]
    joined = [other for pair in game["open_doorways"] for other in pair if state["player_position"] in pair]
    assert len(joined) // 2 == len(game["legal_steps"])
    assert len({tuple(map(tuple, pair)) for pair in game["open_doorways"]}) == len(game["open_doorways"])
    for guard in state["guards"]:
        assert guard["position"] in game["guard_sight"][guard["guard_id"]]
