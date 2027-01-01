class_name RunRecord
extends RefCounted
## One run as a list of moves: what a save and a best score are made of.
## Reading never trusts the text. It gives a record, or the reason there is
## none, in words for the player.

const FORMAT := 1
const BIGGEST_FILE := 2 * 1024 * 1024
## Far beyond any real run, and still replayed in about a second.
const MOST_MOVES := 2000
## The keys each action must have, and nothing else.
const ACTION_KEYS: Dictionary[String, Array] = {
	VaultMove.ROTATE: ["action", "axis", "layer_index", "clockwise"],
	VaultMove.STEP: ["action", "direction"],
	VaultMove.WAIT: ["action"],
	VaultMove.INTERACT: ["action"],
}
const KEYS: Array[String] = ["format", "game_version", "level_id", "fingerprint", "moves", "turn_count", "saved_at"]

## Why it can't be used, or "".
var problem := ""
var level_id := ""
var fingerprint := ""
var moves: Array[VaultMove] = []
var turn_count := 0
var saved_at := 0


static func of(for_level: String, with_moves: Array[VaultMove], turns: int) -> RunRecord:
	var record := RunRecord.new()
	record.level_id = for_level
	record.fingerprint = GameSession.fingerprint(for_level)
	record.moves = with_moves
	record.turn_count = turns
	record.saved_at = int(Time.get_unix_time_from_system())
	return record


static func _refused(why: String) -> RunRecord:
	var record := RunRecord.new()
	record.problem = why
	return record


# --- writing ---------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"format": FORMAT,
		"game_version": AppInfo.version(),
		"level_id": level_id,
		"fingerprint": fingerprint,
		"moves": moves.map(move_to_dict),
		"turn_count": turn_count,
		"saved_at": saved_at,
	}


## The encoding that VaultMove.from_dict reads, which can't write it.
static func move_to_dict(move: VaultMove) -> Dictionary:
	match move.action:
		VaultMove.ROTATE:
			return {"action": move.action, "axis": move.axis, "layer_index": move.layer_index, "clockwise": move.clockwise}
		VaultMove.STEP:
			return {"action": move.action, "direction": move.direction}
	return {"action": move.action}


# --- reading ------------------------------------------------------------------------------------

static func from_text(text: String) -> RunRecord:
	if text == "":
		return _refused("The file is empty, too big or not text.")
	var parser := JSON.new()
	# parse() and not parse_string(), which writes errors to the log.
	if parser.parse(text) != OK or not parser.data is Dictionary:
		return _refused("The file is damaged.")
	return from_dict(parser.data)


static func from_dict(data: Dictionary) -> RunRecord:
	var format: Variant = data.get("format")
	if _is_whole(format) and format > FORMAT:
		return _refused("It was saved by a newer version of the game.")
	if not _is_whole(format) or format != FORMAT:
		return _refused("The file has no format this game knows.")
	for key in KEYS:
		if not data.has(key):
			return _refused("The file is damaged: '%s' is missing." % key)
	if not data["level_id"] is String or not data["fingerprint"] is String or not data["moves"] is Array \
			or not _is_whole(data["turn_count"]) or not _is_whole(data["saved_at"]):
		return _refused("The file is damaged: a value has the wrong type.")
	var record := RunRecord.new()
	record.level_id = data["level_id"]
	record.fingerprint = data["fingerprint"]
	record.turn_count = int(data["turn_count"])
	record.saved_at = int(data["saved_at"])
	if (data["moves"] as Array).size() > MOST_MOVES:
		return _refused("The run is too long to load.")
	for move: Variant in data["moves"]:
		if not _is_move(move):
			return _refused("The file is damaged: move %d makes no sense." % (record.moves.size() + 1))
		record.moves.append(VaultMove.from_dict(move))
	return record


static func _is_move(data: Variant) -> bool:
	if not data is Dictionary or not data.get("action") is String or not ACTION_KEYS.has(data["action"]):
		return false
	var keys: Array = ACTION_KEYS[data["action"]]
	if data.size() != keys.size() or not data.has_all(keys):
		return false
	match data["action"]:
		VaultMove.STEP:
			return data["direction"] is String and VaultTypes.DIRECTION_VECTOR.has(data["direction"])
		VaultMove.ROTATE:
			return data["axis"] is String and data["axis"] in VaultTypes.AXES and data["clockwise"] is bool \
					and _is_whole(data["layer_index"]) and data["layer_index"] >= 0 and data["layer_index"] < VaultTypes.GRID_SIZE
	return true


## JSON numbers arrive as floats.
static func _is_whole(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value == floorf(value) and absf(value) < 1e15


## Plays the run through the rules. Returns the views after each move, the
## opening first, or nothing and sets `problem`.
func replay() -> Array[GameView]:
	if problem != "":
		return []
	if not GameSession.knows(level_id):
		return _fail("It belongs to a level this game does not have.")
	if fingerprint != GameSession.fingerprint(level_id):
		return _fail("The level has changed since it was saved.")
	var views := GameSession.replay(level_id, moves)
	if views.size() <= moves.size():
		return _fail("Move %d is not possible." % views.size())
	if views[-1].state.turn_count != turn_count:
		return _fail("Its turn count does not match its moves.")
	return views


func _fail(why: String) -> Array[GameView]:
	problem = why
	return []
