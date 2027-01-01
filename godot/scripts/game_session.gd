class_name GameSession
extends RefCounted
## The one way game flow happens. Holds the current state, asks the rules for
## the next one, and announces it. Knows nothing about how it is drawn.

signal game_started(view: GameView)
## A saved run is back. `views` are its positions, the opening first.
signal game_resumed(views: Array[GameView], moves: Array[VaultMove])
signal turn_played(before: VaultState, move: VaultMove, view: GameView)
## No turn was used.
signal move_rejected(message: String)

var level_number: int = 0
var view: GameView
## Every move accepted since the level began: with the level, the whole run.
var moves: Array[VaultMove] = []

static var _fingerprints: Dictionary[String, String] = {}


func level_id() -> String:
	return VaultGame.levels()[level_number]["level_id"]


func level_name() -> String:
	return VaultGame.levels()[level_number]["name"]


func level_count() -> int:
	return VaultGame.levels().size()


static func level_ids() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(VaultGame.levels().map(func(level: Dictionary) -> String: return level["level_id"]))
	return ids


static func knows(id: String) -> bool:
	return _number_of(id) >= 0


## Changes whenever anything about the level does.
static func fingerprint(id: String) -> String:
	if not _fingerprints.has(id):
		_fingerprints[id] = JSON.stringify(VaultGame.levels()[_number_of(id)]).sha256_text()
	return _fingerprints[id]


static func name_of(id: String) -> String:
	return VaultGame.levels()[_number_of(id)]["name"]


func start_level_id(id: String) -> void:
	start_level(_number_of(id))


static func _number_of(id: String) -> int:
	return VaultGame.levels().find_custom(func(level: Dictionary) -> bool: return level["level_id"] == id)


## Wraps around at either end of the list.
func start_level(number: int) -> void:
	level_number = posmod(number, level_count())
	start_from(VaultGame.start_game(level_id()))


## Starts from any position. Tests use this to set up their own.
func start_from(start: GameView) -> void:
	moves = []
	view = start
	game_started.emit(view)


func restart() -> void:
	start_level(level_number)


## One move on any position, without touching the game that is being played.
static func try_move(from: GameView, move: VaultMove) -> MoveResult:
	return VaultGame.play_move(from.state, move)


## The opening and the position after each move, up to the first one that the
## rules refuse. That includes any move after the end.
static func replay(id: String, with_moves: Array[VaultMove]) -> Array[GameView]:
	var views: Array[GameView] = [VaultGame.start_game(id)]
	for move in with_moves:
		var result := try_move(views[-1], move)
		if not result.ok:
			break
		views.append(result.view)
	return views


## Goes on with a run. All or nothing: a move that doesn't fit changes nothing.
func resume(id: String, with_moves: Array[VaultMove]) -> bool:
	if not knows(id):
		return false
	var views := replay(id, with_moves)
	if views.size() <= with_moves.size():
		return false
	level_number = _number_of(id)
	moves = with_moves.duplicate()
	view = views[-1]
	game_resumed.emit(views, moves)
	return true


func play(move: VaultMove) -> MoveResult:
	var before := view.state
	var result := VaultGame.play_move(before, move)
	if result.ok:
		view = result.view
		moves.append(move)
		turn_played.emit(before, move, view)
	else:
		move_rejected.emit(result.error_message)
	return result
