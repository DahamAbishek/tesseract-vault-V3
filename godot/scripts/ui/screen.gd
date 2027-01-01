class_name Screen
extends Control
## Base of every menu. A screen shows things and says which button was
## pressed. What that means is for App to decide.

signal chosen(action: StringName)

const BUTTON_WIDTH := 300.0
const BUTTON_HEIGHT := 42.0

var _first: Control
## What had the focus when the screen was left for another one.
var _last: Control


func _init() -> void:
	theme = Hud.THEME
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Clicks beside the buttons must not reach the vault.
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(returning: bool = false) -> void:
	visible = true
	_refresh()
	var wanted := _last if returning and _usable(_last) else _first
	if _usable(wanted):
		wanted.grab_focus()


func close() -> void:
	_last = get_viewport().gui_get_focus_owner()
	if _last != null and not is_ancestor_of(_last):
		_last = null
	visible = false


## Overridden by screens with a question of their own open. True if Escape was
## used up by closing it.
func go_back() -> bool:
	return false


## Overridden: bring the contents up to date.
func _refresh() -> void:
	pass


static func _usable(control: Control) -> bool:
	return control != null and control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL \
			and not (control is BaseButton and (control as BaseButton).disabled)


# --- building blocks ---------------------------------------------------------------------------

func _add_shade() -> void:
	var shade := ColorRect.new()
	shade.color = UiColors.SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)


## A framed column in the middle of the window.
func _add_dialog(heading: String, parent: Control = self) -> VBoxContainer:
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Dialog"
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = BUTTON_WIDTH
	panel.add_child(column)
	middle.add_child(panel)
	parent.add_child(middle)
	if heading != "":
		column.add_child(make_label(heading, "Heading"))
		column.add_child(HSeparator.new())
	return column


## The whole dialog that a column of _add_dialog belongs to.
static func frame_of(column: VBoxContainer) -> Control:
	return column.get_parent().get_parent()


## Headings are capitals, as the theme has it.
static func make_label(text: String, variation: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.uppercase = variation in ["Title", "Heading", "Overline"]
	return label


func _add_button(parent: Control, text: String, action: StringName) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(func() -> void: chosen.emit(action))
	follow_mouse(button)
	parent.add_child(button)
	if _first == null:
		_first = button
	return button


## One highlight for mouse and keyboard, never two.
static func follow_mouse(control: Control) -> void:
	control.mouse_entered.connect(func() -> void:
		if _usable(control):
			control.grab_focus())
