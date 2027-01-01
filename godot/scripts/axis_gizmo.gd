class_name AxisGizmo
extends Control
## Shows which way each step key leads, from wherever the camera is. The six
## arms point the way that step goes on screen. Drawing only.

const ARM := 52.0
const LABEL_AT := 68.0
const FONT_SIZE := 16
const KEY_NAMES: Dictionary[String, String] = {
	ViewOrientation.UP_RIGHT: "W", ViewOrientation.DOWN_RIGHT: "D", ViewOrientation.DOWN_LEFT: "S",
	ViewOrientation.UP_LEFT: "A", ViewOrientation.UP: "R", ViewOrientation.DOWN: "F",
}

var _camera_basis := Basis.IDENTITY
var _frame := Basis.IDENTITY


func _init() -> void:
	custom_minimum_size = Vector2.ONE * 2.0 * (LABEL_AT + FONT_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_view(camera_basis: Basis, frame: Basis) -> void:
	if camera_basis.is_equal_approx(_camera_basis) and frame.is_equal_approx(_frame):
		return
	_camera_basis = camera_basis
	_frame = frame
	queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var font := get_theme_default_font()
	for slot in KEY_NAMES:
		var direction := ViewOrientation.direction_for(slot, _frame)
		var seen := _camera_basis.transposed() * Vector3(VaultTypes.DIRECTION_VECTOR[direction])
		var toward := Vector2(seen.x, -seen.y)
		# Arms leading away from the camera are dimmer.
		var color := Color(Palette.HIGHLIGHT, 1.0 if seen.z >= 0.0 else 0.6)
		draw_line(middle, middle + toward * ARM, color, 2.0, true)
		var text := "%s %s" % [KEY_NAMES[slot], direction]
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		var at := middle + toward.normalized() * maxf(toward.length() * LABEL_AT, FONT_SIZE)
		draw_string(font, at + Vector2(-text_size.x / 2.0, FONT_SIZE / 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
