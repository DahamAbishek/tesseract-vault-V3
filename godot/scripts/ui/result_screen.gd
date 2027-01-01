class_name ResultScreen
extends Screen
## How a run ended.

const AGAIN := &"again"
const NEXT := &"next"
const QUIT_TO_MENU := PauseScreen.QUIT_TO_MENU

var _heading: Label
var _text: Label
var _turns: Label
var _best: Label
var _new_best: Label
var _next: Button
var _again: Button


func _init() -> void:
	super()
	_add_shade()
	var column := _add_dialog("Result")
	_heading = column.get_child(0)
	_text = make_label("")
	column.add_child(_text)
	var figures := GridContainer.new()
	figures.columns = 2
	figures.add_theme_constant_override("h_separation", 40)
	for title: String in ["Turns", "Best"]:
		figures.add_child(make_label(title, "Overline"))
	_turns = make_label("", "Number")
	_best = make_label("-", "Number")
	figures.add_child(_turns)
	figures.add_child(_best)
	column.add_child(figures)
	_new_best = make_label("New best")
	column.add_child(_new_best)
	column.add_child(HSeparator.new())
	_next = _add_button(column, "Next level", NEXT)
	_again = _add_button(column, "Try again", AGAIN)
	_add_button(column, "Quit to menu", QUIT_TO_MENU)


## `best` is 0 if the level was never won.
func show_result(state: VaultState, best: int, is_new: bool) -> void:
	var won := state.status == VaultTypes.WON
	_heading.text = "You escaped" if won else "You were caught"
	_text.text = "The gold is yours." if won else "A guard raised the alarm."
	_turns.text = str(state.turn_count)
	_best.text = "-" if best == 0 else str(best)
	_new_best.visible = is_new
	_next.visible = won
	_again.text = "Play again" if won else "Try again"
	_first = _next if won else _again
