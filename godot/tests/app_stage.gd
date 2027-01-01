class_name AppStage
extends Stage
## Base for the runners that drive the whole app. The app lives in a viewport
## of its own, which can be any size, whatever the screen is. It stretches the
## interface the way the real window does, and gets real input events.

const CANVAS := Vector2(1280, 720)
const SOUND_TAIL_MS := 100

var app: App
var view: SubViewport
## Like the "Interface size" setting, which only the real window can have.
var ui_scale := 1.0


func open_app(picture_size: Vector2i, fade: float = 0.0) -> void:
	# A player's settings and saves are not a test's to read or change.
	if LaunchOptions.data_dir() == "":
		fail("run this with -- --data-dir=<a folder for tests>")
		finish()
		return
	view = SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.gui_embed_subwindows = true
	resize_app(picture_size)
	root.add_child(view)
	app = (load("res://scenes/app.tscn") as PackedScene).instantiate()
	app.fade_seconds = fade
	app.result_delay = fade
	view.add_child(app)
	main = app.game
	await reach(AppFlow.State.MENU)


## The same rule as the project's stretch settings, canvas_items and expand.
func resize_app(picture_size: Vector2i) -> void:
	view.size = picture_size
	view.size_2d_override = Vector2i((Vector2(picture_size) / ui_scale_of(picture_size)).round())
	view.size_2d_override_stretch = true


func ui_scale_of(picture_size: Vector2i) -> float:
	return ui_scale * minf(picture_size.x / CANVAS.x, picture_size.y / CANVAS.y)


func close_app() -> void:
	view.queue_free()
	await frames(2)
	# Real time, however fast the frames go: the audio thread lets go of its sounds.
	OS.delay_msec(SOUND_TAIL_MS)
	await frames(2)


## Waits for a screen, with a limit, so that a bug can't hang the run.
func reach(state: AppFlow.State, limit: int = 1200) -> bool:
	for _i in limit:
		if app.flow.state == state and not app.is_fading():
			await frames(2)
			return true
		await process_frame
	fail("never reached %s, still at %s" % [AppFlow.State.find_key(state), AppFlow.State.find_key(app.flow.state)])
	return false


func press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		view.push_input(event)
	await process_frame


## A real click in the middle of a control.
func click(control: Control) -> void:
	var at := control.get_global_rect().get_center() * ui_scale_of(view.size)
	var move := InputEventMouseMotion.new()
	move.position = at
	view.push_input(move)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = at
		event.pressed = pressed
		view.push_input(event)
	await process_frame


func button(text: String) -> Button:
	var screen := app.screen(app.flow.state)
	for found: Button in screen.find_children("*", "Button", true, false):
		if found.is_visible_in_tree() and found.text == text:
			return found
	fail("there is no button '%s' on %s" % [text, AppFlow.State.find_key(app.flow.state)])
	return Button.new()


## The keys a player would press for this move, from the default view.
func press_move(move: VaultMove) -> void:
	match move.action:
		VaultMove.STEP:
			await press(Main.STEP_KEYS.find_key(ViewOrientation.SLOT_DIRECTION.find_key(move.direction)))
		VaultMove.INTERACT:
			await press(Main.GRAB)
		VaultMove.WAIT:
			await press(Main.WAIT)
		VaultMove.ROTATE:
			await press((KEY_1 + VaultTypes.AXIS_INDEX[move.axis] * VaultTypes.GRID_SIZE + move.layer_index) as Key)
			# Seen from the + side, the engine's clockwise looks the other way.
			await press(Main.TURN_COUNTER_CLOCKWISE if move.clockwise else Main.TURN_CLOCKWISE)


static func golden_moves(level: int, game_name: String) -> Array[VaultMove]:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN % level))
	var moves: Array[VaultMove] = []
	for game: Dictionary in golden["games"]:
		if game["name"] == game_name:
			for step: Dictionary in game["steps"]:
				if step["error"] == null:
					moves.append(VaultMove.from_dict(step["move"]))
			break
	return moves


## Where everything in the vault is and which way it lies, rounded to a tenth
## of a millimetre, with what stays with a room: its lamp, marks and faces.
static func poses_of(vault: VaultView) -> Dictionary:
	var poses := {}
	for cell in vault.rooms():
		var room := vault.rooms()[cell]
		poses[cell] = [room.origin, room.pattern, _rounded(room.transform), room.posed_looks()]
	for key in vault._connectors:
		poses["way %s" % key] = [_rounded(vault._connectors[key].transform)]
	for i in vault.people().size():
		poses["person %d" % i] = [_rounded(vault.people()[i].transform), vault.people()[i].detection]
	for item: Node3D in [vault._gold, vault._key]:
		poses[item] = [item.visible, _rounded(item.transform) if item.visible else ""]
	# The nodes differ from one app to the next, so only their order counts.
	var plain := {}
	for key: Variant in poses:
		plain[str(key) if not key is Node else "item %d" % plain.size()] = str(poses[key])
	return plain


static func _rounded(at: Transform3D) -> String:
	var numbers: Array[String] = []
	for column: Vector3 in [at.basis.x, at.basis.y, at.basis.z, at.origin]:
		for axis in 3:
			numbers.append("%.4f" % (snappedf(column[axis], 0.0001) + 0.0))
	return " ".join(numbers)


func app_picture() -> Image:
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
