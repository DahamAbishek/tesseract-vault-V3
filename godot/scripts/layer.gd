class_name Layer
extends RefCounted
## One of the 9 turnable layers, numbered as on the keyboard: 1-3 are x,
## 4-6 are y from bottom to top, 7-9 are z.

var axis: String
var index: int
var number: int


static func from_number(key_number: int) -> Layer:
	var layer := Layer.new()
	layer.number = key_number
	@warning_ignore("integer_division")
	layer.axis = VaultTypes.AXES[(key_number - 1) / VaultTypes.GRID_SIZE]
	layer.index = (key_number - 1) % VaultTypes.GRID_SIZE
	return layer


func contains(cell: Vector3i) -> bool:
	return VaultMatrix.in_layer(cell, axis, index)
