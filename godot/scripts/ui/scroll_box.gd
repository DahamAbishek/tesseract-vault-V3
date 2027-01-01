class_name ScrollBox
extends ScrollContainer
## As tall as what it holds, until the window has no room for that. Then it
## scrolls: by wheel, by moving the focus, or with the arrow keys if there is
## nothing inside to focus (`is_text`).

const KEY_STEP := 48

## Canvas units the rest of the dialog and the window's edges need.
var reserve := 190.0
var is_text := false


func _init(text_only: bool = false) -> void:
	is_text = text_only
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	if is_text:
		focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	get_child(0).minimum_size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var wanted := (get_child(0) as Control).get_combined_minimum_size()
	custom_minimum_size.y = minf(wanted.y, get_viewport().get_visible_rect().size.y - reserve)


func _gui_input(event: InputEvent) -> void:
	if not is_text:
		return
	for way: Array in [[&"ui_up", -KEY_STEP], [&"ui_down", KEY_STEP]]:
		var before := scroll_vertical
		if event.is_action_pressed(way[0], true):
			scroll_vertical += way[1]
			# At either end the key moves the focus on instead.
			if scroll_vertical != before:
				accept_event()
