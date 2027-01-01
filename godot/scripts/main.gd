class_name Main
extends Node3D
## Wires the keyboard, the session, the vault and the HUD together. The camera,
## light and everything in the vault are built here, so main.tscn stays tiny.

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
## A turn is still playing. Input is ignored until it has finished.
var busy := false

var _hud := Hud.new()


func _ready() -> void:
	_add_camera_and_light()
	add_child(vault_view)
	add_child(_hud)
	session.game_started.connect(_on_game_started)
	session.turn_played.connect(_on_turn_played)
	session.move_rejected.connect(func(message: String) -> void: _hud.add_events([message]))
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
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		# The vault follows the hand: dragging right turns it right.
		orbit.orbit(-motion.relative.x * Layout.ORBIT_DRAG_SPEED, motion.relative.y * Layout.ORBIT_DRAG_SPEED)
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			orbit.zoom(1.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			orbit.zoom(-1.0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	# Holding a key must not burn several turns.
	if busy or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	if _handle_debug_key(key.physical_keycode) or _handle_key(key.physical_keycode):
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


## Physical key positions, so WASD works on any keyboard layout.
func _handle_key(code: Key) -> bool:
	match code:
		RESTART:
			session.restart()
		NEXT_LEVEL:
			session.start_level(session.level_number + 1)
		PREVIOUS_LEVEL:
			session.start_level(session.level_number - 1)
		FLOOR_ONLY:
			vault_view.toggle_floor_only()
			if vault_view.floor_only:
				orbit.snap_to_corner()
		SIGHT_MARKS:
			vault_view.show_marks = not vault_view.show_marks
		DEFAULT_VIEW:
			orbit.snap_home()
		NEXT_CORNER:
			orbit.snap_to_corner(1)
		PREVIOUS_CORNER:
			orbit.snap_to_corner(-1)
		CLEAR_LAYER:
			_select_layer(null)
		_:
			return _handle_move_key(code)
	return true


func _handle_move_key(code: Key) -> bool:
	if session.view.state.status != VaultTypes.IN_PROGRESS:
		return false
	var number := _layer_number(code)
	if number > 0:
		_select_layer(Layer.from_number(number))
	elif STEP_KEYS.has(code):
		session.play(VaultMove.step(ViewOrientation.direction_for(STEP_KEYS[code], orbit.control_frame())))
	elif code == WAIT:
		session.play(VaultMove.wait())
	elif code == GRAB:
		session.play(VaultMove.interact())
	elif code == TURN_CLOCKWISE or code == TURN_COUNTER_CLOCKWISE:
		_turn_selected_layer(code == TURN_CLOCKWISE)
	else:
		return false
	return true


## 1..9 from the top row or the number pad, 0 for any other key.
func _layer_number(code: Key) -> int:
	if code >= KEY_1 and code <= KEY_9:
		return code - KEY_0
	if code >= KEY_KP_1 and code <= KEY_KP_9:
		return code - KEY_KP_0
	return 0


func _turn_selected_layer(looks_clockwise: bool) -> void:
	if vault_view.selected_layer == null:
		_hud.add_events(["Pick a layer (keys 1-9) first."])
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


func _on_turn_played(_before: VaultState, move: VaultMove, view: GameView) -> void:
	busy = true
	await vault_view.play_turn(move, view)
	_hud.add_events(view.events)
	_refresh_hud()
	busy = false


func _refresh_hud() -> void:
	_hud.show_game(session.view.state, session.level_number, session.level_name())
