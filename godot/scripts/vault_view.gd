class_name VaultView
extends Node3D
## Draws whatever state the rules produced, and plays a turn back in beats.
##
## Pure presentation. Both ends of every beat are states the rules gave, and
## the motion only fills in the frames between them.

## The beat has been drawn to its end, and `target` is about to take over.
signal beat_ended(target: VaultState)

enum Beat { ROTATE, STEP, GRAB, GUARDS, CAUGHT }

## Seconds per beat, from useTweenClock.ts. Short, because input waits.
const DURATION: Dictionary[Beat, float] = {
	Beat.ROTATE: 0.6, Beat.STEP: 0.36, Beat.GRAB: 0.5, Beat.GUARDS: 0.5, Beat.CAUGHT: 0.8,
}
## Longest step per frame, so a hiccup slows the motion instead of skipping it.
const MAX_DELTA := 0.05
## Share of a beat spent turning to face the new way before just walking.
const TURN_SHARE := 0.4
## How faint the other floors get in "my floor only".
const OTHER_FLOOR_FADE := 0.12
const GRAB_RISE := 1.6
const CAUGHT_PULSES := 2.0
const CAUGHT_GROWTH := 0.8
## Farther than this from where the next state wants it counts as a snap.
const SNAP_TOLERANCE := 0.001

## Skips the animation time but still runs every beat to its end pose.
var instant := false
var floor_only := false:
	set(value):
		floor_only = value
		_refresh_fade(false)
## 0..1 through the arrest. For tests that want to catch it midway.
var arrest_progress := 0.0
var selected_layer: Layer:
	set(value):
		selected_layer = value
		_refresh_highlight()

var _state: VaultState
## The arrest has been played. The rules leave the guard wherever they raised
## the alarm, so from here on the picture shows more than the state says.
var _arrested := false
var _legal_steps: Array[String] = []
var _doorways: Array[Array] = []
var _sight: Dictionary[String, Array] = {}

var _rooms: Dictionary[Vector3i, RoomView] = {}
var _player: FigureView
var _guards: Array[FigureView] = []
var _gold: Node3D
var _key: Node3D
var _exit := Node3D.new()
var _passages := Node3D.new()
var _marks := Node3D.new()
var _highlight := Node3D.new()


func _init() -> void:
	for part: Node3D in [_exit, _passages, _marks, _highlight]:
		add_child(part)
	_player = FigureView.new(Palette.HIGHLIGHT, Shapes.player_icon())
	add_child(_player)
	_gold = _make_item("GOLD", Palette.GOLD)
	_key = _make_item("KEY", Palette.KEY)
	_make_highlight()


func _make_item(text: String, color: Color) -> Node3D:
	var item := Node3D.new()
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 0.6, 0.7)
	box.mesh = mesh
	box.material_override = Palette.lit(color)
	box.position.y = 0.4
	item.add_child(box)
	var label := Palette.label(text, color, 128)
	label.position.y = 1.2
	item.add_child(label)
	add_child(item)
	return item


func _make_highlight() -> void:
	var material := Palette.unlit(Palette.HIGHLIGHT)
	for _cell in VaultTypes.GRID_SIZE * VaultTypes.GRID_SIZE:
		var outline := MeshInstance3D.new()
		outline.mesh = Shapes.dashed_cube()
		outline.material_override = material
		_highlight.add_child(outline)
	_highlight.visible = false


# --- showing a state ----------------------------------------------------------------

## A new game: nothing carries over from what was on screen.
func start(view: GameView) -> void:
	_arrested = false
	arrest_progress = 0.0
	_build(view.state)
	show_view(view)


func show_view(view: GameView) -> void:
	_legal_steps = view.legal_steps
	_doorways = view.open_doorways
	_sight = view.guard_sight
	_show_state(view.state)


func _build(state: VaultState) -> void:
	for old: Node in _rooms.values() + _guards:
		old.queue_free()
	_rooms.clear()
	_guards.clear()
	for key in state.rooms:
		var room_view := RoomView.new()
		add_child(room_view)
		_rooms[VaultTypes.key_to_coord(key)] = room_view
	for guard in state.guards:
		var figure := FigureView.new(Palette.STATE[guard.detection], Shapes.state_icon(guard.detection))
		add_child(figure)
		_guards.append(figure)
	for old in _exit.get_children():
		old.queue_free()
	_build_exit(state)


## Fixed to the shell, whatever the room there shows on that face.
func _build_exit(state: VaultState) -> void:
	var outward := Vector3(VaultTypes.DIRECTION_VECTOR[state.exit_face])
	var frame := MeshInstance3D.new()
	frame.mesh = Shapes.exit_frame()
	frame.material_override = Palette.unlit(Palette.HIGHLIGHT)
	frame.basis = Layout.face_basis(state.exit_face)
	_exit.add_child(frame)
	var label := Palette.label("EXIT", Palette.HIGHLIGHT, 160)
	label.position = outward * 1.2
	_exit.add_child(label)
	_exit.position = Layout.cell_to_world(state.exit_position) + outward * (Layout.ROOM_SIZE / 2.0 + Layout.EXIT_OFFSET)


func _show_state(state: VaultState) -> void:
	_state = state
	for cell in _rooms:
		var room := state.room_at(cell)
		_rooms[cell].show_room(room, cell, room.locked and not state.has_key)
	_player.transform = _player_stand(state, _arrested)
	for i in _guards.size():
		var guard := state.guards[i]
		_guards[i].transform = _guard_stand(state, i, _arrested)
		_guards[i].set_reach(1.0 if _arrested and i == catcher_index(state) else 0.0, _reach_yaw())
		_guards[i].set_look(Palette.STATE[guard.detection], Shapes.state_icon(guard.detection))
		_guards[i].set_icon_scale(1.0)
	_show_item(_gold, _gold_cell(state))
	_show_item(_key, _key_cell(state))
	_refresh_passages()
	_refresh_marks()
	_refresh_fade(false)
	_highlight.transform = Transform3D.IDENTITY


func _standing(cell: Vector3i, facing: String, side: float) -> Transform3D:
	return _stand_at(cell, Layout.yaw_of(facing), side)


func _stand_at(cell: Vector3i, yaw: float, side: float) -> Transform3D:
	var at := Layout.cell_to_world(cell) + Vector3.DOWN * Layout.FLOOR_OFFSET + Layout.ASIDE * side
	return Transform3D(Basis(Vector3.UP, yaw), at)


func _player_stand(state: VaultState, arrested: bool) -> Transform3D:
	if arrested:
		return _stand_at(state.player_position, Layout.HELD_YAW, Layout.ARREST_SIDE)
	return _standing(state.player_position, state.player_facing, _player_side(state))


func _guard_stand(state: VaultState, i: int, arrested: bool) -> Transform3D:
	if arrested and i == catcher_index(state):
		return _stand_at(state.player_position, Layout.HOLDING_YAW, -Layout.ARREST_SIDE)
	return _standing(state.guards[i].position, state.guards[i].facing, _guard_side(state, i))


## One guard makes the arrest: whoever is already in the room, otherwise the
## first who raised the alarm. -1 if nobody did.
static func catcher_index(state: VaultState) -> int:
	var first := -1
	for i in state.guards.size():
		if state.guards[i].detection != VaultTypes.ALERTED:
			continue
		if state.guards[i].position == state.player_position:
			return i
		if first < 0:
			first = i
	return first


## From the guard to the player during the hold, relative to the way the guard faces.
func _reach_yaw() -> float:
	return atan2(Layout.ASIDE.x, Layout.ASIDE.z) - Layout.HOLDING_YAW


## Screen right for the player and left for the guard, when they meet.
func _player_side(state: VaultState) -> float:
	for guard in state.guards:
		if guard.position == state.player_position:
			return 1.0
	return 0.0


func _guard_side(state: VaultState, i: int) -> float:
	return -1.0 if state.guards[i].position == state.player_position else 0.0


## Null once it has been taken.
func _gold_cell(state: VaultState) -> Variant:
	if not state.has_objective:
		for key in state.rooms:
			if state.rooms[key].room_type == VaultTypes.ROOM_OBJECTIVE:
				return VaultTypes.key_to_coord(key)
	return null


func _key_cell(state: VaultState) -> Variant:
	for key in state.rooms:
		if state.rooms[key].has_key:
			return VaultTypes.key_to_coord(key)
	return null


func _show_item(item: Node3D, cell: Variant) -> void:
	item.visible = cell != null
	item.scale = Vector3.ONE
	if cell != null:
		item.position = Layout.cell_to_world(cell) + Vector3.DOWN * Layout.FLOOR_OFFSET


func _refresh_passages() -> void:
	for old in _passages.get_children():
		old.queue_free()
	for pair in _doorways:
		var from: Vector3i = pair[0]
		var to: Vector3i = pair[1]
		var passage := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * Layout.DOORWAY
		box.size[Vector3(to - from).abs().max_axis_index()] = Layout.ROOM_GAP
		passage.mesh = box
		passage.position = (Layout.cell_to_world(from) + Layout.cell_to_world(to)) / 2.0
		var faded := _is_faded(from) and _is_faded(to)
		var color := Color(Palette.USABLE, 0.85) if _is_usable(from, to) else Color(Palette.PASSAGE, 0.3)
		if faded:
			color.a *= OTHER_FLOOR_FADE
		passage.material_override = Palette.unlit(color, Palette.ORDER_PASSAGE)
		_passages.add_child(passage)


## The rules already said which steps are legal. This only matches them up.
func _is_usable(a: Vector3i, b: Vector3i) -> bool:
	var here := _state.player_position
	if here != a and here != b:
		return false
	return VaultMatrix.direction_between(here, b if here == a else a) in _legal_steps


## The most alarmed guard who can see a room decides the colour of its mark.
func _refresh_marks() -> void:
	for old in _marks.get_children():
		old.queue_free()
	var alarm: Array[String] = [VaultTypes.UNAWARE, VaultTypes.SUSPICIOUS, VaultTypes.ALERTED]
	var watched: Dictionary[Vector3i, int] = {}
	for guard in _state.guards:
		for cell: Vector3i in _sight.get(guard.guard_id, []):
			watched[cell] = maxi(watched.get(cell, 0), alarm.find(guard.detection))
	for cell in watched:
		if _is_faded(cell):
			continue
		var mark := MeshInstance3D.new()
		var pad := BoxMesh.new()
		pad.size = Vector3(2.6, 0.04, 2.6)
		mark.mesh = pad
		mark.material_override = Palette.unlit(Color(Palette.STATE[alarm[watched[cell]]], 0.55), Palette.ORDER_MARK)
		mark.position = Layout.cell_to_world(cell) + Vector3.DOWN * (Layout.FLOOR_OFFSET - 0.04)
		_marks.add_child(mark)


func _is_faded(cell: Vector3i) -> bool:
	return floor_only and _state != null and cell.y != _state.player_position.y


## A turning layer mixes floors, so everything shows until it stops.
func _refresh_fade(turning: bool) -> void:
	for cell in _rooms:
		_rooms[cell].set_fade(OTHER_FLOOR_FADE if _is_faded(cell) and not turning else 1.0)
	_passages.visible = not turning
	_marks.visible = not turning


func toggle_floor_only() -> void:
	floor_only = not floor_only
	_refresh_passages()
	_refresh_marks()


func _refresh_highlight() -> void:
	_highlight.visible = selected_layer != null
	if selected_layer == null:
		return
	var outlines := _highlight.get_children()
	for cell in _rooms:
		if selected_layer.contains(cell):
			(outlines.pop_back() as Node3D).position = Layout.cell_to_world(cell)


# --- playing a turn -------------------------------------------------------------------

## Plays back the turn that led from the state on screen to `view`.
func play_turn(move: VaultMove, view: GameView) -> void:
	# Nothing is usable until the turn is over.
	_legal_steps = []
	match move.action:
		VaultMove.ROTATE:
			await _play_beat(Beat.ROTATE, view.after_action, view, move)
		VaultMove.STEP:
			await _play_beat(Beat.STEP, view.after_action, view)
		VaultMove.INTERACT:
			await _play_beat(Beat.GRAB, view.after_action, view)
	if _guards_moved(view.after_action, view.state):
		await _play_beat(Beat.GUARDS, view.state, view)
	if view.state.status == VaultTypes.LOST:
		_show_state(view.state)
		await _play_beat(Beat.CAUGHT, view.state, view)
	show_view(view)


func _guards_moved(before: VaultState, after: VaultState) -> bool:
	for i in after.guards.size():
		if after.guards[i].position != before.guards[i].position or after.guards[i].facing != before.guards[i].facing:
			return true
	return false


func _play_beat(beat: Beat, target: VaultState, view: GameView, move: VaultMove = null) -> void:
	if beat == Beat.ROTATE:
		_refresh_fade(true)
	var progress := 1.0 if instant else 0.0
	while progress < 1.0:
		await get_tree().process_frame
		progress = minf(1.0, progress + minf(get_process_delta_time(), MAX_DELTA) / DURATION[beat])
		_pose(beat, target, move, progress)
	if instant:
		_pose(beat, target, move, progress)
	else:
		# Let the end pose be drawn before the next state replaces it.
		await get_tree().process_frame
	if beat == Beat.CAUGHT:
		_arrested = true
	beat_ended.emit(target)
	if beat == Beat.ROTATE:
		_rekey_rooms(move)
	# Doors and sight belong to the new state, and guards never move a door.
	_doorways = view.open_doorways
	_sight = view.guard_sight
	_show_state(target)


## The nodes went along with their rooms, so they answer to new cells now.
func _rekey_rooms(move: VaultMove) -> void:
	var rekeyed: Dictionary[Vector3i, RoomView] = {}
	for cell in _rooms:
		var riding := VaultMatrix.in_layer(cell, move.axis, move.layer_index)
		rekeyed[VaultMatrix.rotate_coordinate(cell, move.axis, move.clockwise) if riding else cell] = _rooms[cell]
	_rooms = rekeyed


## Places everything `progress` (0..1) of the way from the state to `target`.
func _pose(beat: Beat, target: VaultState, move: VaultMove, progress: float) -> void:
	var swing := _swing(move, progress)
	if beat == Beat.ROTATE:
		for cell in _rooms:
			if VaultMatrix.in_layer(cell, move.axis, move.layer_index):
				_rooms[cell].transform = Transform3D(swing, swing * Layout.cell_to_world(cell))
		if selected_layer != null and selected_layer.axis == move.axis and selected_layer.index == move.layer_index:
			_highlight.basis = swing
		_swing_item(_gold, _gold_cell(_state), move, swing)
		_swing_item(_key, _key_cell(_state), move, swing)

	_pose_figure(_player, move, swing, progress,
			_state.player_position, _state.player_facing, _player_side(_state),
			target.player_position, target.player_facing, _player_side(target))
	for i in _guards.size():
		_pose_figure(_guards[i], move, swing, progress,
				_state.guards[i].position, _state.guards[i].facing, _guard_side(_state, i),
				target.guards[i].position, target.guards[i].facing, _guard_side(target, i))

	if beat == Beat.GRAB:
		_pose_grab(_gold if target.has_objective and not _state.has_objective else _key, progress)
	if beat == Beat.CAUGHT:
		_pose_caught(progress)


## The vault is centred on the origin, so every axis runs through it and no
## pivot offset is needed. Same sense as the rules: clockwise is +90 degrees.
func _swing(move: VaultMove, progress: float) -> Basis:
	if move == null:
		return Basis.IDENTITY
	var axis := Vector3(VaultTypes.DIRECTION_VECTOR["+" + move.axis])
	return Basis(axis, (PI / 2.0 if move.clockwise else -PI / 2.0) * ease_in_out(progress))


func _pose_figure(
		figure: FigureView, move: VaultMove, swing: Basis, progress: float,
		from: Vector3i, from_facing: String, from_side: float,
		to: Vector3i, to_facing: String, to_side: float) -> void:
	var riding := move != null and VaultMatrix.in_layer(from, move.axis, move.layer_index)
	var centre := Layout.cell_to_world(from)
	if riding:
		centre = swing * centre
	else:
		centre = centre.lerp(Layout.cell_to_world(to), ease_in_out(progress))
	# Riders turn at the room's pace. Walkers turn first, then just walk.
	var turned := ease_in_out(progress) if riding else minf(1.0, progress / TURN_SHARE)
	var yaw := lerp_angle(Layout.yaw_of(from_facing), Layout.yaw_of(to_facing), turned)
	# Built upright from the room's centre, so nobody ever tilts with the room.
	var at := centre + Vector3.DOWN * Layout.FLOOR_OFFSET + Layout.ASIDE * lerpf(from_side, to_side, progress)
	figure.transform = Transform3D(Basis(Vector3.UP, yaw), at)


func _swing_item(item: Node3D, cell: Variant, move: VaultMove, swing: Basis) -> void:
	if cell != null and VaultMatrix.in_layer(cell, move.axis, move.layer_index):
		item.position = swing * Layout.cell_to_world(cell) + Vector3.DOWN * Layout.FLOOR_OFFSET


## Rises and shrinks away. The scale stays above zero to keep the basis valid.
func _pose_grab(item: Node3D, progress: float) -> void:
	var cell := Layout.cell_to_world(_state.player_position)
	item.position = cell + Vector3.DOWN * Layout.FLOOR_OFFSET + Vector3.UP * GRAB_RISE * ease_in_out(progress)
	item.scale = Vector3.ONE * maxf(0.01, 1.0 - ease_in_out(progress))


## The guard walks over, turns to the player and takes hold. The outcome was
## decided before this plays. A guard who sees you has an open doorway to you,
## so the straight line goes through it.
func _pose_caught(progress: float) -> void:
	arrest_progress = progress
	var i := catcher_index(_state)
	# Walk first, then turn and reach out.
	var closing := maxf(0.0, 1.0 - (1.0 - progress) / TURN_SHARE)
	_move_between(_guards[i], _guard_stand(_state, i, false), _guard_stand(_state, i, true), progress, closing)
	_move_between(_player, _player_stand(_state, false), _player_stand(_state, true), progress, minf(1.0, progress / TURN_SHARE))
	_guards[i].set_reach(closing, _reach_yaw())
	_guards[i].set_icon_scale(1.0 + CAUGHT_GROWTH * absf(sin(progress * PI * CAUGHT_PULSES)))


func _move_between(figure: FigureView, from: Transform3D, to: Transform3D, progress: float, turned: float) -> void:
	var yaw := lerp_angle(from.basis.get_euler().y, to.basis.get_euler().y, turned)
	figure.transform = Transform3D(Basis(Vector3.UP, yaw), from.origin.lerp(to.origin, ease_in_out(progress)))


## Slow start and stop. Same curve as motion.ts.
static func ease_in_out(t: float) -> float:
	return 4.0 * t ** 3 if t < 0.5 else 1.0 - (2.0 - 2.0 * t) ** 3 / 2.0


# --- proof that nothing snaps ------------------------------------------------------------

## Compares what is posed on screen with where `target` will put everything.
## Returns "" if they agree. Meant for tests, from the beat_ended signal.
func pose_mismatch(target: VaultState) -> String:
	var seen: Dictionary[Vector3i, bool] = {}
	for room_view: RoomView in _rooms.values():
		var cell := Vector3i((room_view.position / Layout.ROOM_PITCH).round()) + Vector3i.ONE
		if room_view.position.distance_to(Layout.cell_to_world(cell)) > SNAP_TOLERANCE:
			return "a room stopped between cells at %s" % room_view.position
		seen[cell] = true
		var faces := room_view.posed_faces()
		for direction in target.room_at(cell).faces:
			if faces.get(direction) != target.room_at(cell).faces[direction]:
				return "room %s shows the wrong thing on %s" % [cell, direction]
	if seen.size() != target.rooms.size():
		return "two rooms ended in the same cell"

	if not _agrees(_player, _player_stand(target, _arrested)):
		return "the player would snap"
	for i in _guards.size():
		if not _agrees(_guards[i], _guard_stand(target, i, _arrested)):
			return "%s would snap" % target.guards[i].guard_id
	if not _item_agrees(_gold, _gold_cell(target)) or not _item_agrees(_key, _key_cell(target)):
		return "the gold or the key would snap"
	return ""


## An item that was just taken has nowhere to be.
func _item_agrees(item: Node3D, cell: Variant) -> bool:
	if cell == null:
		return true
	return item.position.distance_to(Layout.cell_to_world(cell) + Vector3.DOWN * Layout.FLOOR_OFFSET) < SNAP_TOLERANCE


func _agrees(figure: FigureView, wanted: Transform3D) -> bool:
	return figure.transform.origin.distance_to(wanted.origin) < SNAP_TOLERANCE \
			and figure.transform.basis.z.distance_to(wanted.basis.z) < SNAP_TOLERANCE


## The cell a guard's figure is standing in on screen.
func guard_cell(i: int) -> Vector3i:
	return Vector3i((_guards[i].position / Layout.ROOM_PITCH).round()) + Vector3i.ONE


func room_views() -> Array[RoomView]:
	return _rooms.values()
