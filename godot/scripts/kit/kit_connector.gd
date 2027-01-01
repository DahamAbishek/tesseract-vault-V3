class_name KitConnector
extends KitPiece
## The way from one room to the next. It owns how far its doorway is open: as
## it fades out, the door leaves at both ends close.

## Where it belongs when nothing is turning.
var home := Transform3D.IDENTITY
## 0 is shut and invisible, 1 is open.
var open := 1.0
## Fainter while the view is limited to another floor.
var fade := 1.0:
	set(value):
		fade = value
		set_open(open)

## The two [RoomView, face] it joins.
var _ends: Array[Array] = []


func _init() -> void:
	super()
	mesh = KitMeshes.connector()


func join(a: RoomView, b: RoomView, direction: String) -> void:
	_ends = [[a, a.face_toward(direction)], [b, b.face_toward(VaultTypes.OPPOSITE[direction])]]


func place(at: Transform3D) -> void:
	home = at
	# Only ever as far away as another connector, so their own place is enough.
	var cell := (at.origin / Layout.ROOM_PITCH * 2.0).round() + Vector3.ONE * 2.0
	set_order(int(cell.x + 5.0 * (cell.y + 5.0 * cell.z)))
	transform = at


func set_open(amount: float) -> void:
	open = amount
	visible = open > 0.0
	set_instance_shader_parameter("fade", open * fade)
	for end in _ends:
		(end[0] as RoomView).set_leaf(end[1], 1.0 - open)


func set_usable(usable: bool) -> void:
	set_instance_shader_parameter("glow", 0.4 if usable else 0.0)
