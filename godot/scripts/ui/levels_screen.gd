class_name LevelsScreen
extends Screen
## Level select. Asks before a saved run is thrown away, and says why one
## can't be loaded.

## `resume` goes on with the saved run. Otherwise the level starts over.
signal level_picked(level_id: String, resume: bool)

const BACK := ControlsScreen.BACK
const LEAVE := &"leave_it"
## Announced for their sound only. What they do goes through level_picked.
const PICKED := &"level_picked"
const ASKED := &"level_asked"
const RESUME := &"resume_run"
const START_OVER := &"start_over"

## Set by App before the screen opens: level id to {best, turns, problem}.
var progress: Dictionary[String, Dictionary] = {}

var _cards: Dictionary[String, LevelCard] = {}
var _list: Control
var _question: Control
var _heading: Label
var _text: Label
var _resume: Button
var _restart: Button
## The level the question is about.
var _asked := ""


func _init() -> void:
	super()
	_add_shade()
	var page := _add_dialog("Choose a level")
	_list = frame_of(page)
	var row := HBoxContainer.new()
	page.add_child(row)
	for level_id in GameSession.level_ids():
		var card := LevelCard.new(_cards.size() + 1, GameSession.name_of(level_id))
		card.pressed.connect(_on_card.bind(level_id))
		follow_mouse(card)
		row.add_child(card)
		_cards[level_id] = card
	page.add_child(HSeparator.new())
	_add_button(page, "Back", BACK).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_build_question()


func _build_question() -> void:
	var column := _add_dialog("Question")
	_question = frame_of(column)
	_heading = column.get_child(0)
	_text = make_label("")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_text)
	_resume = _add_button(column, "Resume", RESUME)
	_resume.pressed.connect(func() -> void: level_picked.emit(_asked, true))
	_restart = _add_button(column, "Start over", START_OVER)
	_restart.pressed.connect(func() -> void: level_picked.emit(_asked, false))
	_add_button(column, "Leave it", LEAVE).pressed.connect(go_back)


func _refresh() -> void:
	_question.visible = false
	_list.visible = true
	for level_id in _cards:
		var so_far := progress[level_id]
		_cards[level_id].show_progress(so_far["best"], so_far["turns"], so_far["problem"] != "")
	_first = _cards.values()[0]


func _on_card(level_id: String) -> void:
	if progress[level_id]["turns"] > 0 or progress[level_id]["problem"] != "":
		chosen.emit(ASKED)
		ask(level_id)
	else:
		chosen.emit(PICKED)
		level_picked.emit(level_id, false)


func ask(level_id: String) -> void:
	_asked = level_id
	var problem: String = progress[level_id]["problem"]
	_heading.text = "Resume or restart?" if problem == "" else "This run can't be loaded"
	_text.text = "You are %d turns into %s." % [progress[level_id]["turns"], GameSession.name_of(level_id)] if problem == "" \
			else "%s %s" % [GameSession.name_of(level_id) + ":", problem]
	_resume.visible = problem == ""
	_restart.text = "Start over" if problem == "" else "Discard it and start over"
	_question.visible = true
	_list.visible = false
	(_resume if problem == "" else _restart).grab_focus()


func go_back() -> bool:
	if not _question.visible:
		return false
	_question.visible = false
	_list.visible = true
	_cards[_asked].grab_focus()
	return true
