class_name QualityManager
extends RefCounted
## Chooses the look. There is no menu yet; start the game with
## `-- --quality=low`, or call set_tier().

const ARGUMENT := "--quality="
const DEFAULT := LookPresets.HIGH

var tier := ""

var _lighting: LightingRig


func _init(lighting: LightingRig) -> void:
	_lighting = lighting


## For a menu. Flat is left out: it exists for tests.
static func tier_names() -> Array[String]:
	return [LookPresets.LOW, LookPresets.MEDIUM, LookPresets.HIGH, LookPresets.CINEMATIC]


func set_tier(wanted: String) -> void:
	if wanted != LookPresets.FLAT and wanted not in tier_names():
		push_warning("There is no quality tier '%s', using '%s'." % [wanted, DEFAULT])
		wanted = DEFAULT
	tier = wanted
	_lighting.apply(LookPresets.by_name(tier))


static func asked_for() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(ARGUMENT):
			return argument.trim_prefix(ARGUMENT).to_lower()
	return DEFAULT
