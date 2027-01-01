class_name SafeFile
extends RefCounted
## Small text files that survive a crash: the new one is written beside the old
## one and checked before it takes its place, and the old one stays as `.bak`.
## At every moment at least one good copy is on the disk.

const FRESH := ".tmp"
const BACKUP := ".bak"


## `problem_with` reads the text back and says what is wrong with it, or "".
## Returns what went wrong, or "".
static func write(path: String, text: String, problem_with: Callable) -> String:
	DataFolder.prepare(path)
	var fresh := path + FRESH
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		return "can't write %s (%s)" % [fresh, error_string(FileAccess.get_open_error())]
	file.store_string(text)
	file.close()
	var problem: String = problem_with.call(read(fresh, text.length() + 1))
	if problem != "":
		return "the new file is not right: %s" % problem
	# From here on the fresh file is a good copy, so the old backup may go.
	if FileAccess.file_exists(path):
		var error := DirAccess.rename_absolute(path, path + BACKUP)
		if error != OK:
			return "can't keep a backup (%s)" % error_string(error)
	var moved := DirAccess.rename_absolute(fresh, path)
	return "" if moved == OK else "can't put the new file in place (%s)" % error_string(moved)


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP)


static func remove(path: String) -> void:
	for ending: String in ["", BACKUP, FRESH]:
		if FileAccess.file_exists(path + ending):
			DirAccess.remove_absolute(path + ending)


## The text, or "" if there is no such file or it is larger than `limit` bytes.
## Anything that is not plain ASCII, which is all we write, becomes "".
static func read(path: String, limit: int) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > limit:
		return ""
	var bytes := file.get_buffer(file.get_length())
	var text := "" if bytes.has(0) else bytes.get_string_from_ascii()
	# Checked here, because decoding bad text would fill the log with errors.
	return text if text.length() == bytes.size() and text.to_ascii_buffer() == bytes else ""
