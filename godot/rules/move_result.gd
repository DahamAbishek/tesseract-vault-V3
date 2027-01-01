class_name MoveResult
extends RefCounted
## What VaultGame.play_move() returns: a view, or the reason there isn't one.

var ok: bool = false
## Null when the move was illegal. The game is unchanged then.
var view: GameView
var error_message: String = ""


static func success(game_view: GameView) -> MoveResult:
	var result := MoveResult.new()
	result.ok = true
	result.view = game_view
	return result


static func failure(message: String) -> MoveResult:
	var result := MoveResult.new()
	result.error_message = message
	return result
