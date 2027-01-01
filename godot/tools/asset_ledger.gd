class_name AssetLedger
extends RefCounted
## Reads the table in ASSETS.md.

const PATH := "res://ASSETS.md"
const COLUMNS: Array[String] = ["path", "name", "author", "source", "licence"]


static func text() -> String:
	# Git may have changed the line ends.
	return FileAccess.get_file_as_string(PATH).replace("\r", "")


static func rows() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for line in text().split("\n"):
		if not line.begins_with("| `"):
			continue
		var cells := line.split("|")
		var row := {}
		for i in COLUMNS.size():
			row[COLUMNS[i]] = cells[i + 1].strip_edges().replace("`", "")
		found.append(row)
	return found
