extends SceneTree
## Writes default_bus_layout.tres, which the engine loads by itself:
##
##   godot --headless --path godot -s res://tools/make_bus_layout.gd


func _init() -> void:
	while AudioServer.bus_count > 1:
		AudioServer.remove_bus(1)
	for bus in AudioCues.BUSES.slice(1):
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, AudioCues.MASTER)
	# Several cues at once must not distort.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	quit(ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres"))
