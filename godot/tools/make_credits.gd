extends SceneTree
## Writes resources/credits.tres from ASSETS.md:
##
##   godot --headless --path godot -s res://tools/make_credits.gd

## Folder under assets/: heading in the credits.
const KINDS: Dictionary[String, String] = {
	"textures": "Textures and light", "hdri": "Textures and light", "look": "Textures and light",
	"characters": "Characters and animation", "animations": "Characters and animation",
	"fonts": "Fonts", "audio": "Sound",
}
const OTHER := "Everything else"


func _init() -> void:
	var credits := CreditsData.new()
	credits.ledger_sha256 = AssetLedger.text().sha256_text()
	for row in AssetLedger.rows():
		row["kind"] = _kind_of(row["path"])
		credits.entries.append(row)
	quit(ResourceSaver.save(credits, CreditsData.PATH))


static func _kind_of(path: String) -> String:
	var parts := path.split("/")
	return KINDS.get(parts[1], OTHER) if parts[0] == "assets" else OTHER
