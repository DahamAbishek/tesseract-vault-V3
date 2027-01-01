class_name AudioCues
extends RefCounted
## The one table of sounds. Each event, of the rules or of the app, has a cue
## or is silent on purpose. Every cue repeats something the screen shows.

const MASTER := &"Master"
const MUSIC := &"Music"
const SFX := &"SFX"
const UI := &"UI"
const AMBIENCE := &"Ambience"
const BUSES: Array[StringName] = [MASTER, MUSIC, SFX, UI, AMBIENCE]
## Setting that holds each bus's volume.
const VOLUME_SETTINGS: Dictionary[StringName, String] = {
	MASTER: "volume_master", MUSIC: "volume_music", SFX: "volume_sfx", UI: "volume_ui", AMBIENCE: "volume_ambience",
}

const FOLDER := "res://assets/audio/vault_sounds/"
const SILENT := &""
const ROOM_TONE := &"room_tone"

## cue: [files, bus, gain in dB, pitch spread as a factor].
const TABLE: Dictionary[StringName, Array] = {
	&"step_player": [["step_player_1", "step_player_2", "step_player_3", "step_player_4"], SFX, -6.0, 1.05],
	&"step_guard": [["step_guard_1", "step_guard_2", "step_guard_3", "step_guard_4"], SFX, -10.0, 1.05],
	&"turn_start": [["turn_start"], SFX, -4.0, 1.03],
	&"turn_settle": [["turn_settle"], SFX, -3.0, 1.03],
	&"doors_shut": [["doors_shut"], SFX, -9.0, 1.04],
	&"doors_open": [["doors_open"], SFX, -11.0, 1.04],
	&"pick_key": [["pick_key"], SFX, -5.0, 1.0],
	&"pick_gold": [["pick_gold"], SFX, -4.0, 1.0],
	&"suspicious": [["suspicious"], SFX, -2.0, 1.0],
	&"alerted": [["alerted"], SFX, 0.0, 1.0],
	&"calm": [["calm"], SFX, -7.0, 1.0],
	&"arrest": [["arrest"], SFX, 0.0, 1.0],
	&"refused": [["refused"], SFX, -10.0, 1.0],
	&"win": [["win"], SFX, -2.0, 1.0],
	&"new_best": [["new_best"], UI, -5.0, 1.0],
	&"ui_hover": [["ui_hover"], UI, -18.0, 1.0],
	&"ui_click": [["ui_click"], UI, -10.0, 1.0],
	&"ui_back": [["ui_back"], UI, -10.0, 1.0],
	&"ui_confirm": [["ui_confirm"], UI, -9.0, 1.0],
	&"pause_in": [["pause_in"], UI, -10.0, 1.0],
	&"pause_out": [["pause_out"], UI, -10.0, 1.0],
	ROOM_TONE: [["room_tone"], AMBIENCE, -14.0, 1.0],
}

## event: cue. The first part comes from the rules, as type_of() names them.
const EVENTS: Dictionary[StringName, StringName] = {
	# Nothing moves but the guards, who have their own steps.
	&"player_waited": SILENT,
	&"layer_turned": &"turn_start",
	&"player_moved": &"step_player",
	&"took_gold": &"pick_gold",
	&"took_key": &"pick_key",
	&"walked_into_guard": &"alerted",
	&"guard_suspicious": &"suspicious",
	&"guard_alerted": &"alerted",
	&"guard_unaware": &"calm",
	&"won": &"win",
	# "alerted" has just played. The arrest has its own beat.
	&"lost": SILENT,
	# From the beats, where the rules have no sentence.
	&"guards_moved": &"step_guard",
	&"layer_settled": &"turn_settle",
	&"doors_shutting": &"doors_shut",
	&"doors_opening": &"doors_open",
	&"arrested": &"arrest",
	&"move_refused": &"refused",
	# From the app.
	&"new_best": &"new_best",
	&"hovered": &"ui_hover",
	&"clicked": &"ui_click",
	&"went_back": &"ui_back",
	&"confirmed": &"ui_confirm",
	&"paused": &"pause_in",
	&"resumed": &"pause_out",
	# The picture is black, and the room tone goes on.
	&"level_started": SILENT,
	# The last cue of the run has said it.
	&"result_shown": SILENT,
}

## How the rules' sentences begin or end, and what they are. In this order:
## the first that fits counts.
const SENTENCES: Array[Array] = [
	["Player waited", "", &"player_waited"], ["Rotated ", "", &"layer_turned"], ["Player moved to ", "", &"player_moved"],
	["Picked up the gold", "", &"took_gold"], ["Picked up the key", "", &"took_key"],
	["", "is alerted: you walked into its room", &"walked_into_guard"], ["Escaped with the gold", "", &"won"],
	["", " is now suspicious", &"guard_suspicious"], ["", " is now alerted", &"guard_alerted"],
	["", " is now unaware", &"guard_unaware"], ["A guard raised the alarm", "", &"lost"],
]


## The type of an event of the rules, which only come as sentences. "" if unknown.
static func type_of(sentence: String) -> StringName:
	for row in SENTENCES:
		if sentence.begins_with(row[0]) and sentence.ends_with(row[1]):
			return row[2]
	return &""


static func files_of(cue: StringName) -> Array[String]:
	var paths: Array[String] = []
	for file: String in TABLE[cue][0]:
		paths.append("%s%s.wav" % [FOLDER, file])
	return paths


## Sets the buses from the settings. Off means off, not just quiet.
static func apply_volumes(settings: AppSettings) -> void:
	for bus in VOLUME_SETTINGS:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_linear(index, settings.get(VOLUME_SETTINGS[bus]))
	AudioServer.set_bus_mute(0, settings.mute)
