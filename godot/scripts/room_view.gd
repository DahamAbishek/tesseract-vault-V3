class_name RoomView
extends Node3D
## Draws one room: six slabs, each a wall or a framed opening. The node travels
## with its room through every turn.

const ROOM_SHADER := preload("res://scripts/room.gdshader")
## Frames are more solid than walls, so doors can be read from the front too.
const DOOR_TINT_ALPHA := 1.35

static var _material: ShaderMaterial

## The room as the rules last described it.
var room: VaultRoom
var _faces: Dictionary[String, MeshInstance3D] = {}
var _lock_label: Label3D


func _init() -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = ROOM_SHADER
	for direction in VaultTypes.DIRECTIONS:
		_faces[direction] = _make_face(direction)
	_lock_label = Palette.label("LOCKED", Palette.KEY, 96)
	# In the room's very centre, so a turn can't move it relative to the room.
	add_child(_lock_label)


func _make_face(direction: String) -> MeshInstance3D:
	var face := MeshInstance3D.new()
	var outward := Vector3(VaultTypes.DIRECTION_VECTOR[direction])
	var offset := (Layout.ROOM_SIZE - Layout.PANEL_THICKNESS) / 2.0
	face.transform = Transform3D(Layout.face_basis(direction), outward * offset)
	face.material_override = _material
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	return face


## Takes over a new state: exactly in place, with every face as the rules say.
func show_room(new_room: VaultRoom, cell: Vector3i, show_lock: bool) -> void:
	room = new_room
	transform = Transform3D(Basis.IDENTITY, Layout.cell_to_world(cell))
	for direction in _faces:
		var is_door := room.faces[direction] == VaultTypes.DOOR
		_faces[direction].mesh = Shapes.door_frame() if is_door else Shapes.wall()
		var tint := Color(Palette.DOOR_FRAME, DOOR_TINT_ALPHA) if is_door else Palette.WALL
		_faces[direction].set_instance_shader_parameter("tint", tint)
	_lock_label.visible = show_lock


func set_fade(fade: float) -> void:
	for face: MeshInstance3D in _faces.values():
		face.set_instance_shader_parameter("fade", fade)


## Which face types point which way in the world right now, mid-turn included.
## Used to prove that a turn ends exactly where the next state begins.
func posed_faces() -> Dictionary[String, String]:
	var posed: Dictionary[String, String] = {}
	for face: MeshInstance3D in _faces.values():
		var outward := Vector3i((transform.basis * face.transform.basis.z).round())
		var direction: String = VaultTypes.DIRECTION_VECTOR.find_key(outward)
		posed[direction] = VaultTypes.DOOR if face.mesh == Shapes.door_frame() else VaultTypes.WALL
	return posed
