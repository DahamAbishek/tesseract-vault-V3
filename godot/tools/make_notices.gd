extends SceneTree
## Writes THIRD_PARTY.txt for the release: what is in the build, who made it,
## and the full licence texts.
##
##   godot --headless --path godot -s res://tools/make_notices.gd -- --out=<file>

const OUT := "--out="
const RULE := "\n\n================================================================\n"


func _init() -> void:
	var path := LaunchOptions.value_of(OUT, OS.get_cmdline_user_args())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Give a file to write with -- --out=<file>")
		quit(1)
		return
	file.store_string((_assets() + _fonts() + _engine()).replace("\n", "\r\n"))
	quit(0)


static func _assets() -> String:
	var text := "%s %s\nThird-party material and licences\n" % [AppInfo.title(), AppInfo.version()]
	text += RULE + "ASSETS\n"
	for row in AssetLedger.rows():
		# The editor plugin is not in the build.
		if not (row["path"] as String).begins_with("addons/"):
			text += "\n%s\n  by %s\n  %s\n  %s\n" % [row["name"], row["author"], row["licence"], row["source"]]
	return text + "\nCC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/legalcode\n"


static func _fonts() -> String:
	var text := ""
	for folder in DirAccess.get_directories_at("res://assets/fonts"):
		text += RULE + "FONT: %s\n\n" % folder
		text += FileAccess.get_file_as_string("res://assets/fonts/%s/OFL.txt" % folder).replace("\r", "")
	return text


## The engine knows its own licences.
static func _engine() -> String:
	var text := RULE + "GODOT ENGINE\n\n" + Engine.get_license_text()
	text += RULE + "PARTS OF GODOT ENGINE\n"
	for component in Engine.get_copyright_info():
		text += "\n%s\n" % component["name"]
		for part: Dictionary in component["parts"]:
			for line: String in part["copyright"]:
				text += "  (c) %s\n" % line
			text += "  Licence: %s\n" % part["license"]
	var licences := Engine.get_license_info()
	for licence: String in licences:
		text += RULE + "LICENCE: %s\n\n%s" % [licence, licences[licence]]
	return text
