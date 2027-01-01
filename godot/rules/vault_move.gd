class_name VaultMove
extends RefCounted
## One player action. Port of the Move union in models.py, tagged by `action`.
## Fields that don't belong to the action keep their defaults.

const ROTATE := "rotate"
const STEP := "step"
const WAIT := "wait"
const INTERACT := "interact"

var action: String
var direction: String = ""
var axis: String = ""
var layer_index: int = 0
## +90 degrees by the right-hand rule about +axis. Seen from the +axis side
## that LOOKS counter-clockwise (see ViewOrientation).
var clockwise: bool = false


static func step(toward: String) -> VaultMove:
	var move := VaultMove.new()
	move.action = STEP
	move.direction = toward
	return move


static func rotate(about: String, layer: int, is_clockwise: bool) -> VaultMove:
	var move := VaultMove.new()
	move.action = ROTATE
	move.axis = about
	move.layer_index = layer
	move.clockwise = is_clockwise
	return move


static func wait() -> VaultMove:
	var move := VaultMove.new()
	move.action = WAIT
	return move


static func interact() -> VaultMove:
	var move := VaultMove.new()
	move.action = INTERACT
	return move


static func from_dict(data: Dictionary) -> VaultMove:
	match data["action"]:
		STEP:
			return step(data["direction"])
		ROTATE:
			return rotate(data["axis"], int(data["layer_index"]), data["clockwise"])
		INTERACT:
			return interact()
	return wait()
