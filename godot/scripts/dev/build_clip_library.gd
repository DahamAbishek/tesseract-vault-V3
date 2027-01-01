extends SceneTree
## Copies the clips the game uses out of the two animation packs into one
## library. Run again after changing CharacterMotion.CLIP:
##
##   godot --headless --path godot -s res://scripts/dev/build_clip_library.gd

const PACKS: Array[String] = [
	"res://assets/animations/universal_animation_library/UAL1_Standard.glb",
	"res://assets/animations/universal_animation_library_2/UAL2_Standard.glb",
]
const OUTPUT := "res://assets/animations/vault_clips/vault_clips.res"


func _initialize() -> void:
	# Loaded by name: this has to work before the library exists.
	var clips: Dictionary = (load("res://scripts/characters/character_motion.gd") as Script).get_script_constant_map()["CLIP"]
	var library := AnimationLibrary.new()
	for pack in PACKS:
		var scene := (load(pack) as PackedScene).instantiate()
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		for clip: StringName in clips.values():
			if player.has_animation(clip) and not library.has_animation(clip):
				library.add_animation(clip, player.get_animation(clip).duplicate())
				print("%s from %s" % [clip, pack.get_file()])
		scene.free()
	print("saved %d of %d clips: %s" % [library.get_animation_list().size(), clips.size(), error_string(ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS))])
	quit()
