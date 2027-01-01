class_name QualityManager
extends RefCounted
## Chooses the look. There is no menu yet; start the game with
## `-- --quality=low`, or call set_tier().

const ARGUMENT := "--quality="
const DEFAULT := LookPresets.HIGH

var tier := ""
## Effects switched off by hand, for comparing. Forgotten when the tier changes.
var switched_off: Array[String] = []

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
	switched_off.clear()
	_lighting.apply(LookPresets.by_name(tier))


## A debug aid. Returns whether the effect is on now.
func toggle_effect(effect: String) -> bool:
	if effect in switched_off:
		switched_off.erase(effect)
	else:
		switched_off.append(effect)
	var look := LookPresets.by_name(tier)
	for off in switched_off:
		look = look.without(off)
	_lighting.apply(look)
	return effect not in switched_off


func next_tier() -> void:
	var names := tier_names()
	set_tier(names[(names.find(tier) + 1) % names.size()])


static func asked_for() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(ARGUMENT):
			return argument.trim_prefix(ARGUMENT).to_lower()
	return DEFAULT
