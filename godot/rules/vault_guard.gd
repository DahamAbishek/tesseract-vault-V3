class_name VaultGuard
extends RefCounted
## A patrolling guard. Port of models.Guard. Treat as immutable: change a copy.

var guard_id: String
var position: Vector3i
## Always level, never +y or -y.
var facing: String
## Waypoints in WORLD positions, which don't turn with the rooms. Fewer than
## two means a stationary sentry.
var patrol_route: Array[Vector3i]
## Index of the waypoint the guard is heading for.
var route_index: int
var detection: String


static func from_dict(data: Dictionary) -> VaultGuard:
	var guard := VaultGuard.new()
	guard.guard_id = data["guard_id"]
	guard.position = VaultTypes.array_to_coord(data["position"])
	guard.facing = data["facing"]
	var route: Array[Vector3i] = []
	for waypoint: Array in data["patrol_route"]:
		route.append(VaultTypes.array_to_coord(waypoint))
	route.make_read_only()
	guard.patrol_route = route
	guard.route_index = int(data["route_index"])
	guard.detection = data["detection"]
	return guard


func copy() -> VaultGuard:
	var guard := VaultGuard.new()
	guard.guard_id = guard_id
	guard.position = position
	guard.facing = facing
	guard.patrol_route = patrol_route
	guard.route_index = route_index
	guard.detection = detection
	return guard


func with_detection(level: String) -> VaultGuard:
	var guard := copy()
	guard.detection = level
	return guard


func to_dict() -> Dictionary:
	return {
		"guard_id": guard_id,
		"position": VaultTypes.coord_to_array(position),
		"facing": facing,
		"patrol_route": patrol_route.map(VaultTypes.coord_to_array),
		"route_index": route_index,
		"detection": detection,
	}
