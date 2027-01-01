class_name DevGate
extends RefCounted
## Whether the debug keys and test hooks work: in the editor, in a debug
## build, or when asked for. A player's build has none of them.

const FLAG := "--dev"


static func is_open() -> bool:
	return allows(OS.has_feature, OS.get_cmdline_user_args())


## `has_feature` answers like OS.has_feature, so that a test can pretend.
static func allows(has_feature: Callable, arguments: PackedStringArray) -> bool:
	return has_feature.call("editor") or has_feature.call("debug") or FLAG in arguments
