extends SceneTree
## Draws the game's icon, resources/icon.png: a vault of three floors whose top
## floor is turning.
##
##   godot --headless --path godot -s res://tools/make_icon.gd

const PATH := "res://resources/icon.png"
const SIZE := 256
## Each pixel is the mean of this many squared samples.
const SAMPLES := 4
const TURN_DEGREES := 32.0
const HALF := 0.62
const FLOOR_HEIGHT := 0.36
const GAP := 0.09
const CORNER := 44.0
const BACKGROUND := Color("#12161c")
## Bottom to top, as the lamps of each floor.
const FLOORS: Array[Color] = [Color("#ffb67c"), Color("#f4e8d2"), Color("#b6d0f0")]
const LEFT_SHADE := 0.62
const RIGHT_SHADE := 0.36
const PIXELS_PER_UNIT := 98.0
const CENTRE := Vector2(128.0, 122.0)

## [polygon in pixels, colour], back to front.
var _shapes: Array[Array] = []


func _init() -> void:
	for i in FLOORS.size():
		_add_floor(i, deg_to_rad(TURN_DEGREES) if i == FLOORS.size() - 1 else 0.0)
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			image.set_pixel(x, y, _pixel(x, y))
	quit(image.save_png(PATH))


func _add_floor(number: int, turn: float) -> void:
	var low := (number - 1.5) * (FLOOR_HEIGHT + GAP)
	var corners: Array[Vector3] = []
	for i in 4:
		var angle := turn + PI / 4.0 + i * PI / 2.0
		corners.append(Vector3(cos(angle), 0.0, sin(angle)) * HALF * sqrt(2.0))
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var outward := (a + b).normalized()
		# The viewer stands at (1, 1, 1).
		if outward.dot(Vector3(1, 0, 1)) <= 0.0:
			continue
		var is_left := outward.dot(Vector3(-1, 0, 1)) > 0.0
		var up := Vector3.UP * FLOOR_HEIGHT
		_shapes.append([_flat([a + Vector3.UP * low, b + Vector3.UP * low, b + Vector3.UP * low + up, a + Vector3.UP * low + up]),
				FLOORS[number].darkened(1.0 - (LEFT_SHADE if is_left else RIGHT_SHADE))])
	var top: Array[Vector3] = []
	for corner in corners:
		top.append(corner + Vector3.UP * (low + FLOOR_HEIGHT))
	_shapes.append([_flat(top), FLOORS[number]])


## Isometric: seen from (1, 1, 1).
static func _flat(points: Array[Vector3]) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for p in points:
		flat.append(CENTRE + PIXELS_PER_UNIT * Vector2((p.x - p.z) * sqrt(0.5), (p.x + p.z) * sqrt(1.0 / 6.0) - p.y * sqrt(2.0 / 3.0)))
	return flat


func _pixel(x: int, y: int) -> Color:
	var total := Color(0, 0, 0, 0)
	for i in SAMPLES * SAMPLES:
		@warning_ignore("integer_division")
		var at := Vector2(x + (i % SAMPLES + 0.5) / SAMPLES, y + (i / SAMPLES + 0.5) / SAMPLES)
		var color := _color_at(at)
		total += Color(color.r * color.a, color.g * color.a, color.b * color.a, color.a)
	if total.a == 0.0:
		return Color(0, 0, 0, 0)
	return Color(total.r / total.a, total.g / total.a, total.b / total.a, total.a / (SAMPLES * SAMPLES))


func _color_at(at: Vector2) -> Color:
	var inner := Vector2(clampf(at.x, CORNER, SIZE - CORNER), clampf(at.y, CORNER, SIZE - CORNER))
	if at.distance_to(inner) > CORNER:
		return Color(0, 0, 0, 0)
	for i in range(_shapes.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(at, _shapes[i][0]):
			return _shapes[i][1]
	return BACKGROUND
