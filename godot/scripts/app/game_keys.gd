class_name GameKeys
extends RefCounted
## Every key of the game, once: the action's name, what it does in words, and
## its keys. Goes into the InputMap when the game starts, and the HUD and the
## controls screen are written from there, so neither can drift.
##
## Keys are physical positions, so WASD works on any keyboard layout.

const STEP := "step_"
const LAYER := "layer_"
const LAYER_NONE := &"layer_none"
const TURN_CLOCKWISE := &"turn_clockwise"
const TURN_COUNTER_CLOCKWISE := &"turn_counter_clockwise"
const WAIT := &"wait"
const GRAB := &"grab"
const FLOOR_ONLY := &"floor_only"
const SIGHT_MARKS := &"sight_marks"
const RESTART := &"restart"
const NEXT_LEVEL := &"next_level"
const PREVIOUS_LEVEL := &"previous_level"
const DEFAULT_VIEW := &"default_view"
const NEXT_CORNER := &"next_corner"
const PREVIOUS_CORNER := &"previous_corner"
const PAUSE := &"pause"

const MOVES := "Your turn"
const LAYERS := "Layers"
const VIEW := "Looking around"
const GAME := "Game"


## Rows of [action, group, what it does, keys], in the order they are listed.
static func table() -> Array[Array]:
	var rows: Array[Array] = []
	var steps: Dictionary[String, String] = {
		ViewOrientation.UP_RIGHT: "Step up-right", ViewOrientation.DOWN_RIGHT: "Step down-right",
		ViewOrientation.DOWN_LEFT: "Step down-left", ViewOrientation.UP_LEFT: "Step up-left",
		ViewOrientation.UP: "Climb up", ViewOrientation.DOWN: "Climb down",
	}
	for key in Main.STEP_KEYS:
		rows.append([StringName(STEP + Main.STEP_KEYS[key]), MOVES, steps[Main.STEP_KEYS[key]], [key]])
	rows.append([WAIT, MOVES, "Wait one turn", [Main.WAIT]])
	rows.append([GRAB, MOVES, "Grab the key or the gold", [Main.GRAB]])
	for number in range(1, 10):
		rows.append([StringName(LAYER + str(number)), LAYERS, _layer_text(number), [KEY_0 + number, KEY_KP_0 + number]])
	rows.append([LAYER_NONE, LAYERS, "Pick no layer", [KEY_0, KEY_KP_0]])
	rows.append([TURN_CLOCKWISE, LAYERS, "Turn the layer clockwise", [Main.TURN_CLOCKWISE]])
	rows.append([TURN_COUNTER_CLOCKWISE, LAYERS, "Turn it counter-clockwise", [Main.TURN_COUNTER_CLOCKWISE]])
	rows.append([PREVIOUS_CORNER, VIEW, "Previous corner view", [Main.PREVIOUS_CORNER]])
	rows.append([NEXT_CORNER, VIEW, "Next corner view", [Main.NEXT_CORNER]])
	rows.append([DEFAULT_VIEW, VIEW, "Default view", [Main.DEFAULT_VIEW]])
	rows.append([FLOOR_ONLY, VIEW, "Show my floor only", [Main.FLOOR_ONLY]])
	rows.append([SIGHT_MARKS, VIEW, "Mark watched rooms", [Main.SIGHT_MARKS]])
	rows.append([PAUSE, GAME, "Pause, or go back", [KEY_ESCAPE]])
	rows.append([RESTART, GAME, "Restart the level", [Main.RESTART]])
	rows.append([NEXT_LEVEL, GAME, "Next level", [Main.NEXT_LEVEL]])
	rows.append([PREVIOUS_LEVEL, GAME, "Previous level", [Main.PREVIOUS_LEVEL]])
	return rows


static func _layer_text(number: int) -> String:
	var layer := Layer.from_number(number)
	return "Pick layer %s = %d" % [layer.axis, layer.index]


static func add_to_input_map() -> void:
	for row in table():
		if InputMap.has_action(row[0]):
			continue
		InputMap.add_action(row[0])
		for code: Key in row[3]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			InputMap.action_add_event(row[0], event)


## The action this key belongs to, or "" if none.
static func action_of(event: InputEventKey) -> StringName:
	for row in table():
		if InputMap.event_is_action(event, row[0], true):
			return row[0]
	return &""


## What is printed on the action's first key, on this keyboard.
static func key_text(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	return _printed((events[0] as InputEventKey).physical_keycode)


static func _printed(code: Key) -> String:
	# Without a screen there is no keyboard to ask.
	var here := code if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(code)
	return {KEY_ESCAPE: "Esc", KEY_LEFT: "\u2190", KEY_RIGHT: "\u2192"}.get(here, OS.get_keycode_string(here))
