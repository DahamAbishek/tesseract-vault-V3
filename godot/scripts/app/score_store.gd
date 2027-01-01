class_name ScoreStore
extends RefCounted
## The fewest turns each level was won in, with the moves that did it. A record
## counts only while replaying its moves really wins in that many turns.

const FILE := "scores.json"
const FORMAT := 1

var _best: Dictionary[String, RunRecord] = {}
## A newer game wrote the file. We can't read it, and must not destroy it.
var _hands_off := false
var _writer := BackgroundWriter.new()


static func path() -> String:
	return DataFolder.path_of(FILE)


func load_all() -> void:
	flush()
	_best.clear()
	_hands_off = false
	for ending: String in ["", SafeFile.BACKUP]:
		if not FileAccess.file_exists(path() + ending):
			continue
		var parser := JSON.new()
		if parser.parse(SafeFile.read(path() + ending, RunRecord.BIGGEST_FILE)) != OK or not _is_ours(parser.data):
			print("The scores can't be read: ", path() + ending)
			continue
		if _hands_off:
			print("The scores were written by a newer version and are left alone.")
			return
		_take(parser.data["records"])
		return


func _is_ours(data: Variant) -> bool:
	if not data is Dictionary or not RunRecord._is_whole(data.get("format")):
		return false
	_hands_off = data["format"] > FORMAT
	return _hands_off or data["format"] == FORMAT and data.get("records") is Dictionary


func _take(records: Dictionary) -> void:
	for level_id: Variant in records:
		var record := RunRecord.from_dict(records[level_id]) if records[level_id] is Dictionary \
				else RunRecord._refused("It is damaged.")
		if record.problem == "" and record.level_id != level_id:
			record.problem = "It belongs to another level."
		if not _wins(record):
			print("A best score is discarded. %s: %s" % [level_id, record.problem])
			continue
		_best[record.level_id] = record


static func _wins(record: RunRecord) -> bool:
	var views := record.replay()
	if record.problem == "" and views[-1].state.status != VaultTypes.WON:
		record.problem = "Its moves don't win."
	return record.problem == ""


## Turns of the best win, or 0 if the level was never won.
func best(level_id: String) -> int:
	return _best[level_id].turn_count if _best.has(level_id) else 0


## Returns whether this is a new best. A tie is not.
func offer(level_id: String, moves: Array[VaultMove], turn_count: int) -> bool:
	if best(level_id) > 0 and turn_count >= best(level_id):
		return false
	var record := RunRecord.of(level_id, moves.duplicate(), turn_count)
	if not _wins(record):
		print("A score is not kept. %s: %s" % [level_id, record.problem])
		return false
	_best[level_id] = record
	_save()
	return true


func _save() -> void:
	if _hands_off:
		return
	var records := {}
	for level_id in _best:
		records[level_id] = _best[level_id].to_dict()
	var text := JSON.stringify({"format": FORMAT, "records": records})
	_writer.start(_write.bind(text))


func flush() -> void:
	_writer.flush()


static func _write(text: String) -> void:
	var problem := SafeFile.write(path(), text, func(back: String) -> String: return "" if back == text else "it reads back differently")
	if problem != "":
		print("The scores can't be saved: ", problem)
