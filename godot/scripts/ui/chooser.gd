class_name Chooser
extends Button
## One setting with a few values. Shows the current one. A click or Enter goes
## to the next, the arrow keys go both ways, and no list pops up.

signal picked(value: Variant)

const ARROW := 5.0
const ARROW_EDGE := 12.0

## Rows of [value, text].
var choices: Array[Array] = []
var index := 0


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	pressed.connect(func() -> void: _step(1))


func show_value(value: Variant) -> void:
	index = maxi(0, choices.find_custom(func(choice: Array) -> bool: return choice[0] == value))
	text = choices[index][1]


func _step(by: int) -> void:
	index = posmod(index + by, choices.size())
	text = choices[index][1]
	picked.emit(choices[index][0])


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	for way: Array in [[&"ui_left", -1], [&"ui_right", 1]]:
		if event.is_action_pressed(way[0]):
			accept_event()
			_step(way[1])


func _draw() -> void:
	var color := get_theme_color("font_disabled_color" if disabled else "font_color")
	for side: float in [-1.0, 1.0]:
		var at := Vector2(ARROW_EDGE if side < 0.0 else size.x - ARROW_EDGE, size.y / 2.0)
		draw_polyline([at + Vector2(-side * ARROW / 2.0, -ARROW), at + Vector2(side * ARROW / 2.0, 0.0),
				at + Vector2(-side * ARROW / 2.0, ARROW)], color, 1.5, true)
