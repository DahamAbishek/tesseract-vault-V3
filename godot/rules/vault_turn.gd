class_name VaultTurn
extends RefCounted
## Resolves one full turn. Port of backend/app/core/engine.py:
##
##   1. The player's action. An illegal one uses no turn.
##   2. Walking into a guard's room is an instant loss.
##   3. Standing on the exit with the gold wins, before the guards act.
##   4. ALL guards take one patrol step, and only then do they all look.
##   5. Any guard alerted is a loss.
##
## The turn counter goes up once on every path past step 1.

# --- vision -------------------------------------------------------------------

## A guard sees its own room, and the next one if it faces an open doorway.
static func visible_cells(state: VaultState, guard: VaultGuard) -> Array[Vector3i]:
	var seen: Array[Vector3i] = [guard.position]
	var ahead := VaultMatrix.neighbor(guard.position, guard.facing)
	if ahead in VaultMatrix.connections(state, guard.position):
		seen.append(ahead)
	seen.sort()
	return seen


static func guard_sight(state: VaultState) -> Dictionary[String, Array]:
	var sight: Dictionary[String, Array] = {}
	for guard in state.guards:
		sight[guard.guard_id] = visible_cells(state, guard)
	return sight


## One level up for each turn in view. Being in the guard's own room skips
## straight to the top, and out of sight suspicion is forgotten at once.
static func _next_detection(state: VaultState, guard: VaultGuard) -> String:
	if state.player_position == guard.position:
		return VaultTypes.ALERTED
	if state.player_position in visible_cells(state, guard):
		return VaultTypes.SUSPICIOUS if guard.detection == VaultTypes.UNAWARE else VaultTypes.ALERTED
	return VaultTypes.UNAWARE if guard.detection == VaultTypes.SUSPICIOUS else guard.detection


# --- guard movement -------------------------------------------------------------

## One step along the patrol route, over the doors as they are now. A guard
## carried off its beat by a turn walks back, and waits if there is no way.
static func _patrol_step(state: VaultState, guard: VaultGuard) -> VaultGuard:
	var route := guard.patrol_route
	if route.size() < 2:
		return guard

	var moved := guard.copy()
	moved.route_index = guard.route_index % route.size()
	if guard.position == route[moved.route_index]:
		moved.route_index = (moved.route_index + 1) % route.size()

	var next := VaultPathfinding.next_step_toward(state, guard.position, route[moved.route_index])
	if next != VaultPathfinding.NO_STEP:
		moved.position = next
		moved.facing = VaultMatrix.level_facing(VaultMatrix.direction_between(guard.position, next), guard.facing)
	return moved


# --- player actions ---------------------------------------------------------------

## Why the player can't step that way right now, or "" if they can.
static func _blocked_reason(state: VaultState, direction: String) -> String:
	var here := state.player_position
	var target := VaultMatrix.neighbor(here, direction)
	if target not in VaultMatrix.connections(state, here):
		return "No open door toward %s from %s" % [direction, VaultTypes.show_coord(here)]
	if state.room_at(target).locked and not state.has_key:
		return "Room %s is locked" % VaultTypes.show_coord(target)
	return ""


## Directions the player may step in. Says nothing about safety: walking into
## a guard's room is allowed, and loses.
static func legal_steps(state: VaultState) -> Array[String]:
	var steps: Array[String] = []
	if state.status == VaultTypes.IN_PROGRESS:
		for direction in VaultTypes.DIRECTIONS:
			if _blocked_reason(state, direction) == "":
				steps.append(direction)
	return steps


## Whether there is something to pick up in the player's room.
static func can_interact(state: VaultState) -> bool:
	if state.status != VaultTypes.IN_PROGRESS:
		return false
	var room := state.room_at(state.player_position)
	return room.has_key or (room.room_type == VaultTypes.ROOM_OBJECTIVE and not state.has_objective)


## Fills in `after_action` and the first event, or reports why it can't.
static func _act(state: VaultState, move: VaultMove) -> TurnResult:
	match move.action:
		VaultMove.ROTATE:
			return _act_rotate(state, move)
		VaultMove.STEP:
			return _act_step(state, move)
		VaultMove.INTERACT:
			return _act_interact(state)
	return _acted(state, "Player waited")


static func _acted(after_action: VaultState, event: String) -> TurnResult:
	var result := TurnResult.new()
	result.ok = true
	result.after_action = after_action
	result.events.append(event)
	return result


static func _act_rotate(state: VaultState, move: VaultMove) -> TurnResult:
	if move.layer_index < 0 or move.layer_index >= VaultTypes.GRID_SIZE:
		return TurnResult.invalid("layer_index must be 0, 1 or 2, got %d" % move.layer_index)
	var way := "clockwise" if move.clockwise else "counter-clockwise"
	var turned := VaultMatrix.rotate_layer(state, move.axis, move.layer_index, move.clockwise)
	return _acted(turned, "Rotated %s-layer %d %s" % [move.axis, move.layer_index, way])


static func _act_step(state: VaultState, move: VaultMove) -> TurnResult:
	var blocked := _blocked_reason(state, move.direction)
	if blocked != "":
		return TurnResult.invalid(blocked)
	var next := state.copy()
	next.player_position = VaultMatrix.neighbor(state.player_position, move.direction)
	next.player_facing = VaultMatrix.level_facing(move.direction, state.player_facing)
	return _acted(next, "Player moved to %s" % VaultTypes.show_coord(next.player_position))


static func _act_interact(state: VaultState) -> TurnResult:
	if not can_interact(state):
		return TurnResult.invalid("Nothing to interact with here")
	var next := state.copy()
	var here := VaultTypes.coord_to_key(state.player_position)
	if not state.rooms[here].has_key:
		next.has_objective = true
		return _acted(next, "Picked up the gold")
	# Overwriting an existing key keeps its place in the order, as in Python.
	var rooms := state.rooms.duplicate()
	rooms[here] = state.rooms[here].without_key()
	next.set_rooms(rooms)
	next.has_key = true
	return _acted(next, "Picked up the key")


# --- the turn -----------------------------------------------------------------------

static func play_turn(before: VaultState, move: VaultMove) -> TurnResult:
	if before.status != VaultTypes.IN_PROGRESS:
		return TurnResult.invalid("The game is over (%s)" % before.status)

	var result := _act(before, move)
	if not result.ok:
		return result
	var next := result.after_action.copy()

	if not _player_met_a_guard(next, result.events):
		if next.has_objective and next.player_position == next.exit_position:
			result.events.append("Escaped with the gold: you win")
			next.status = VaultTypes.WON
		else:
			_guards_respond(next, result.events)

	next.turn_count += 1
	result.state = next
	return result


## Alerts only the first guard in that room. The others don't get to move.
## `next` is this turn's own copy, so it may be changed.
static func _player_met_a_guard(next: VaultState, events: Array[String]) -> bool:
	for i in next.guards.size():
		var guard := next.guards[i]
		if guard.position != next.player_position:
			continue
		events.append("%s is alerted: you walked into its room" % guard.guard_id)
		var guards := next.guards.duplicate()
		guards[i] = guard.with_detection(VaultTypes.ALERTED)
		next.set_guards(guards)
		next.status = VaultTypes.LOST
		return true
	return false


## Two passes on purpose: every guard moves before any guard looks.
static func _guards_respond(next: VaultState, events: Array[String]) -> void:
	var moved: Array[VaultGuard] = []
	for guard in next.guards:
		moved.append(_patrol_step(next, guard))
	next.set_guards(moved)

	var looked: Array[VaultGuard] = []
	var alarm := false
	for guard in next.guards:
		var level := _next_detection(next, guard)
		if level != guard.detection:
			events.append("%s is now %s" % [guard.guard_id, level])
		alarm = alarm or level == VaultTypes.ALERTED
		looked.append(guard.with_detection(level))
	next.set_guards(looked)

	if alarm:
		events.append("A guard raised the alarm: you lose")
		next.status = VaultTypes.LOST
