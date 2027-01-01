extends SceneTree
## Draws the colour grade's lookup table. Original work, from the numbers below.
##
##   godot --headless --path godot -s res://tools/make_grade.gd
##
## Then run --import once. The table is a strip of slices, one per step of blue.

const OUT := "res://assets/look/vault_grade/vault_grade.png"
const SIZE := 32
const COLUMNS := 16
## Share of the colour that greys lose. Colours that are already strong keep
## theirs: those are the guards' states, the gold, the key and the exit.
const DESATURATE := 0.38
const MEANS_SOMETHING_FROM := 0.28
const MEANS_SOMETHING_TO := 0.5
## Shadows lean toward cold steel, lights toward tungsten.
const SHADOWS := Vector3(-0.010, 0.002, 0.014)
const LIGHTS := Vector3(0.016, 0.004, -0.014)
## Strength of the S-curve. Pushes shadows down without reaching black.
const CONTRAST := 0.16


func _initialize() -> void:
	@warning_ignore("integer_division")
	var strip := Image.create(SIZE * COLUMNS, SIZE * (SIZE / COLUMNS), false, Image.FORMAT_RGB8)
	for blue in SIZE:
		for green in SIZE:
			for red in SIZE:
				var color := _graded(Vector3(red, green, blue) / (SIZE - 1.0))
				@warning_ignore("integer_division")
				strip.set_pixel(blue % COLUMNS * SIZE + red, blue / COLUMNS * SIZE + green, Color(color.x, color.y, color.z))
	print("saved: ", error_string(strip.save_png(OUT)))
	quit()


func _graded(color: Vector3) -> Vector3:
	var chroma := color[color.max_axis_index()] - color[color.min_axis_index()]
	var meaning := smoothstep(MEANS_SOMETHING_FROM, MEANS_SOMETHING_TO, chroma)
	var light := color.dot(Vector3(0.2126, 0.7152, 0.0722))
	var wanted := Vector3.ONE * light + (color - Vector3.ONE * light) * (1.0 - DESATURATE)
	var curved := lerpf(light, light * light * (3.0 - 2.0 * light), CONTRAST)
	wanted += Vector3.ONE * (curved - light)
	wanted += SHADOWS * (1.0 - light) * smoothstep(0.0, 0.1, light) + LIGHTS * light * (1.0 - smoothstep(0.9, 1.0, light))
	return wanted.lerp(color, meaning).clampf(0.0, 1.0)
