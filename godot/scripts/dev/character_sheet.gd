extends Node3D
## Every clip the game uses, labelled, on all three looks.

const ACROSS := 2.3
const DOWN := 3.3
const MOMENT := 0.6
const STEPS := 20


func _ready() -> void:
	add_child((load("res://scenes/dev_lighting.tscn") as PackedScene).instantiate())
	var camera := Camera3D.new()
	camera.fov = 19.0
	add_child(camera)
	camera.look_at_from_position(Vector3(ACROSS * 4.0, 3.0, 36.0), Vector3(ACROSS * 4.0, -2.4, 0.0))
	var looks: Array[CharacterLook] = [CharacterLook.player(), CharacterLook.guard(0), CharacterLook.guard(1)]
	for row in looks.size():
		for kind: CharacterMotion.Kind in CharacterMotion.CLIP:
			var at := Vector3(kind * ACROSS, -row * DOWN, 0.0)
			var model := CharacterModel.new(looks[row])
			model.position = at
			model.rotation.y = 0.6
			add_child(model)
			model.set_process(false)
			model.play(CharacterMotion.make(kind))
			for _step in STEPS:
				model.advance(MOMENT / STEPS, 7.0 / STEPS)
			var title := Palette.label("%s\n%s" % [CharacterMotion.Kind.find_key(kind), CharacterMotion.CLIP[kind]], Palette.HIGHLIGHT, 40)
			title.position = at + Vector3(0.0, -0.35, 0.3)
			add_child(title)
