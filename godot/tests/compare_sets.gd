extends TestRunner
## Compares two folders of pictures with the same names.
##
##   godot --headless --path godot -s res://tests/compare_sets.gd -- <folder a> <folder b>
##
## Passes if at least 99.9% of the pixels are within 1/255 in every channel.

const SHARE_ALLOWED := 0.001


func label() -> String:
	return "COMPARE"


func run() -> void:
	var folders := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at(folders[0]):
		if file.get_extension() not in ["webp", "jpg"]:
			continue
		var a := Image.load_from_file(folders[0].path_join(file))
		var b := Image.load_from_file(folders[1].path_join(file))
		var result := Stage.compare(a, b)
		print("COMPARE %s: mean %.4f, %.4f%% of pixels off by more than 1, worst %d" % [
				file, result["mean"], result["share"] * 100.0, int(result["worst"])])
		check(result["share"] <= SHARE_ALLOWED, "%s differs" % file)
