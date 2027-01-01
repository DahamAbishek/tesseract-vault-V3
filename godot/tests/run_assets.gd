extends "res://tests/test_runner.gd"
## Every asset is in the ledger (ASSETS.md) with a licence and a source:
##
##   godot --headless --path godot -s res://tests/run_assets.gd

const LEDGER := "res://ASSETS.md"
const ASSETS := "res://assets"
const COLUMNS: Array[String] = ["path", "name", "author", "source url", "licence", "retrieved", "modified", "used for", "evidence"]
const ALLOWED_LICENCES: Array[String] = ["CC0", "MIT", "Apache-2.0", "CC-BY"]
## Fonts may also have this one, if its text lies next to them (Phase 4).
const FONT_LICENCE := "OFL 1.1"
## Non-commercial, share-alike and "personal use" terms are never allowed.
const BANNED: Array[String] = ["NC", "-SA", "GPL", "personal"]


func label() -> String:
	return "ASSETS"


func run() -> void:
	var rows := _read_ledger()
	check(rows.size() > 0, "the ledger has no rows")
	var listed: Dictionary[String, bool] = {}
	for row in rows:
		var path: String = row["path"].trim_prefix("`").trim_suffix("`").trim_suffix("/")
		listed[path] = true
		check(_exists("res://" + path), "%s is in the ledger but not on disk" % path)
		check(row["source url"].begins_with("https://"), "%s has no source URL" % path)
		var is_font := path.begins_with("assets/fonts/")
		if is_font:
			check(FileAccess.file_exists("res://%s/OFL.txt" % path), "%s has no licence text" % path)
		check(ALLOWED_LICENCES.any(func(licence: String) -> bool: return row["licence"].begins_with(licence))
				or is_font and row["licence"] == FONT_LICENCE,
				"%s has the licence '%s'" % [path, row["licence"]])
		check(not BANNED.any(func(word: String) -> bool: return word in row["licence"]), "%s has a banned licence" % path)
		for column in COLUMNS:
			check(row[column] != "", "%s: '%s' is empty" % [path, column])

	for category in DirAccess.get_directories_at(ASSETS):
		check(DirAccess.get_files_at("%s/%s" % [ASSETS, category]).is_empty(), "loose files in assets/%s" % category)
		for folder in DirAccess.get_directories_at("%s/%s" % [ASSETS, category]):
			var path := "assets/%s/%s" % [category, folder]
			check(listed.has(path), "%s is not in the ledger" % path)
	check(DirAccess.get_files_at(ASSETS).is_empty(), "loose files in assets/")


func _exists(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)


## The rows of the table whose header is COLUMNS.
func _read_ledger() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var in_table := false
	for line in FileAccess.get_file_as_string(LEDGER).split("\n"):
		var cells: Array = Array(line.strip_edges().trim_prefix("|").trim_suffix("|").split("|")).map(
				func(cell: String) -> String: return cell.strip_edges())
		if cells.map(func(cell: String) -> String: return cell.to_lower()) == COLUMNS:
			in_table = true
		elif not line.begins_with("|"):
			in_table = false
		elif in_table and not line.begins_with("| ---"):
			check(cells.size() == COLUMNS.size(), "a ledger row has %d columns: %s" % [cells.size(), line])
			if cells.size() == COLUMNS.size():
				var row := {}
				for i in COLUMNS.size():
					row[COLUMNS[i]] = cells[i]
				rows.append(row)
	return rows
