class_name Hud
extends CanvasLayer
## Two rails beside the picture. Shows what the state says and decides nothing.
##
## The rails are solid and as tall as the window, so the vault never runs
## underneath: what they hide is simply outside the picture, as if the window
## ended there. Everything in them is laid out by containers.

const EVENTS_SHOWN := 3
## Width of a rail's contents. With its margins it leaves the whole vault in
## view at 16:9, from every corner (run_ui.gd checks this).
const RAIL_WIDTH := 226.0
## Share of the window that stays free of text at its edges.
const SAFE_MARGIN := 0.022
const INNER_MARGIN := 14.0
const MESSAGE_WIDTH := 560.0
## Below this height, which means a large interface, the key list goes. The
## controls screen has the same list.
const HEIGHT_FOR_KEYS := 700.0
## Width of the whole vault, as a share of the window's height, seen with the
## default lens.
const PICTURE_SHARE := 1.02
const THEME := preload("res://resources/vault_theme.tres")
## Lines of the key list: the keys' actions, and what they do together.
const HELP: Array[Array] = [
	[[&"step_up_right", &"step_up_left", &"step_down_left", &"step_down_right", &"step_up", &"step_down"], "step (see below)"],
	[[&"layer_1", &"layer_9"], "pick a layer"],
	[[GameKeys.LAYER_NONE], "pick none"],
	[[GameKeys.TURN_CLOCKWISE], "turn it clockwise"],
	[[GameKeys.TURN_COUNTER_CLOCKWISE], "turn it back"],
	[[GameKeys.WAIT], "wait"],
	[[GameKeys.GRAB], "grab"],
	[[GameKeys.FLOOR_ONLY], "my floor only"],
	[[GameKeys.SIGHT_MARKS], "watched rooms"],
	[[GameKeys.RESTART], "restart"],
	[[GameKeys.NEXT_LEVEL, GameKeys.PREVIOUS_LEVEL], "next, previous"],
	[[GameKeys.DEFAULT_VIEW], "default view"],
	[[GameKeys.PREVIOUS_CORNER, GameKeys.NEXT_CORNER], "next corner"],
]

## The lens that fits the vault between the rails.
signal lens_changed(fov: float)

## With no app shell around it, the HUD says how a run ended and how to go on.
var standalone := true

var _root := Control.new()
var _rails: Array[PanelContainer] = []
var _level := Label.new()
var _level_name := Label.new()
var _turn := Label.new()
var _goal_text := Label.new()
var _cover_text := Label.new()
var _cover_icon := CoverIcon.new()
var _layer := Label.new()
var _log := Label.new()
var _message := Label.new()
var _message_panel := PanelContainer.new()
var _events: Array[String] = []
var _key_list: Array[Control] = []
var _gizmo := AxisGizmo.new()


func _init() -> void:
	_root.theme = THEME
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.resized.connect(_fit_margins)
	add_child(_root)
	_build_left(_add_rail(Control.PRESET_LEFT_WIDE))
	_build_right(_add_rail(Control.PRESET_RIGHT_WIDE))
	_build_message()
	show_layer(null)


func _ready() -> void:
	# Needs the keys, which are known once the game scene has started.
	_fill_help()
	_fit_margins()


# --- building ------------------------------------------------------------------------------

func _add_rail(preset: Control.LayoutPreset) -> VBoxContainer:
	var rail := PanelContainer.new()
	rail.theme_type_variation = "Rail"
	# Dragging must work from anywhere on screen.
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.set_anchors_preset(preset)
	rail.add_theme_stylebox_override("panel", _rail_box(preset == Control.PRESET_LEFT_WIDE))
	rail.grow_horizontal = Control.GROW_DIRECTION_END if preset == Control.PRESET_LEFT_WIDE else Control.GROW_DIRECTION_BEGIN
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = RAIL_WIDTH
	margin.add_child(column)
	rail.add_child(margin)
	_root.add_child(rail)
	_rails.append(rail)
	return column


## One line, on the side of the picture.
static func _rail_box(is_left: bool) -> StyleBoxFlat:
	var box := THEME.get_stylebox("panel", "Rail").duplicate() as StyleBoxFlat
	box.set_border_width(SIDE_RIGHT if is_left else SIDE_LEFT, 1)
	return box


func _build_left(column: VBoxContainer) -> void:
	_style(_level, "Overline")
	_level.uppercase = true
	_style(_level_name, "Heading")
	_level_name.uppercase = true
	_style(_turn, "Number")
	_add_all(column, [_level, _level_name, HSeparator.new(), _overline("Turn"), _turn,
			HSeparator.new(), _overline("Goal"), _goal_text, HSeparator.new(), _overline("Cover"), _cover_row(),
			_spring(), _overline("Events"), _log])


func _build_right(column: VBoxContainer) -> void:
	var keys := GridContainer.new()
	keys.name = "Keys"
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 12)
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gizmo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_key_list = [HSeparator.new(), _overline("Keys"), keys]
	_add_all(column, [_overline("Layer"), _layer] as Array[Control] + _key_list + ([_spring(), _gizmo] as Array[Control]))


func _fill_help() -> void:
	var keys := _rails[1].find_child("Keys", true, false)
	var lines := HELP + ([["Drag", "look around"], ["Wheel", "zoom"]] as Array[Array])
	if not standalone:
		lines.append([[GameKeys.PAUSE], "pause"])
	for line in lines:
		var key := Label.new()
		_style(key, "Figures")
		key.text = line[0] if line[0] is String else _keys_together(line[0])
		var what := Label.new()
		_style(what, "Small")
		what.text = line[1]
		_add_all(keys, [key, what])


## The six step keys run together, and the layers are a range.
static func _keys_together(actions: Array) -> String:
	var texts := actions.map(func(action: StringName) -> String: return GameKeys.key_text(action))
	return ("-" if String(actions[0]).begins_with(GameKeys.LAYER) else "" if texts.size() > 2 else " ").join(texts)


func _cover_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_cover_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_all(row, [_cover_icon, _cover_text])
	return row


func _build_message() -> void:
	_message_panel.custom_minimum_size.x = MESSAGE_WIDTH
	_message_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 24)
	_message_panel.add_child(_message)
	var bottom := CenterContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_child(_message_panel)
	_root.add_child(bottom)


func _overline(text: String) -> Label:
	var label := Label.new()
	_style(label, "Overline")
	label.uppercase = true
	label.text = text
	return label


static func _style(label: Label, variation: String) -> void:
	label.theme_type_variation = variation


static func _spring() -> Control:
	var spring := Control.new()
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spring


static func _add_all(parent: Node, children: Array[Control]) -> void:
	for child in children:
		if child is Label and parent is VBoxContainer or child.get_parent() == null and parent is HBoxContainer and child is Label:
			(child as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(child)


func _has_room_for_keys() -> bool:
	return _root.size.y >= HEIGHT_FOR_KEYS


## Wider than the default only if the rails leave too little room.
func lens() -> float:
	var free := _root.size.x
	for rail in _rails:
		free -= rail.get_combined_minimum_size().x
	var widen := maxf(1.0, PICTURE_SHARE * _root.size.y / maxf(free, 1.0))
	return Layout.CAMERA_FOV if widen == 1.0 else rad_to_deg(2.0 * atan(tan(deg_to_rad(Layout.CAMERA_FOV) / 2.0) * widen))


## The safe margin is a share of the window, so containers cannot know it.
func _fit_margins() -> void:
	var outer := ceilf(_root.size.x * SAFE_MARGIN)
	for i in _rails.size():
		var margin := _rails[i].get_child(0) as MarginContainer
		margin.add_theme_constant_override("margin_left", int(outer if i == 0 else INNER_MARGIN))
		margin.add_theme_constant_override("margin_right", int(INNER_MARGIN if i == 0 else outer))
		for side: String in ["margin_top", "margin_bottom"]:
			margin.add_theme_constant_override(side, ceili(_root.size.y * SAFE_MARGIN))
	for part: Control in _key_list:
		part.visible = _has_room_for_keys()
	lens_changed.emit(lens())


# --- showing -------------------------------------------------------------------------------

func show_game(state: VaultState, level_number: int, level_name: String) -> void:
	_level.text = "Level %d" % (level_number + 1)
	_level_name.text = level_name
	_turn.text = str(state.turn_count)
	_goal_text.text = _goal(state)
	_cover_text.text = _cover(state)
	_cover_icon.show_danger(_is_seen(state) or state.status == VaultTypes.LOST)
	_message_panel.visible = standalone and state.status != VaultTypes.IN_PROGRESS
	if state.status == VaultTypes.WON:
		_message.text = "You escaped with the gold in %d turns.\nT: play again   N: next level" % state.turn_count
	elif state.status == VaultTypes.LOST:
		_message.text = "You were caught.\nT: try again"


func _goal(state: VaultState) -> String:
	if state.status != VaultTypes.IN_PROGRESS:
		return "The run is over."
	if state.has_objective:
		return "You have the gold. Get back to the exit."
	if state.has_key:
		return "You have the key. Now get the gold from the locked room."
	for room: VaultRoom in state.rooms.values():
		if room.has_key:
			return "The gold is locked away. Find the key first."
	return "Find the gold, then get back to the exit."


func _is_seen(state: VaultState) -> bool:
	return state.guards.any(func(guard: VaultGuard) -> bool: return guard.detection == VaultTypes.SUSPICIOUS)


func _cover(state: VaultState) -> String:
	if state.status == VaultTypes.WON:
		return "You got away."
	if state.status == VaultTypes.LOST:
		return "You were caught."
	return "A guard sees you! Get out of sight." if _is_seen(state) else "Hidden: no guard sees you."


func show_view(camera_basis: Basis, frame: Basis) -> void:
	_gizmo.show_view(camera_basis, frame)


func show_layer(layer: Layer) -> void:
	_layer.text = "None picked." if layer == null \
			else "%d: %s = %d. The dashed rooms will turn." % [layer.number, layer.axis, layer.index]


func clear_log() -> void:
	_events.clear()
	add_events(["You slipped into the vault."])


## Newest first.
func add_events(texts: Array[String]) -> void:
	for text in texts:
		_events.push_front(text)
	_events.resize(mini(_events.size(), EVENTS_SHOWN))
	_log.text = "\n".join(_events)
