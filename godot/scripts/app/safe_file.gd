class_name SafeFile
extends RefCounted
## Small text files that survive a crash: the new one is written beside the old
## one and checked before it takes its place, and the old one stays as `.bak`.
## At every moment at least one good copy is on the disk.

const FRESH := ".tmp"
const BACKUP := ".bak"
## Set in any of four bytes that is not ASCII.
const HIGH_BITS := 0x80808080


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
static func read(path: String, limit: int) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > limit:
		return ""
	return text_of(file.get_buffer(file.get_length()))


## Anything that is not plain ASCII, which is all we write, becomes "".
static func text_of(bytes: PackedByteArray) -> String:
	return bytes.get_string_from_ascii() if is_plain(bytes) else ""


## Whether it is all ASCII text. Asked before decoding, because the engine
## prints an error for every byte it can't decode, and that is slow too.
static func is_plain(bytes: PackedByteArray) -> bool:
	if bytes.has(0):
		return false
	# Four at a time: files may be 2 MB.
	var padded := bytes.duplicate()
	padded.resize(ceili(bytes.size() / 4.0) * 4)
	for at in range(0, padded.size(), 4):
		if padded.decode_u32(at) & HIGH_BITS != 0:
			return false
	return true
