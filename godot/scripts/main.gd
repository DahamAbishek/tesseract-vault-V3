class_name Main
extends Node3D
## Wires the keyboard, the session, the vault and the HUD together. The camera,
## light and everything in the vault are built here, so main.tscn stays tiny.
##
## Started on its own it is the whole game, which is how the tests run it. The
## app shell sets `in_app` first, starts the levels itself and owns the menus.

signal turn_finished(view: GameView)
## GameKeys.RESTART, NEXT_LEVEL or PREVIOUS_LEVEL. Only sent in the app, which
## may have to ask first and fades the picture while a level is built.
signal level_wanted(what: StringName)

const STEP_KEYS: Dictionary[Key, String] = {
	KEY_W: ViewOrientation.UP_RIGHT,
	KEY_D: ViewOrientation.DOWN_RIGHT,
	KEY_S: ViewOrientation.DOWN_LEFT,
	KEY_A: ViewOrientation.UP_LEFT,
	KEY_R: ViewOrientation.UP,
	KEY_F: ViewOrientation.DOWN,
}
const TURN_COUNTER_CLOCKWISE := KEY_Q
const TURN_CLOCKWISE := KEY_E
const WAIT := KEY_SPACE
const GRAB := KEY_G
const FLOOR_ONLY := KEY_V
const CLEAR_LAYER := KEY_ESCAPE
# Free in the web build's bindings.
const RESTART := KEY_T
const NEXT_LEVEL := KEY_N
const PREVIOUS_LEVEL := KEY_B
const DEFAULT_VIEW := KEY_C
const SIGHT_MARKS := KEY_M
## Debug: the next quality tier. F1 to F10 switch single effects.
const NEXT_TIER := KEY_F11
const NEXT_CORNER := KEY_RIGHT
const PREVIOUS_CORNER := KEY_LEFT

const LIGHTING := preload("res://scenes/lighting/vault_lighting.tscn")

var session := GameSession.new()
var vault_view := VaultView.new()
var camera := Camera3D.new()
var orbit := OrbitRig.new()
var lighting: LightingRig
var quality: QualityManager
## Set before this enters the tree.
var in_app := false
## Off while a menu is open.
var listening := true
## Whether F1 to F11 switch effects.
var dev_keys := true
## Multiples of the normal speed.
var orbit_speed := 1.0
var zoom_speed := 1.0
## A turn is still playing. Input is ignored until it has finished.
var busy := false

var _hud := Hud.new()


func _ready() -> void:
	GameKeys.add_to_input_map()
	_hud.standalone = not in_app
	_hud.lens_changed.connect(func(fov: float) -> void: camera.fov = fov)
	_add_camera_and_light()
	add_child(vault_view)
	add_child(_hud)
	session.game_started.connect(_on_game_started)
	session.game_resumed.connect(_on_game_resumed)
	session.turn_played.connect(_on_turn_played)
	session.move_rejected.connect(func(message: String) -> void: _hud.add_events([message]))
	if not in_app:
		session.start_level(0)


func _add_camera_and_light() -> void:
	camera.fov = Layout.CAMERA_FOV
	add_child(camera)
	_apply_orbit()

	lighting = LIGHTING.instantiate()
	add_child(lighting)
	lighting.attach(vault_view)
	quality = QualityManager.new(lighting)
	quality.set_tier(QualityManager.asked_for())


func _process(delta: float) -> void:
	if not orbit.is_settled():
		orbit.step(delta)
		_apply_orbit()


func _apply_orbit() -> void:
	camera.transform = orbit.camera_transform()
	_hud.show_view(camera.basis, orbit.control_frame())


# --- input ------------------------------------------------------------------------------

## Looking around costs nothing, so it works during a turn too.
func _unhandled_input(event: InputEvent) -> void:
	if not listening:
		return
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		# The vault follows the hand: dragging right turns it right.
		var speed := Layout.ORBIT_DRAG_SPEED * orbit_speed
		orbit.orbit(-motion.relative.x * speed, motion.relative.y * speed)
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			orbit.zoom(zoom_speed)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			orbit.zoom(-zoom_speed)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	# Holding a key must not burn several turns.
	if not listening or busy or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	if (dev_keys and _handle_debug_key(key.physical_keycode)) or _handle_action(_action_of(key)):
		get_viewport().set_input_as_handled()


## Switches one effect off or on, to compare. In the order of LookPreset.EFFECTS.
func _handle_debug_key(code: Key) -> bool:
	var number := code - KEY_F1
	var effects := LookPreset.EFFECTS.keys()
	if code == NEXT_TIER:
		quality.next_tier()
		_hud.add_events(["Quality: %s" % quality.tier])
	elif number >= 0 and number < effects.size():
		var is_on := quality.toggle_effect(effects[number])
		_hud.add_events(["%s: %s" % [effects[number], "on" if is_on else "off"]])
	else:
		return false
	return true


## On its own there is no pause, and Escape keeps its first meaning.
func _action_of(key: InputEventKey) -> StringName:
	if not in_app and key.physical_keycode == CLEAR_LAYER:
		return GameKeys.LAYER_NONE
	return GameKeys.action_of(key)


func _handle_action(action: StringName) -> bool:
	match action:
		GameKeys.RESTART, GameKeys.NEXT_LEVEL, GameKeys.PREVIOUS_LEVEL:
			_change_level(action)
		GameKeys.FLOOR_ONLY:
			vault_view.toggle_floor_only()
			if vault_view.floor_only:
				orbit.snap_to_corner()
		GameKeys.SIGHT_MARKS:
			vault_view.show_marks = not vault_view.show_marks
		GameKeys.DEFAULT_VIEW:
			orbit.snap_home()
		GameKeys.NEXT_CORNER:
			orbit.snap_to_corner(1)
		GameKeys.PREVIOUS_CORNER:
			orbit.snap_to_corner(-1)
		GameKeys.LAYER_NONE:
			_select_layer(null)
		_:
			return _handle_move(action)
	return true


func _change_level(what: StringName) -> void:
	if in_app:
		level_wanted.emit(what)
	elif what == GameKeys.RESTART:
		session.restart()
	else:
		session.start_level(session.level_number + (1 if what == GameKeys.NEXT_LEVEL else -1))


func _handle_move(action: StringName) -> bool:
	if session.view.state.status != VaultTypes.IN_PROGRESS:
		return false
	if action.begins_with(GameKeys.LAYER):
		_select_layer(Layer.from_number(int(action.trim_prefix(GameKeys.LAYER))))
	elif action.begins_with(GameKeys.STEP):
		session.play(VaultMove.step(ViewOrientation.direction_for(action.trim_prefix(GameKeys.STEP), orbit.control_frame())))
	elif action == GameKeys.WAIT:
		session.play(VaultMove.wait())
	elif action == GameKeys.GRAB:
		session.play(VaultMove.interact())
	elif action == GameKeys.TURN_CLOCKWISE or action == GameKeys.TURN_COUNTER_CLOCKWISE:
		_turn_selected_layer(action == GameKeys.TURN_CLOCKWISE)
	else:
		return false
	return true


func _turn_selected_layer(looks_clockwise: bool) -> void:
	if vault_view.selected_layer == null:
		# Refused before it became a move, but it looks and sounds the same.
		session.move_rejected.emit("Pick a layer (keys 1-9) first.")
		return
	session.play(ViewOrientation.rotate_move_for(vault_view.selected_layer, looks_clockwise, ViewOrientation.aligned_camera(orbit.control_frame())))


func _select_layer(layer: Layer) -> void:
	vault_view.selected_layer = layer
	_hud.show_layer(layer)


# --- the session's announcements ------------------------------------------------------------

func _on_game_started(view: GameView) -> void:
	_select_layer(null)
	vault_view.start(view)
	_hud.clear_log()
	_refresh_hud()


## Runs every turn to its end pose at once, and so ends up exactly where playing
## it did: which way each room lies, and which lamp and marks it brought along,
## are not in the position itself.
func _on_game_resumed(views: Array[GameView], moves: Array[VaultMove]) -> void:
	_select_layer(null)
	_hud.clear_log()
	vault_view.start(views[0])
	vault_view.instant = true
	for i in moves.size():
		vault_view.play_turn(moves[i], views[i + 1])
		_hud.add_events(views[i + 1].events)
	vault_view.instant = false
	_refresh_hud()


## Ends the turn that is playing at once. For leaving a level in the middle of it.
func finish_turn() -> void:
	var was_instant := vault_view.instant
	vault_view.instant = true
	while busy:
		await get_tree().process_frame
	vault_view.instant = was_instant


## The camera where the orbit says it is now. For a jump, which has no glide.
func show_orbit() -> void:
	_apply_orbit()


func show_hud(shown: bool) -> void:
	_hud.visible = shown


func _on_turn_played(_before: VaultState, move: VaultMove, view: GameView) -> void:
	busy = true
	await vault_view.play_turn(move, view)
	_hud.add_events(view.events)
	_refresh_hud()
	busy = false
	turn_finished.emit(view)


func _refresh_hud() -> void:
	_hud.show_game(session.view.state, session.level_number, session.level_name())
