class_name Determinism
extends RefCounted
## One switch that makes every effect repeatable, for tests and pictures:
##
##   godot --path godot -- --deterministic
##
## With it, flicker stands still, dust and grain keep one fixed pattern, and
## nothing blends with earlier frames. Normal play has it off.

const FLAG := "--deterministic"

## The player's "Reduce motion": what only decorates stands still as well.
## Steps, turns and alarms go on, because they say something.
static var reduce_motion := false


static func is_on() -> bool:
	return FLAG in OS.get_cmdline_user_args()


static func holds_still() -> bool:
	return is_on() or reduce_motion
