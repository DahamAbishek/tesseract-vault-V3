class_name VaultRoom
extends RefCounted
## One room-cell. Port of models.Room. Treat as immutable: change a copy.

var room_type: String
## Direction -> "wall" or "door". The KEY ORDER is part of the rules: it
## decides which way guards walk (see VaultMatrix.connections).
var faces: Dictionary[String, String]
## The player can't enter without the key. Guards carry their own.
var locked: bool
## The key is lying here. It moves when the room does.
var has_key: bool


static func from_dict(data: Dictionary) -> VaultRoom:
	var room := VaultRoom.new()
	room.room_type = data["room_type"]
	var typed_faces: Dictionary[String, String] = {}
	for direction: String in data["faces"]:
		typed_faces[direction] = data["faces"][direction]
	room.faces = typed_faces
	room.faces.make_read_only()
	room.locked = data["locked"]
	room.has_key = data["has_key"]
	return room


func copy() -> VaultRoom:
	var room := VaultRoom.new()
	room.room_type = room_type
	room.faces = faces
	room.locked = locked
	room.has_key = has_key
	return room


func with_faces(new_faces: Dictionary[String, String]) -> VaultRoom:
	var room := copy()
	room.faces = new_faces
	# Godot can't freeze an object, but it can freeze a dictionary.
	room.faces.make_read_only()
	return room


func without_key() -> VaultRoom:
	var room := copy()
	room.has_key = false
	return room


func to_dict() -> Dictionary:
	return {"room_type": room_type, "faces": faces, "locked": locked, "has_key": has_key}
