class_name Determinism
extends RefCounted
## One switch that makes every effect repeatable, for tests and pictures:
##
##   godot --path godot -- --deterministic
##
## With it, flicker stands still, dust and grain keep one fixed pattern, and
## nothing blends with earlier frames. Normal play has it off.

const FLAG := "--deterministic"


static func is_on() -> bool:
	return FLAG in OS.get_cmdline_user_args()
