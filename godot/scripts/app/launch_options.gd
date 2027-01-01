class_name LaunchOptions
extends RefCounted
## What comes after `--` on the command line. `--quality`, `--haze` and
## `--deterministic` are read where they are used.

const LEVEL := "--level="
const DATA_DIR := "--data-dir="


static func level() -> String:
	return value_of(LEVEL, OS.get_cmdline_user_args())


static func data_dir() -> String:
	return value_of(DATA_DIR, OS.get_cmdline_user_args())


## The text after `option`, or "" if it is not there.
static func value_of(option: String, arguments: PackedStringArray) -> String:
	for argument in arguments:
		if argument.begins_with(option):
			return argument.trim_prefix(option)
	return ""
