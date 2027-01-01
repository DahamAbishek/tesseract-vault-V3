class_name VaultGame
extends RefCounted
## What the rest of the app uses to play. Port of frontend/src/engine/game.ts.
## The levels come from the Python project (backend/tools/export_godot.py).

const LEVELS_PATH := "res://data/levels.json"

static var _levels: Array = []


## Entries of {level_id, name, start}, in playing order.
static func levels() -> Array:
	if _levels.is_empty():
		_levels = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	return _levels


## The level's opening position, or null for an unknown id.
static func start_game(level_id: String) -> GameView:
	for level: Dictionary in levels():
		if level["level_id"] == level_id:
			return GameView.describe(VaultState.from_dict(level["start"]))
	push_error("No level with id %s" % level_id)
	return null


## Plays one turn on `state`, which is left untouched.
static func play_move(state: VaultState, move: VaultMove) -> MoveResult:
	var turn := VaultTurn.play_turn(state, move)
	if not turn.ok:
		return MoveResult.failure(turn.error_message)
	return MoveResult.success(GameView.describe(turn.state, turn))


## The game after `moves`, or the first failure if they don't fit the level.
static func resume_game(level_id: String, moves: Array[VaultMove]) -> MoveResult:
	var result := MoveResult.success(start_game(level_id))
	for move in moves:
		result = play_move(result.view.state, move)
		if not result.ok:
			return result
	return result
