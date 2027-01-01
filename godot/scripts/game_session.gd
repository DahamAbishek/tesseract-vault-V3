class_name GameSession
extends RefCounted
## The one way game flow happens. Holds the current state, asks the rules for
## the next one, and announces it. Knows nothing about how it is drawn.

signal game_started(view: GameView)
signal turn_played(before: VaultState, move: VaultMove, view: GameView)
## No turn was used.
signal move_rejected(message: String)

var level_number: int = 0
var view: GameView


func level_id() -> String:
	return VaultGame.levels()[level_number]["level_id"]


func level_name() -> String:
	return VaultGame.levels()[level_number]["name"]


func level_count() -> int:
	return VaultGame.levels().size()


## Wraps around at either end of the list.
func start_level(number: int) -> void:
	level_number = posmod(number, level_count())
	start_from(VaultGame.start_game(level_id()))


## Starts from any position. Tests use this to set up their own.
func start_from(start: GameView) -> void:
	view = start
	game_started.emit(view)


func restart() -> void:
	start_level(level_number)


func play(move: VaultMove) -> MoveResult:
	var before := view.state
	var result := VaultGame.play_move(before, move)
	if result.ok:
		view = result.view
		turn_played.emit(before, move, view)
	else:
		move_rejected.emit(result.error_message)
	return result
