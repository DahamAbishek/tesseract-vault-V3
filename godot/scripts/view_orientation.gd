class_name ViewOrientation
extends RefCounted
## Translates between what the player sees and the vault's fixed axes. Port of
## frontend/src/ui/viewOrientation.ts for the one fixed camera of Phase 1.
## Picks WHICH move to ask for, never what the move does.

const UP_RIGHT := "up_right"
const DOWN_RIGHT := "down_right"
const DOWN_LEFT := "down_left"
const UP_LEFT := "up_left"
const UP := "up"
const DOWN := "down"

## What each screen direction means from the (1,1,1) camera.
const SLOT_DIRECTION: Dictionary[String, String] = {
	UP_RIGHT: "-z", DOWN_RIGHT: "+x", DOWN_LEFT: "+z", UP_LEFT: "-x", UP: "+y", DOWN: "-y",
}


## The turn that LOOKS clockwise (or not) from `camera_position`.
##
## The engine's clockwise is +90 degrees by the right-hand rule, which looks
## counter-clockwise from the +axis side and clockwise from the other.
static func rotate_move_for(layer: Layer, looks_clockwise: bool, camera_position: Vector3) -> VaultMove:
	var on_positive_side := camera_position[VaultTypes.AXIS_INDEX[layer.axis]] >= 0.0
	return VaultMove.rotate(layer.axis, layer.index, looks_clockwise != on_positive_side)
