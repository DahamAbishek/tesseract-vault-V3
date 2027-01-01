class_name KitPiece
extends Node3D
## One kit mesh on screen, with a node for each of its surfaces.
##
## See-through things are drawn far to near, by the distance of their centres.
## Surfaces of one mesh share a centre, and at the diagonal views so do many
## pieces, and then the engine draws them in any order. So each surface is its
## own node with its own tiny head start, and the order is always the same.

## Head start of one place in the order, in metres: all of them together are
## much less than any real difference in distance.
const ORDER_STEP := 0.0002
## Most surfaces any kit mesh has.
const PLACES := 4

static var _split: Dictionary[Mesh, Array] = {}

var mesh: Mesh:
	set(value):
		if value != mesh:
			mesh = value
			_rebuild()

var _order := 0
var _layers := 1
var _parameters: Dictionary[StringName, Variant] = {}
var _surfaces: Array[MeshInstance3D] = []


## `order` is the piece's place among all others; higher is drawn on top.
func _init(order: int = 0, layers: int = 1) -> void:
	_order = order
	_layers = layers


func set_order(order: int) -> void:
	_order = order
	for i in _surfaces.size():
		_surfaces[i].sorting_offset = (_order * PLACES + i) * ORDER_STEP


func set_instance_shader_parameter(parameter: StringName, value: Variant) -> void:
	_parameters[parameter] = value
	for surface in _surfaces:
		surface.set_instance_shader_parameter(parameter, value)


func _rebuild() -> void:
	for old in _surfaces:
		old.queue_free()
	_surfaces.clear()
	for part: Mesh in _parts_of(mesh):
		var surface := MeshInstance3D.new()
		surface.mesh = part
		# See-through walls must not darken the rooms behind them.
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.layers = _layers
		for parameter in _parameters:
			surface.set_instance_shader_parameter(parameter, _parameters[parameter])
		add_child(surface)
		_surfaces.append(surface)
	set_order(_order)


## The mesh's surfaces as meshes of their own. Made once and shared.
static func _parts_of(whole: Mesh) -> Array:
	if not _split.has(whole):
		var parts: Array[Mesh] = []
		for i in whole.get_surface_count():
			var part := ArrayMesh.new()
			part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole.surface_get_arrays(i))
			part.surface_set_material(0, whole.surface_get_material(i))
			parts.append(part)
		_split[whole] = parts
	return _split[whole]
