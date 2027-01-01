class_name GameView
extends RefCounted
## A state and everything the rules make of it, so the scene and the HUD never
## work out a rule themselves. Same shape as GameView in backend/app/main.py.

var state: VaultState
var events: Array[String] = []
## Null unless a move was just played.
var after_action: VaultState
var legal_steps: Array[String] = []
var can_interact: bool = false
## Pairs [Vector3i, Vector3i] of rooms joined by an open doorway.
var open_doorways: Array[Array] = []
## guard_id -> the cells (Vector3i) that guard can see, its own included.
var guard_sight: Dictionary[String, Array] = {}


## `turn` is the one that led to `of_state`, if any.
static func describe(of_state: VaultState, turn: TurnResult = null) -> GameView:
	var view := GameView.new()
	view.state = of_state
	if turn != null:
		view.events = turn.events
		view.after_action = turn.after_action
	view.legal_steps = VaultTurn.legal_steps(of_state)
	view.can_interact = VaultTurn.can_interact(of_state)
	view.open_doorways = VaultMatrix.open_doorways(of_state)
	view.guard_sight = VaultTurn.guard_sight(of_state)
	return view


func to_dict() -> Dictionary:
	var sight := {}
	for guard_id in guard_sight:
		sight[guard_id] = guard_sight[guard_id].map(VaultTypes.coord_to_array)
	return {
		"state": state.to_dict(),
		"events": events,
		"after_action": after_action.to_dict() if after_action != null else null,
		"legal_steps": legal_steps,
		"can_interact": can_interact,
		"open_doorways": open_doorways.map(func(pair: Array) -> Array: return pair.map(VaultTypes.coord_to_array)),
		"guard_sight": sight,
	}
