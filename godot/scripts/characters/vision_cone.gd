class_name VisionCone
extends MeshInstance3D
## The space one guard watches, as a beam from a torch. It is built from the
## cells the rules list in guard_sight and never works out sight by itself.

const SHADER := preload("res://scripts/characters/vision_cone.gdshader")
const SEGMENTS := 20
## Height of the torch above the floor.
const TORCH_HEIGHT := 1.35
const START := 0.35
const START_RADIUS := 0.12
## Radius gained per metre: narrow enough for the doorway, and it fills the
## far wall of the next room.
const SPREAD := 0.235
## The beam stops this far short of walls and floors, so they don't flicker.
const CLEARANCE := 0.05
const FADE_SECONDS := 0.18

## How solid the beam is. Louder as a guard notices more.
const STRENGTH: Dictionary[String, float] = {
	VaultTypes.UNAWARE: 0.38, VaultTypes.SUSPICIOUS: 0.55, VaultTypes.ALERTED: 0.6,
}

static var _material: ShaderMaterial
## By how many cells the beam runs through.
static var _beams: Dictionary[int, ArrayMesh] = {}

## Off while anything moves, and the beam fades out.
var wanted := true

var _shown := 0.0


func _init() -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.render_priority = Palette.ORDER_MARK
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply(0.0)


## `cells` is guard_sight for a guard standing in `from`.
func show_sight(from: Vector3i, facing: String, cells: Array, detection: String) -> void:
	var reach := 0
	var direction := facing
	for cell: Vector3i in cells:
		var steps := cell - from
		var distance := absi(steps.x) + absi(steps.y) + absi(steps.z)
		if distance > reach:
			reach = distance
			direction = VaultTypes.DIRECTION_VECTOR.find_key(steps / distance)
	visible = not cells.is_empty()
	mesh = _beam(reach + 1)
	transform = Transform3D(Basis(Vector3.UP, Layout.yaw_of(direction)), Layout.cell_to_world(from))
	set_instance_shader_parameter("beam", Color(Palette.STATE[detection], STRENGTH[detection]))


func finish_fade() -> void:
	_apply(1.0 if wanted else 0.0)


func _process(delta: float) -> void:
	var goal := 1.0 if wanted else 0.0
	if _shown != goal:
		_apply(move_toward(_shown, goal, delta / FADE_SECONDS))


func _apply(amount: float) -> void:
	_shown = amount
	set_instance_shader_parameter("shown", amount)


## The cells this beam's shape really touches, from its vertices. For tests.
func lit_cells() -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	if not visible or mesh == null:
		return cells
	for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := transform * point
		var cell := Vector3i((at / Layout.ROOM_PITCH).round()) + Vector3i.ONE
		var inside := (at - Layout.cell_to_world(cell)).abs()
		# Between two rooms it is in neither.
		if inside[inside.max_axis_index()] < Layout.ROOM_SIZE / 2.0 and cell not in cells:
			cells.append(cell)
	return cells


# --- the shape. Origin in the middle of the guard's room, beam along +z. ----------------

static func _beam(cells: int) -> ArrayMesh:
	if not _beams.has(cells):
		_beams[cells] = _build(cells)
	return _beams[cells]


static func _build(cells: int) -> ArrayMesh:
	var end := (cells - 1) * Layout.ROOM_PITCH + Layout.FLOOR_OFFSET - CLEARANCE
	# A ring at each wall it crosses, so the shape can be checked room by room.
	var rings: Array[float] = [START]
	for cell in cells:
		for wall: float in [-Layout.FLOOR_OFFSET, 0.0, Layout.FLOOR_OFFSET]:
			var at := minf(cell * Layout.ROOM_PITCH + wall, end)
			if at > rings[-1] + CLEARANCE:
				rings.append(at)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		for side in SEGMENTS:
			var corners: Array[Vector3] = [
				_edge(rings[i], side), _edge(rings[i], side + 1), _edge(rings[i + 1], side + 1), _edge(rings[i + 1], side)]
			for corner: int in [0, 1, 2, 0, 2, 3]:
				_add(tool, corners[corner], end)
	# The pool of light where it ends.
	for side in SEGMENTS:
		for point: Vector3 in [Vector3(0.0, _centre_height(), end), _edge(end, side), _edge(end, side + 1)]:
			_add(tool, point, end)
	tool.generate_normals()
	return tool.commit()


static func _add(tool: SurfaceTool, point: Vector3, end: float) -> void:
	tool.set_uv(Vector2(point.z / end, 0.0))
	tool.add_vertex(point)


static func _centre_height() -> float:
	return TORCH_HEIGHT - Layout.FLOOR_OFFSET


## A point on the beam's rim, `distance` along. Kept above the floor and below
## the ceiling.
static func _edge(distance: float, side: int) -> Vector3:
	var radius := START_RADIUS + SPREAD * (distance - START)
	var angle := TAU * side / SEGMENTS
	var limit := Layout.FLOOR_OFFSET - CLEARANCE
	return Vector3(
			clampf(cos(angle) * radius, -limit, limit),
			clampf(_centre_height() + sin(angle) * radius, -limit, limit), distance)
