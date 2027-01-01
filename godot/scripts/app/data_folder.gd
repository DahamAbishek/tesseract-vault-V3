class_name DataFolder
extends RefCounted
## Where the game writes: user://, or the folder given with `--data-dir=`.
## Every test gives one, so that tests never touch a player's files.

const HOME := "user://"


static func path_of(file: String) -> String:
	var base := LaunchOptions.data_dir()
	return (HOME if base == "" else base).path_join(file)


## Makes the folder a file goes into.
static func prepare(path: String) -> Error:
	return DirAccess.make_dir_recursive_absolute(path.get_base_dir())
