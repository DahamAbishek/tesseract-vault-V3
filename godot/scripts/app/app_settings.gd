class_name AppSettings
extends RefCounted
## Everything a player can set. Each default is the value written here, once.
## Nothing that comes from a file is used before it has been checked.

const FILE := "settings.cfg"
const WINDOWED := "windowed"
const BORDERLESS := "borderless"
const EXCLUSIVE := "exclusive"
const FAST := "fast"
const BRISK := "brisk"
const NORMAL := "normal"
const RELAXED := "relaxed"
## Real files are far smaller. Anything bigger is not ours.
const BIGGEST_FILE := 65536
## ConfigFile can hold these, and reading one could run a script.
const FORBIDDEN: Array[String] = ["Object(", "Resource(", "RID(", "Callable(", "Signal("]
## Length of every beat, as a share of normal.
const PACES: Dictionary[String, float] = {FAST: 0.5, BRISK: 0.75, NORMAL: 1.0, RELAXED: 1.25}

var window_mode := WINDOWED
## Zero means the largest that fits the screen.
var window_size := Vector2i.ZERO
var vsync := true
## Frames per second. Zero means no cap.
var frame_cap := 0
var ui_scale := 1.0
var quality := LookPresets.HIGH
## Multiples of the normal speed.
var orbit_speed := 1.0
var zoom_speed := 1.0
var reduce_motion := false
var pace := NORMAL
## Shares of full volume.
var volume_master := 0.8
var volume_music := 0.6
var volume_sfx := 0.8
var volume_ui := 0.7
var volume_ambience := 0.7
var mute := false

## setting: [section in the file, what is allowed]. An Array lists the choices
## and a Vector2 is a range. Null allows any value of the right type.
const RULES: Dictionary[String, Array] = {
	"window_mode": ["display", [WINDOWED, BORDERLESS, EXCLUSIVE]],
	"window_size": ["display", [Vector2i.ZERO, Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
			Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]],
	"vsync": ["display", null],
	"frame_cap": ["display", [0, 30, 60, 90, 120, 144, 240]],
	"ui_scale": ["display", [1.0, 1.15, 1.3]],
	"quality": ["quality", [LookPresets.LOW, LookPresets.MEDIUM, LookPresets.HIGH]],
	"orbit_speed": ["camera", Vector2(0.25, 3.0)],
	"zoom_speed": ["camera", Vector2(0.25, 3.0)],
	"reduce_motion": ["accessibility", null],
	"pace": ["accessibility", [FAST, BRISK, NORMAL, RELAXED]],
	"volume_master": ["audio", Vector2(0.0, 1.0)],
	"volume_music": ["audio", Vector2(0.0, 1.0)],
	"volume_sfx": ["audio", Vector2(0.0, 1.0)],
	"volume_ui": ["audio", Vector2(0.0, 1.0)],
	"volume_ambience": ["audio", Vector2(0.0, 1.0)],
	"mute": ["audio", null],
}


static func default_of(setting: String) -> Variant:
	return AppSettings.new().get(setting)


static func choices(setting: String) -> Array:
	return RULES[setting][1]


static func reach(setting: String) -> Vector2:
	return RULES[setting][1]


## `value` made valid: as it is, moved into its range, or the default.
static func checked(setting: String, value: Variant) -> Variant:
	var fallback: Variant = default_of(setting)
	if fallback is float and value is int:
		value = float(value)
	if typeof(value) != typeof(fallback) or value is float and not is_finite(value):
		return fallback
	var allowed: Variant = RULES[setting][1]
	if allowed is Vector2:
		return clampf(value, allowed.x, allowed.y)
	if allowed is Array and value not in (allowed as Array):
		return fallback
	return value


func change(setting: String, value: Variant) -> void:
	set(setting, checked(setting, value))


func reset() -> void:
	for setting in RULES:
		set(setting, default_of(setting))


func to_dict() -> Dictionary:
	var values := {}
	for setting in RULES:
		values[setting] = get(setting)
	return values


# --- the file -----------------------------------------------------------------------------------

## Starts from the defaults, so a bad file leaves those and nothing half done.
static func load_from(path: String) -> AppSettings:
	var settings := AppSettings.new()
	var text := _read(path)
	if text == "":
		return settings
	var file := ConfigFile.new()
	if file.parse(text) != OK:
		print("The settings file can't be read, so the defaults are used: ", path)
		return settings
	for setting in RULES:
		var section: String = RULES[setting][0]
		if file.has_section_key(section, setting):
			settings.change(setting, file.get_value(section, setting))
	return settings


## The text, or "" if there is none worth reading.
static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > BIGGEST_FILE:
		print("The settings file is refused, so the defaults are used: ", path)
		return ""
	var bytes := file.get_buffer(file.get_length())
	if not SafeFile.is_plain(bytes):
		print("The settings file is not text, so the defaults are used: ", path)
		return ""
	var text := bytes.get_string_from_ascii()
	if FORBIDDEN.any(func(word: String) -> bool: return word in text):
		print("The settings file holds something it must not, so the defaults are used: ", path)
		return ""
	return text


func save_to(path: String) -> Error:
	var file := ConfigFile.new()
	for setting in RULES:
		file.set_value(RULES[setting][0], setting, get(setting))
	DataFolder.prepare(path)
	# Written next to it first, so that a crash can't leave half a file.
	var fresh := path + ".tmp"
	var error := file.save(fresh)
	if error == OK:
		error = DirAccess.rename_absolute(fresh, path)
	if error != OK:
		print("The settings can't be saved (%s): %s" % [error_string(error), path])
	return error
