class_name Hud
extends CanvasLayer
## Plain text HUD. Shows what the state says and decides nothing.

const EVENTS_SHOWN := 3
const MARGIN := 20
const PANEL_WIDTH := 300.0
const MESSAGE_WIDTH := 560.0
const KEYS_HELP := """W A S D R F  step (see the arrows)
1-9  pick a layer (Esc: none)
E  turn it clockwise
Q  turn it counter-clockwise
Space  wait     G  grab
V  my floor only   M  watched rooms
T  restart
N / B  next / previous level
Drag  look around   Wheel  zoom
Left / Right  next corner
C  default view"""

var _status := Label.new()
var _layer := Label.new()
var _log := Label.new()
var _message := Label.new()
var _message_panel: PanelContainer
var _events: Array[String] = []
var _gizmo := AxisGizmo.new()


func _init() -> void:
	_add_panel(Control.PRESET_TOP_LEFT, [_status])
	_add_panel(Control.PRESET_BOTTOM_LEFT, [_log])
	var keys := Label.new()
	keys.text = KEYS_HELP
	_add_panel(Control.PRESET_TOP_RIGHT, [_layer, HSeparator.new(), keys])
	_message_panel = _add_panel(Control.PRESET_CENTER_BOTTOM, [_message], MESSAGE_WIDTH)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 24)
	_add_panel(Control.PRESET_BOTTOM_RIGHT, [_gizmo], 0.0)
	show_layer(null)


func _add_panel(preset: Control.LayoutPreset, contents: Array[Control], width: float = PANEL_WIDTH) -> PanelContainer:
	var panel := PanelContainer.new()
	var column := VBoxContainer.new()
	for control in contents:
		if control is Label:
			(control as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(control)
	panel.custom_minimum_size.x = width
	# Dragging must work from anywhere on screen.
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, MARGIN)
	# Grow away from the corner the panel sits in.
	panel.grow_vertical = Control.GROW_DIRECTION_END if panel.anchor_top == 0.0 else Control.GROW_DIRECTION_BEGIN
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH if panel.anchor_left == 0.5 \
			else Control.GROW_DIRECTION_END if panel.anchor_left == 0.0 else Control.GROW_DIRECTION_BEGIN
	return panel


func show_game(state: VaultState, level_number: int, level_name: String) -> void:
	var lines: Array[String] = ["Level %d: %s" % [level_number + 1, level_name], "Turn %d" % state.turn_count]
	if state.status == VaultTypes.IN_PROGRESS:
		lines.append(_goal(state))
		lines.append(_cover(state))
	_status.text = "\n".join(lines)
	_message_panel.visible = state.status != VaultTypes.IN_PROGRESS
	if state.status == VaultTypes.WON:
		_message.text = "You escaped with the gold in %d turns.\nT: play again   N: next level" % state.turn_count
	elif state.status == VaultTypes.LOST:
		_message.text = "You were caught.\nT: try again"


func _goal(state: VaultState) -> String:
	if state.has_objective:
		return "You have the gold. Get back to the exit."
	if state.has_key:
		return "You have the key. Now get the gold from the locked room."
	for room: VaultRoom in state.rooms.values():
		if room.has_key:
			return "The gold is locked away. Find the key first."
	return "Find the gold, then get back to the exit."


func _cover(state: VaultState) -> String:
	for guard in state.guards:
		if guard.detection == VaultTypes.SUSPICIOUS:
			return "A guard sees you! Get out of sight."
	return "Hidden: no guard sees you."


func show_view(camera_basis: Basis, frame: Basis) -> void:
	_gizmo.show_view(camera_basis, frame)


func show_layer(layer: Layer) -> void:
	_layer.text = "Layer: none picked" if layer == null \
			else "Layer %d: %s = %d. The dashed rooms will turn." % [layer.number, layer.axis, layer.index]


func clear_log() -> void:
	_events.clear()
	add_events(["You slipped into the vault."])


## Newest first.
func add_events(texts: Array[String]) -> void:
	for text in texts:
		_events.push_front(text)
	_events.resize(mini(_events.size(), EVENTS_SHOWN))
	_log.text = "\n".join(_events)
