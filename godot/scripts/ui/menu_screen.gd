class_name MenuScreen
extends Screen
## The main menu.

const CONTINUE := &"continue"
const PLAY := &"play"
const CREDITS := &"credits"
const QUIT := &"quit"
const PANEL_WIDTH := 480.0
const DIM := Color(UiColors.INK, 0.35)

## Set by App before the screen opens.
var can_continue := false

var _continue: Button
var _play: Button


func _init() -> void:
	super()
	# Quiets the vault without hiding it: it is scenery here.
	var dim := ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	add_child(panel)
	var centre := CenterContainer.new()
	panel.add_child(centre)
	var column := VBoxContainer.new()
	centre.add_child(column)
	column.add_child(make_label("The Tesseract\nVault", "Title"))
	column.add_child(make_label("A heist in a building that turns", "Small"))
	column.add_child(_gap())
	_continue = _add_button(column, "Continue", CONTINUE)
	_play = _add_button(column, "Play", PLAY)
	_add_button(column, "Settings", PauseScreen.SETTINGS)
	_add_button(column, "Controls", PauseScreen.CONTROLS)
	_add_button(column, "Credits", CREDITS)
	_add_button(column, "Quit", QUIT)
	column.add_child(make_label("Version %s" % AppInfo.version(), "Small"))


func _refresh() -> void:
	_continue.disabled = not can_continue
	_first = _continue if can_continue else _play


static func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = 8.0
	return gap
