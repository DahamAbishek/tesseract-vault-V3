class_name AppFlow
extends RefCounted
## Which screen the game is on, and every way from one to another. The only
## place that knows. It holds no nodes, so a test can walk the whole table.

signal changed(from: State, to: State)

enum State { BOOT, MENU, LEVELS, SETTINGS, CONTROLS, CREDITS, LOADING, PLAYING, PAUSED, RESULT }

const WAYS: Dictionary[State, Array] = {
	State.BOOT: [State.LOADING],
	State.MENU: [State.LEVELS, State.SETTINGS, State.CONTROLS, State.CREDITS, State.LOADING],
	State.LEVELS: [State.MENU, State.LOADING],
	State.SETTINGS: [State.MENU, State.PAUSED],
	State.CONTROLS: [State.MENU, State.PAUSED],
	State.CREDITS: [State.MENU],
	State.LOADING: [State.MENU, State.PLAYING],
	State.PLAYING: [State.PAUSED, State.RESULT, State.LOADING],
	State.PAUSED: [State.PLAYING, State.SETTINGS, State.CONTROLS, State.LOADING],
	State.RESULT: [State.LOADING],
}
## Opened from the menu or from pause, and they go back to where they came from.
const SHARED: Array[State] = [State.SETTINGS, State.CONTROLS]

var state := State.BOOT
## Who opened a shared screen.
var opener := State.MENU


func can_go(to: State) -> bool:
	if state in SHARED and to != opener:
		return false
	return to in WAYS[state]


## Refuses quietly: a click that comes too late is normal, not an error.
func go(to: State) -> bool:
	if not can_go(to):
		return false
	var from := state
	if to in SHARED:
		opener = from
	state = to
	changed.emit(from, to)
	return true


## Where Escape leads, or the same state if nowhere. Leaving a finished run
## needs a level build, so the result screen handles that one itself.
func way_back() -> State:
	match state:
		State.SETTINGS, State.CONTROLS:
			return opener
		State.LEVELS, State.CREDITS:
			return State.MENU
		State.PLAYING:
			return State.PAUSED
		State.PAUSED:
			return State.PLAYING
	return state


## A level is on screen, perhaps behind a menu.
func in_game() -> bool:
	return state in [State.PLAYING, State.PAUSED, State.RESULT] or (state in SHARED and opener == State.PAUSED)
