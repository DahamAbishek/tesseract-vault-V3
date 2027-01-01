class_name SettingsScreen
extends Screen
## Every setting, as rows made from a table. Says what was changed and leaves
## the rest to App.

signal changed(setting: String, value: Variant)

const BACK := ControlsScreen.BACK
const RESET := &"reset_settings"
const OPEN_LOGS := &"open_logs"
const KEEP := &"keep_display"
const REVERT := &"revert_display"
## Long enough to read the question, short enough to wait out on a black screen.
const KEEP_SECONDS := 10.0
const COLUMN_WIDTH := 400.0
const CONTROL_WIDTH := 200.0
const ROW_HEIGHT := 36.0
const ON_OFF: Array[Array] = [[true, "On"], [false, "Off"]]

## Set by App before the screen opens.
var settings := AppSettings.new()
var window_sizes: Array[Vector2i] = []

var _controls: Dictionary[String, Control] = {}
var _values: Dictionary[String, Label] = {}
var _main: Control
var _box: ScrollBox
var _question: Control
var _countdown: Label
var _keep: Button
var _seconds_left := 0.0
## The control to go back to after the question.
var _last_used: Control


func _init() -> void:
	super()
	_add_shade()
	var page := _add_dialog("Settings")
	_main = frame_of(page)
	_box = ScrollBox.new()
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(columns)
	page.add_child(_box)
	for groups in _groups():
		columns.add_child(_column(groups))
	page.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	for row: Array in [["Back", BACK], ["Reset to defaults", RESET], ["Open log folder", OPEN_LOGS]]:
		_add_button(buttons, row[0], row[1]).custom_minimum_size.x = 190.0
	page.add_child(buttons)
	_build_question()


func _ready() -> void:
	# Not in _init: a node that has _process starts it when it becomes ready.
	set_process(false)


## Columns of groups: [heading, rows of [setting, text, choices]]. A row
## without choices is a slider.
func _groups() -> Array[Array]:
	return [[
		["Display", [
			["window_mode", "Window", [[AppSettings.WINDOWED, "Windowed"], [AppSettings.BORDERLESS, "Borderless"],
					[AppSettings.EXCLUSIVE, "Fullscreen"]]],
			["window_size", "Window size", []],
			["vsync", "Vertical sync", ON_OFF],
			["frame_cap", "Frame limit", _numbers("frame_cap", "%d fps", "None")],
			["ui_scale", "Interface size", [[1.0, "100%"], [1.15, "115%"], [1.3, "130%"]]],
		]],
		["Quality", [["quality", "Quality", _tiers()]]],
		["Camera", [["orbit_speed", "Turning speed"], ["zoom_speed", "Zoom speed"]]],
	], [
		# No row for music: there is none yet, and a slider that does nothing would be a lie.
		["Sound", [
			["volume_master", "Everything"], ["volume_sfx", "Effects"], ["volume_ui", "Interface"],
			["volume_ambience", "Background"], ["mute", "Mute", ON_OFF],
		]],
		["Comfort", [
			["reduce_motion", "Reduce motion", ON_OFF],
			["pace", "Pace of a turn", [[AppSettings.FAST, "Fast"], [AppSettings.BRISK, "Brisk"],
					[AppSettings.NORMAL, "Normal"], [AppSettings.RELAXED, "Relaxed"]]],
		]],
	]]


static func _numbers(setting: String, text: String, zero: String) -> Array[Array]:
	var rows: Array[Array] = []
	for value: int in AppSettings.choices(setting):
		rows.append([value, zero if value == 0 else text % value])
	return rows


static func _tiers() -> Array[Array]:
	var rows: Array[Array] = []
	for tier in QualityManager.menu_tiers():
		rows.append([tier, LookPresets.by_name(tier).title])
	return rows


# --- building -----------------------------------------------------------------------------------

func _column(groups: Array) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = COLUMN_WIDTH
	for group: Array in groups:
		column.add_child(make_label(group[0], "Overline"))
		for row: Array in group[1]:
			column.add_child(_row(row))
	return column


func _row(row: Array) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = ROW_HEIGHT
	var text := make_label(row[1])
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(text)
	var control: Control = _chooser(row) if row.size() > 2 else _slider(row, line)
	control.accessibility_name = row[1]
	follow_mouse(control)
	line.add_child(control)
	_controls[row[0]] = control
	return line


func _chooser(row: Array) -> Chooser:
	var chooser := Chooser.new()
	chooser.choices.assign(row[2])
	chooser.custom_minimum_size = Vector2(CONTROL_WIDTH, ROW_HEIGHT)
	chooser.picked.connect(func(value: Variant) -> void: changed.emit(row[0], value))
	return chooser


func _slider(row: Array, line: HBoxContainer) -> HSlider:
	var reach := AppSettings.reach(row[0])
	var slider := HSlider.new()
	slider.min_value = reach.x
	slider.max_value = reach.y
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(CONTROL_WIDTH - 60.0, ROW_HEIGHT)
	var value := make_label("", "Figures")
	value.custom_minimum_size.x = 50.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	_values[row[0]] = value
	slider.value_changed.connect(func(wanted: float) -> void:
		_show_share(row[0], wanted)
		changed.emit(row[0], wanted))
	return slider


func _show_share(setting: String, value: float) -> void:
	_values[setting].text = "%d%%" % roundi(value * 100.0)


# --- showing -----------------------------------------------------------------------------------------

func _refresh() -> void:
	# Not halfway down, where it was left the last time.
	_box.scroll_vertical = 0
	_show_question(false)
	(_controls["window_size"] as Chooser).choices = _size_choices()
	(_controls["window_size"] as Chooser).disabled = settings.window_mode != AppSettings.WINDOWED
	for setting in _controls:
		var control := _controls[setting]
		if control is Chooser:
			(control as Chooser).show_value(settings.get(setting))
		else:
			(control as HSlider).set_value_no_signal(settings.get(setting))
			_show_share(setting, settings.get(setting))


func _size_choices() -> Array[Array]:
	var rows: Array[Array] = [[Vector2i.ZERO, "Automatic"]]
	for size_choice in window_sizes:
		rows.append([size_choice, "%d x %d" % [size_choice.x, size_choice.y]])
	return rows


# --- keep these settings? ----------------------------------------------------------------------------

func _build_question() -> void:
	var column := _add_dialog("Keep these settings?")
	_question = frame_of(column)
	_countdown = make_label("")
	column.add_child(_countdown)
	_keep = _add_button(column, "Keep them", KEEP)
	_add_button(column, "Go back", REVERT)
	chosen.connect(func(action: StringName) -> void:
		if action in [KEEP, REVERT]:
			_show_question(false))


func ask_keep() -> void:
	_last_used = get_viewport().gui_get_focus_owner()
	_seconds_left = KEEP_SECONDS
	_show_question(true)
	_keep.grab_focus()


func _process(delta: float) -> void:
	_seconds_left -= delta
	_countdown.text = "Going back in %d s." % ceili(maxf(_seconds_left, 0.0))
	if _seconds_left <= 0.0:
		chosen.emit(REVERT)


func go_back() -> bool:
	if not _question.visible:
		return false
	chosen.emit(REVERT)
	return true


func _show_question(asking: bool) -> void:
	_question.visible = asking
	_main.visible = not asking
	set_process(asking)
	if not asking and visible and _usable(_last_used):
		_last_used.grab_focus()
