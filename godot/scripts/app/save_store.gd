class_name SaveStore
extends RefCounted
## The run in progress of each level: one file per level, in saves/.

const FOLDER := "saves"

## The last run that was written and proven. The next one is nearly always the
## same plus one move, so only that move has to be replayed: a whole replay
## after every turn would get slower and slower.
var _proven: RunRecord
var _proven_view: GameView
var _writer := BackgroundWriter.new()
## The level of the last save_later().
var _writing := ""


static func path_of(level_id: String) -> String:
	return DataFolder.path_of(FOLDER).path_join(level_id + ".json")


func has(level_id: String) -> bool:
	flush()
	return SafeFile.exists(path_of(level_id))


## For the game itself: takes no time, and is on the disk a moment later.
func save_later(level_id: String, moves: Array[VaultMove], turn_count: int) -> void:
	if level_id != _writing:
		# Only a newer save of the SAME level may take the place of one that waits.
		flush()
		_writing = level_id
	_writer.start(_save_and_report.bind(level_id, moves.duplicate(), turn_count))


func _save_and_report(level_id: String, moves: Array[VaultMove], turn_count: int) -> void:
	var problem := _write(level_id, moves, turn_count)
	if problem != "":
		print("The run can't be saved: ", problem)


func poll() -> void:
	_writer.poll()


func flush() -> void:
	_writer.flush()


## Returns what went wrong, or "".
func save(level_id: String, moves: Array[VaultMove], turn_count: int) -> String:
	flush()
	return _write(level_id, moves, turn_count)


func _write(level_id: String, moves: Array[VaultMove], turn_count: int) -> String:
	if moves.size() > RunRecord.MOST_MOVES:
		return "the run is too long to save"
	var record := RunRecord.of(level_id, moves.duplicate(), turn_count)
	return SafeFile.write(path_of(level_id), JSON.stringify(record.to_dict()), _problem_with)


func _problem_with(text: String) -> String:
	var found := RunRecord.from_text(text)
	if found.problem != "":
		return found.problem
	var view: GameView = null
	var known := 0
	if _proven != null and _continues(found, _proven):
		view = _proven_view
		known = _proven.moves.size()
	else:
		view = VaultGame.start_game(found.level_id)
	for i in range(known, found.moves.size()):
		var result := GameSession.try_move(view, found.moves[i])
		if not result.ok:
			return "move %d: %s" % [i + 1, result.error_message]
		view = result.view
	if view.state.turn_count != found.turn_count:
		return "the turn count is wrong"
	_proven = found
	_proven_view = view
	return ""


static func _continues(longer: RunRecord, shorter: RunRecord) -> bool:
	if longer.level_id != shorter.level_id or longer.moves.size() < shorter.moves.size():
		return false
	for i in shorter.moves.size():
		if RunRecord.move_to_dict(longer.moves[i]) != RunRecord.move_to_dict(shorter.moves[i]):
			return false
	return true


## The run, replayed and found good, or a record that says why not. Falls back
## to the backup. If neither is good, the reason is the newer file's.
func load_run(level_id: String) -> RunRecord:
	flush()
	var first: RunRecord = null
	for ending: String in ["", SafeFile.BACKUP]:
		var path := path_of(level_id) + ending
		if not FileAccess.file_exists(path):
			continue
		var record := judged(level_id, SafeFile.read(path, RunRecord.BIGGEST_FILE))
		if record.problem == "":
			if ending != "":
				print("Loaded the backup of %s." % level_id)
			return record
		if first == null:
			first = record
	return first if first != null else RunRecord._refused("There is no saved run.")


## What this text is worth as a run of that level.
static func judged(level_id: String, text: String) -> RunRecord:
	var record := RunRecord.from_text(text)
	if record.problem == "" and record.level_id != level_id:
		record.problem = "It belongs to another level."
	var views := record.replay()
	if record.problem == "" and views[-1].state.status != VaultTypes.IN_PROGRESS:
		record.problem = "The run is already over."
	return record


func discard(level_id: String) -> void:
	flush()
	SafeFile.remove(path_of(level_id))
	_proven = null


## The level played last, by the files' own times, or "". Only a file that can
## be read says when it was saved.
func latest() -> String:
	var newest := ""
	var newest_time := -1
	for level_id in GameSession.level_ids():
		if not has(level_id):
			continue
		var record := load_run(level_id)
		var time := record.saved_at if record.problem == "" else 0
		if time > newest_time:
			newest = level_id
			newest_time = time
	return newest
