class_name VaultState
extends RefCounted
## The whole game state. Port of models.VaultState, with the same field names
## in the same order. The rules never change a state they were given: they
## copy() it and change the copy, which is not shared yet.

## Keyed "x,y,z". The key order is part of the rules: open_doorways follows it.
var rooms: Dictionary[String, VaultRoom]
var player_position: Vector3i
## Always horizontal. No rule depends on it; it gives the figure a front.
var player_facing: String
var guards: Array[VaultGuard]
var turn_count: int
## The exit belongs to the outer shell, so turns never move it.
var exit_position: Vector3i
var exit_face: String
var has_objective: bool
var has_key: bool
var status: String


static func from_dict(data: Dictionary) -> VaultState:
	var state := VaultState.new()
	var typed_rooms: Dictionary[String, VaultRoom] = {}
	for key: String in data["rooms"]:
		typed_rooms[key] = VaultRoom.from_dict(data["rooms"][key])
	state.set_rooms(typed_rooms)
	state.player_position = VaultTypes.array_to_coord(data["player_position"])
	state.player_facing = data["player_facing"]
	var typed_guards: Array[VaultGuard] = []
	for guard: Dictionary in data["guards"]:
		typed_guards.append(VaultGuard.from_dict(guard))
	state.set_guards(typed_guards)
	state.turn_count = int(data["turn_count"])
	state.exit_position = VaultTypes.array_to_coord(data["exit_position"])
	state.exit_face = data["exit_face"]
	state.has_objective = data["has_objective"]
	state.has_key = data["has_key"]
	state.status = data["status"]
	return state


## Shallow on purpose: rooms and guards are immutable, so states can share them.
func copy() -> VaultState:
	var state := VaultState.new()
	state.rooms = rooms
	state.player_position = player_position
	state.player_facing = player_facing
	state.guards = guards
	state.turn_count = turn_count
	state.exit_position = exit_position
	state.exit_face = exit_face
	state.has_objective = has_objective
	state.has_key = has_key
	state.status = status
	return state


## Takes ownership and freezes, so a stray in-place edit fails loudly.
func set_rooms(new_rooms: Dictionary[String, VaultRoom]) -> void:
	rooms = new_rooms
	rooms.make_read_only()


func set_guards(new_guards: Array[VaultGuard]) -> void:
	guards = new_guards
	guards.make_read_only()


func room_at(coord: Vector3i) -> VaultRoom:
	return rooms[VaultTypes.coord_to_key(coord)]


func to_dict() -> Dictionary:
	var room_data := {}
	for key in rooms:
		room_data[key] = rooms[key].to_dict()
	return {
		"rooms": room_data,
		"player_position": VaultTypes.coord_to_array(player_position),
		"player_facing": player_facing,
		"guards": guards.map(func(guard: VaultGuard) -> Dictionary: return guard.to_dict()),
		"turn_count": turn_count,
		"exit_position": VaultTypes.coord_to_array(exit_position),
		"exit_face": exit_face,
		"has_objective": has_objective,
		"has_key": has_key,
		"status": status,
	}
