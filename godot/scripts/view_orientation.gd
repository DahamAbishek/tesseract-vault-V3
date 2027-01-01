class_name ViewOrientation
extends RefCounted
## Translates between what the player sees and the vault's fixed axes. Port of
## frontend/src/ui/viewOrientation.ts, widened from 4 quarter turns to all 24
## ways the view can be turned. `frame` is OrbitRig.control_frame().
## Picks WHICH move to ask for, never what the move does.

const UP_RIGHT := "up_right"
const DOWN_RIGHT := "down_right"
const DOWN_LEFT := "down_left"
const UP_LEFT := "up_left"
const UP := "up"
const DOWN := "down"

## What each screen direction means from the default (1,1,1) camera.
const SLOT_DIRECTION: Dictionary[String, String] = {
	UP_RIGHT: "-z", DOWN_RIGHT: "+x", DOWN_LEFT: "+z", UP_LEFT: "-x", UP: "+y", DOWN: "-y",
}


## The vault direction that `slot` stands for when the view has turned by `frame`.
static func direction_for(slot: String, frame: Basis) -> String:
	var turned := frame * Vector3(VaultTypes.DIRECTION_VECTOR[SLOT_DIRECTION[slot]])
	return VaultTypes.DIRECTION_VECTOR.find_key(Vector3i(turned.round()))


## The camera position to judge turns from: the default one, turned by `frame`.
static func aligned_camera(frame: Basis) -> Vector3:
	return frame * Layout.CAMERA_POSITION


## The turn that LOOKS clockwise (or not) from `camera_position`.
##
## The engine's clockwise is +90 degrees by the right-hand rule, which looks
## counter-clockwise from the +axis side and clockwise from the other.
static func rotate_move_for(layer: Layer, looks_clockwise: bool, camera_position: Vector3) -> VaultMove:
	var on_positive_side := camera_position[VaultTypes.AXIS_INDEX[layer.axis]] >= 0.0
	return VaultMove.rotate(layer.axis, layer.index, looks_clockwise != on_positive_side)
