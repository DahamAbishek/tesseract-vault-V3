class_name LevelCard
extends Button
## One level in the level select: name, best turns and where you are with it.

const WIDTH := 190.0
const HEIGHT := 190.0

var _best := Screen.make_label("", "Number")
var _state := Screen.make_label("", "Small")


func _init(number: int, level_name: String) -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	accessibility_name = "Level %d, %s" % [number, level_name]
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var title := Screen.make_label(level_name)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for part: Control in [Screen.make_label("Level %d" % number, "Overline"), title, Screen.make_label("Best turns", "Overline"), _best, _state]:
		column.add_child(part)
	add_child(margin)
	# The button itself gets every click.
	for part: Control in find_children("*", "Control", true, false):
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


## `turns_in` is how far a saved run is, 0 if there is none worth mentioning.
func show_progress(best: int, turns_in: int, is_broken: bool) -> void:
	_best.text = "-" if best == 0 else str(best)
	var words: Array[String] = []
	if best > 0:
		words.append("Completed")
	if is_broken:
		words.append("Save damaged")
	elif turns_in > 0:
		words.append("At turn %d" % turns_in)
	_state.text = ", ".join(words) if not words.is_empty() else "Not completed"
	accessibility_description = "Best turns: %s. %s." % [_best.text, _state.text]
