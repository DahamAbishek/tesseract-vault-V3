class_name QualityManager
extends RefCounted
## Chooses the look. There is no menu yet; start the game with
## `-- --quality=low`, or call set_tier().

const ARGUMENT := "--quality="
const HAZE_ARGUMENT := "--haze"
const DEFAULT := LookPresets.HIGH

var tier := ""
## Effects switched off by hand, for comparing. Forgotten when the tier changes.
var switched_off: Array[String] = []

## Haze that catches the lamps, in Cinematic only and for pictures only.
var haze := HAZE_ARGUMENT in OS.get_cmdline_user_args()

var _lighting: LightingRig


func _init(lighting: LightingRig) -> void:
	_lighting = lighting


## What a settings screen offers. Cinematic is for pictures: it costs far more
## than it shows while playing.
static func menu_tiers() -> Array[String]:
	return tier_names().filter(func(name: String) -> bool: return name != LookPresets.CINEMATIC)


static func is_asked_for() -> bool:
	return LaunchOptions.value_of(ARGUMENT, OS.get_cmdline_user_args()) != ""


## Flat is left out: it exists for tests.
static func tier_names() -> Array[String]:
	return [LookPresets.LOW, LookPresets.MEDIUM, LookPresets.HIGH, LookPresets.CINEMATIC]


func set_tier(wanted: String) -> void:
	if wanted != LookPresets.FLAT and wanted not in tier_names():
		push_warning("There is no quality tier '%s', using '%s'." % [wanted, DEFAULT])
		wanted = DEFAULT
	tier = wanted
	switched_off.clear()
	_lighting.apply(_look())


## A debug aid. Returns whether the effect is on now.
func toggle_effect(effect: String) -> bool:
	if effect in switched_off:
		switched_off.erase(effect)
	else:
		switched_off.append(effect)
	var look := _look()
	for off in switched_off:
		look = look.without(off)
	_lighting.apply(look)
	return effect not in switched_off


func _look() -> LookPreset:
	var look := LookPresets.by_name(tier)
	if haze and tier == LookPresets.CINEMATIC:
		look.volumetric = LookPresets.PICTURE_HAZE
		# Real haze takes the place of the painted one.
		look.haze = 0.0
	return look


func next_tier() -> void:
	var names := tier_names()
	set_tier(names[(names.find(tier) + 1) % names.size()])


## After "Reduce motion" has changed.
func refresh() -> void:
	RoomLamp.is_still = Determinism.holds_still()
	_lighting.apply(_look())


static func asked_for() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(ARGUMENT):
			return argument.trim_prefix(ARGUMENT).to_lower()
	return DEFAULT
