class_name DisplayControl
extends RefCounted
## Turns the display settings into a real window. The sums are static and pure,
## so they can be tested for screens this machine doesn't have.

const SMALLEST := Vector2i(1280, 720)
const MODES: Dictionary[String, Window.Mode] = {
	AppSettings.WINDOWED: Window.MODE_WINDOWED,
	# Godot's plain fullscreen is a borderless window as large as the screen.
	AppSettings.BORDERLESS: Window.MODE_FULLSCREEN,
	AppSettings.EXCLUSIVE: Window.MODE_EXCLUSIVE_FULLSCREEN,
}

var _window: Window


func _init(window: Window) -> void:
	_window = window


func apply(settings: AppSettings) -> void:
	_apply_window(settings)
	_window.content_scale_factor = settings.ui_scale
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = settings.frame_cap


func _apply_window(settings: AppSettings) -> void:
	var mode := MODES[settings.window_mode]
	var room := usable_area(_window)
	_window.min_size = SMALLEST.min(room.size)
	if _window.mode != mode:
		_window.mode = mode
	if mode != Window.MODE_WINDOWED:
		return
	var size := window_size_for(settings.window_size, room.size)
	if _window.size != size:
		_window.size = size
		_window.position = centred(size, room)


## What is left of the screen for a window's contents, in pixels.
static func usable_area(window: Window) -> Rect2i:
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	var frame := window.get_size_with_decorations() - window.size
	# Fullscreen windows have no frame to measure.
	if window.mode != Window.MODE_WINDOWED or frame.x < 0 or frame.y < 0:
		frame = Vector2i.ZERO
	return Rect2i(area.position + Vector2i(0, frame.y), area.size - frame)


static func sizes_that_fit(room: Vector2i) -> Array[Vector2i]:
	var fitting: Array[Vector2i] = []
	for size: Vector2i in AppSettings.choices("window_size"):
		if size != Vector2i.ZERO and size.x <= room.x and size.y <= room.y:
			fitting.append(size)
	return fitting


## The wanted size if it fits, or else the largest 16:9 one that does.
static func window_size_for(wanted: Vector2i, room: Vector2i) -> Vector2i:
	var fitting := sizes_that_fit(room)
	if wanted in fitting:
		return wanted
	return SMALLEST.min(room) if fitting.is_empty() else fitting[-1]


static func centred(size: Vector2i, room: Rect2i) -> Vector2i:
	return room.position + (room.size - size) / 2
