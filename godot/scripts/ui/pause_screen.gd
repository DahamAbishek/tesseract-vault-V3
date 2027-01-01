class_name PauseScreen
extends Screen
## Pause. Restarting asks first once there is something to lose.

const RESUME := &"resume"
const RESTART := &"restart"
const CONTROLS := &"controls"
const SETTINGS := &"settings"
const QUIT_TO_MENU := &"quit_to_menu"
const ASK := &"ask"
const KEEP := &"keep"

## Set by App before the screen opens.
var turns := 0

var _menu: VBoxContainer
var _question: VBoxContainer
var _text: Label
var _keep: Button


func _init() -> void:
	super()
	_add_shade()
	_menu = _add_dialog("Paused")
	_add_button(_menu, "Resume", RESUME)
	_add_button(_menu, "Restart", ASK)
	_add_button(_menu, "Controls", CONTROLS)
	_add_button(_menu, "Settings", SETTINGS)
	_add_button(_menu, "Quit to menu", QUIT_TO_MENU)
	_question = _add_dialog("Restart the level?")
	_text = make_label("")
	_question.add_child(_text)
	_keep = _add_button(_question, "Keep playing", KEEP)
	_add_button(_question, "Restart", RESTART)
	chosen.connect(_on_chosen)


func _refresh() -> void:
	_show_question(false)


func go_back() -> bool:
	if not frame_of(_question).visible:
		return false
	_show_question(false)
	_first.grab_focus()
	return true


func ask_restart() -> void:
	if turns == 0:
		chosen.emit(RESTART)
		return
	_text.text = "You are %d %s in." % [turns, "turn" if turns == 1 else "turns"]
	_show_question(true)
	_keep.grab_focus()


func _on_chosen(action: StringName) -> void:
	if action == ASK:
		ask_restart()
	elif action == KEEP:
		go_back()


func _show_question(asking: bool) -> void:
	frame_of(_menu).visible = not asking
	frame_of(_question).visible = asking
