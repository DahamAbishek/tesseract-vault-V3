class_name RoomView
extends Node3D
## Draws one room from the kit. The node travels with its room through every
## turn and KEEPS the orientation it ends up in, so no texture ever jumps.

## The three things a face can look like (never guessed from the type alone).
enum Look { WALL, CLOSED, OPEN }

## The room as the rules last described it.
var room: VaultRoom
## Where it belongs when nothing is turning.
var home := Transform3D.IDENTITY

# Keyed by the direction a face had when the node was made.
var _faces: Dictionary[String, MeshInstance3D] = {}
var _leaves: Dictionary[String, MeshInstance3D] = {}
## How far each door leaf is closed, 0..1.
var _leaf_amounts: Dictionary[String, float] = {}
var _fade := 1.0
## Which painted marks this room wears. It keeps them wherever it is turned to.
var pattern := 0
var _lock_label: Label3D


func _init(with_pattern: int = 0) -> void:
	pattern = with_pattern
	for face in VaultTypes.DIRECTIONS:
		var outward := Vector3(VaultTypes.DIRECTION_VECTOR[face])
		var at := Transform3D(Layout.face_basis(face), outward * (Layout.ROOM_SIZE - Layout.PANEL_THICKNESS) / 2.0)
		_faces[face] = _add_piece(at)
		_faces[face].set_instance_shader_parameter("mark_tint", Palette.ROOM_MARK[pattern])
		_leaves[face] = _add_piece(at)
		_leaves[face].mesh = KitMeshes.door_leaf()
		set_leaf(face, 0.0)
	_lock_label = Palette.label("LOCKED", Palette.KEY, 96)
	# In the room's very centre, so a turn can't move it relative to the room.
	add_child(_lock_label)


func _add_piece(at: Transform3D) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.transform = at
	# See-through walls must not darken the rooms behind them.
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


## Takes over a new state: exactly in place, with every face as the rules say.
## `open_directions` are this room's entries in the rules' open_doorways.
func show_room(new_room: VaultRoom, cell: Vector3i, show_lock: bool, open_directions: Array[String]) -> void:
	room = new_room
	home = Transform3D(OrbitRig.nearest_cube_rotation(basis), Layout.cell_to_world(cell))
	transform = home
	for face in _faces:
		var direction := _direction_of(face)
		var is_door := room.faces[direction] == VaultTypes.DOOR
		_faces[face].mesh = KitMeshes.door_frame(pattern) if is_door else KitMeshes.wall(pattern)
		if not is_door:
			set_leaf(face, 0.0)
		elif direction not in open_directions:
			set_leaf(face, 1.0)
		# An open doorway's leaf belongs to its connector.
	_lock_label.visible = show_lock


## 0 is out of the way, 1 is shut.
func set_leaf(face: String, amount: float) -> void:
	_leaf_amounts[face] = amount
	_leaves[face].visible = amount > 0.0
	_leaves[face].set_instance_shader_parameter("fade", amount * _fade)


func set_fade(fade: float) -> void:
	_fade = fade
	for face in _faces:
		_faces[face].set_instance_shader_parameter("fade", fade)
		set_leaf(face, _leaf_amounts[face])


## Which of the node's own faces points `direction` in the world right now.
func face_toward(direction: String) -> String:
	for face in _faces:
		if _direction_of(face) == direction:
			return face
	return ""


func _direction_of(face: String) -> String:
	var outward := basis * Vector3(VaultTypes.DIRECTION_VECTOR[face])
	return VaultTypes.DIRECTION_VECTOR.find_key(Vector3i(outward.round()))


## Which face types point which way in the world right now, mid-turn included.
## Used to prove that a turn ends exactly where the next state begins.
func posed_faces() -> Dictionary[String, String]:
	var posed: Dictionary[String, String] = {}
	for face in _faces:
		posed[_direction_of(face)] = VaultTypes.WALL if _faces[face].mesh == KitMeshes.wall(pattern) else VaultTypes.DOOR
	return posed


## What each face looks like on screen, read back from the nodes. For tests.
func posed_looks() -> Dictionary[String, Look]:
	var posed: Dictionary[String, Look] = {}
	for face in _faces:
		var look := Look.OPEN
		if _faces[face].mesh == KitMeshes.wall(pattern):
			look = Look.WALL
		elif _leaves[face].visible:
			look = Look.CLOSED
		posed[_direction_of(face)] = look
	return posed
