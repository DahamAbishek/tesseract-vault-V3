extends Node3D
## Every kit piece side by side, for judging it without a game around it.

const SPACING := 5.2
const ROOM := Vector3(13.0, 6.5, -4.0)


func _ready() -> void:
	add_child((load("res://scenes/dev_lighting.tscn") as PackedScene).instantiate())
	var camera := Camera3D.new()
	camera.fov = Layout.CAMERA_FOV
	add_child(camera)
	camera.look_at_from_position(Vector3(13.0, 8.0, 30.0), Vector3(13.0, 2.0, 0.0))
	_stand("wall", 0, [KitMeshes.wall()])
	_stand("closed door", 1, [KitMeshes.door_frame(), KitMeshes.door_leaf()])
	_stand("open doorway", 2, [KitMeshes.door_frame()])
	_stand("connector", 3, [KitMeshes.connector()])
	_prop("gold", 4, KitMeshes.gold(), Palette.metal(Palette.GOLD))
	_prop("key", 5, KitMeshes.key(), Palette.metal(Palette.KEY))
	_stand("exit marker", 6, [KitMeshes.exit_marker()], Palette.unlit(Palette.EXIT))
	_add_room()


## Turned so the camera sees the inside, which is the side the game shows.
func _stand(title: String, column: int, meshes: Array, material: Material = null) -> void:
	for mesh: Mesh in meshes:
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.material_override = material
		piece.basis = Basis(Vector3.UP, PI + 0.35)
		piece.position.x = column * SPACING - SPACING / 2.0
		add_child(piece)
	_title(title, column)


func _prop(title: String, column: int, mesh: Mesh, material: Material) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = Vector3(column * SPACING - SPACING / 2.0, -1.0, 0.0)
	add_child(piece)
	_title(title, column)


func _title(title: String, column: int) -> void:
	var label := Palette.label(title, Palette.HIGHLIGHT, 110)
	label.position = Vector3(column * SPACING - SPACING / 2.0, -2.8, 0.0)
	add_child(label)


## One whole room with all three looks.
func _add_room() -> void:
	var view := VaultGame.start_game("level-01")
	var room_view := RoomView.new()
	add_child(room_view)
	room_view.show_room(view.state.room_at(Vector3i.ONE), Vector3i.ONE, false, [] as Array[String])
	room_view.position = ROOM
