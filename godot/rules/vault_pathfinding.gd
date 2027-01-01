class_name VaultPathfinding
extends RefCounted
## Shortest paths through the doors as they are right now. Port of
## backend/app/core/pathfinding.py.

## Returned when there is no step to take. Off the grid, so never a real cell.
const NO_STEP := Vector3i(-1, -1, -1)


## Breadth-first path including both ends, or empty if there is no way.
## Neighbours are visited in connections() order, so ties always resolve the
## same way and guards are predictable.
static func shortest_path(state: VaultState, start: Vector3i, goal: Vector3i) -> Array[Vector3i]:
	if start == goal:
		return [start]
	# Doubles as the "seen" set.
	var came_from: Dictionary[Vector3i, Vector3i] = {start: start}
	var frontier: Array[Vector3i] = [start]
	var head := 0
	while head < frontier.size():
		var current := frontier[head]
		head += 1
		for next in VaultMatrix.connections(state, current):
			if came_from.has(next):
				continue
			came_from[next] = current
			if next == goal:
				return _walk_back(came_from, start, goal)
			frontier.append(next)
	return []


static func _walk_back(came_from: Dictionary[Vector3i, Vector3i], start: Vector3i, goal: Vector3i) -> Array[Vector3i]:
	var path: Array[Vector3i] = [goal]
	while path[-1] != start:
		path.append(came_from[path[-1]])
	path.reverse()
	return path


## The first cell to move into, or NO_STEP if already there or stranded.
static func next_step_toward(state: VaultState, start: Vector3i, goal: Vector3i) -> Vector3i:
	var path := shortest_path(state, start, goal)
	return path[1] if path.size() >= 2 else NO_STEP
