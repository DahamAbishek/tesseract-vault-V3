class_name Stage
extends TestRunner
## Base for the runners that need the real game on screen: sets a scene up,
## waits in frames (never in seconds), and reads pictures back.
##
## Run them with --fixed-fps 60, so that a frame is always the same step in time.

const SIZE := Vector2i(1920, 1080)
## Enough for every fade, cue and camera move to end.
const SETTLE_FRAMES := 90
const DEFAULT_YAW := 45.0
const DEFAULT_PITCH := 35.264
const GOLDEN := "res://tests/golden/level-%02d.json"

var main: Main
var _done := false


func still_running() -> bool:
	return not _done


func finish() -> void:
	_done = true


func open_game() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	root.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(2)


func frames(count: int) -> void:
	for _i in count:
		await process_frame


func until_idle() -> void:
	while main.busy:
		await process_frame


## Zero distance means the default one.
func look(yaw: float, pitch: float, distance: float = 0.0) -> void:
	main.orbit.snap_to(deg_to_rad(yaw), deg_to_rad(pitch), distance if distance > 0.0 else Layout.ORBIT_DISTANCE)
	main.orbit.finish()
	main._apply_orbit()


func look_default() -> void:
	look(DEFAULT_YAW, DEFAULT_PITCH)


## The picture on screen once the current frame has been drawn.
func picture() -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


## Plays a golden game until a guard reaches `detection`, or to its end if that is empty.
func play_golden(level: int, game_name: String, detection: String = "") -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN % level))
	main.session.start_level(level - 1)
	for game: Dictionary in golden["games"]:
		if game["name"] != game_name:
			continue
		for step: Dictionary in game["steps"]:
			main.session.play(VaultMove.from_dict(step["move"]))
			await until_idle()
			if detection != "" and main.session.view.state.guards.any(
					func(guard: VaultGuard) -> bool: return guard.detection == detection):
				return


## Mean difference per channel, 0..255, and the share of pixels off by more than `limit`.
static func compare(a: Image, b: Image, limit: int = 1) -> Dictionary[String, float]:
	var left := a.get_data()
	var right := b.get_data()
	if left.size() != right.size():
		return {"mean": 255.0, "share": 1.0, "worst": 255.0}
	# Most bytes of two equal pictures match, and this check is instant.
	if left == right:
		return {"mean": 0.0, "share": 0.0, "worst": 0.0}
	var total := 0
	var off := 0
	var worst := 0
	for i in range(0, left.size(), 3):
		var most := 0
		for channel in 3:
			var difference := absi(left[i + channel] - right[i + channel])
			total += difference
			most = maxi(most, difference)
		if most > limit:
			off += 1
		worst = maxi(worst, most)
	return {"mean": float(total) / left.size(), "share": off * 3.0 / left.size(), "worst": float(worst)}


## Where a world point lands in a picture, in pixels. The camera answers in
## canvas units, which the window's stretch mode scales up.
func on_picture(camera: Camera3D, point: Vector3) -> Vector2:
	return camera.unproject_position(point) * float(SIZE.x) / root.get_visible_rect().size.x
