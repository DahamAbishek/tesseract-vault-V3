class_name Shapes
extends RefCounted
## Builds the graybox meshes in code. Each is made once and shared.

const RING_SEGMENTS := 24
const DASHES_PER_EDGE := 5
## Share of each dash's slot that is drawn.
const DASH_FILL := 0.55
const LINE_WIDTH := 0.07

static var _cache: Dictionary[String, Mesh] = {}


static func _shared(key: String, build: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = build.call()
	return _cache[key]


# --- room faces. They lie in the XY plane, with +z pointing out of the room. ---------

static func wall() -> Mesh:
	return _shared("wall", func() -> Mesh: return _boxes(
			[[Vector3.ZERO, Vector3(Layout.ROOM_SIZE, Layout.ROOM_SIZE, Layout.PANEL_THICKNESS)]]))


## Four bars around a square opening.
static func door_frame() -> Mesh:
	return _shared("door", func() -> Mesh: return _frame(Layout.ROOM_SIZE, Layout.DOORWAY, Layout.PANEL_THICKNESS))


static func exit_frame() -> Mesh:
	return _shared("exit", func() -> Mesh: return _frame(
			Layout.ROOM_SIZE, Layout.ROOM_SIZE - 4.0 * LINE_WIDTH, LINE_WIDTH))


static func _frame(outer: float, inner: float, depth: float) -> Mesh:
	var bar := (outer - inner) / 2.0
	var middle := (outer + inner) / 4.0
	return _boxes([
		[Vector3(0, middle, 0), Vector3(outer, bar, depth)],
		[Vector3(0, -middle, 0), Vector3(outer, bar, depth)],
		[Vector3(middle, 0, 0), Vector3(bar, inner, depth)],
		[Vector3(-middle, 0, 0), Vector3(bar, inner, depth)],
	])


## `boxes` holds [centre, size] pairs.
static func _boxes(boxes: Array) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for box: Array in boxes:
		var mesh := BoxMesh.new()
		mesh.size = box[1]
		tool.append_from(mesh, 0, Transform3D(Basis.IDENTITY, box[0]))
	return tool.commit()


# --- the "about to turn" outline -----------------------------------------------------

## The 12 edges of a room as dashes: told apart by line style, not just colour.
static func dashed_cube() -> Mesh:
	return _shared("dashes", _build_dashed_cube)


static func _build_dashed_cube() -> Mesh:
	var half := Layout.ROOM_SIZE / 2.0 + Layout.OUTLINE_MARGIN
	var slot := 2.0 * half / DASHES_PER_EDGE
	var boxes: Array = []
	for axis in 3:
		for side_a: float in [-half, half]:
			for side_b: float in [-half, half]:
				for dash in DASHES_PER_EDGE:
					var centre := Vector3.ZERO
					centre[axis] = -half + (dash + 0.5) * slot
					centre[(axis + 1) % 3] = side_a
					centre[(axis + 2) % 3] = side_b
					var size := Vector3.ONE * LINE_WIDTH
					size[axis] = slot * DASH_FILL
					boxes.append([centre, size])
	return _boxes(boxes)


# --- icons. Flat in the XY plane; the material turns them to the camera. --------------

## One distinct shape per state, so a state never depends on colour alone.
static func state_icon(detection: String) -> Mesh:
	match detection:
		VaultTypes.SUSPICIOUS:
			return _shared("triangle", func() -> Mesh: return _polygon(3, 0.55, PI / 2.0))
		VaultTypes.ALERTED:
			return _shared("exclamation", _build_exclamation)
	return _shared("ring", _build_ring)


## Points down at the player.
static func player_icon() -> Mesh:
	return _shared("pointer", func() -> Mesh: return _polygon(3, 0.45, -PI / 2.0))


static func _polygon(corners: int, radius: float, first_angle: float) -> Mesh:
	var points := PackedVector3Array()
	for i in corners:
		for angle: float in [first_angle + TAU * i / corners, first_angle + TAU * (i + 1) / corners]:
			points.append(Vector3(cos(angle), sin(angle), 0.0) * radius)
		points.append(Vector3.ZERO)
	return _triangles(points)


static func _build_ring() -> Mesh:
	var points := PackedVector3Array()
	for i in RING_SEGMENTS:
		var a := Vector3(cos(TAU * i / RING_SEGMENTS), sin(TAU * i / RING_SEGMENTS), 0.0)
		var b := Vector3(cos(TAU * (i + 1) / RING_SEGMENTS), sin(TAU * (i + 1) / RING_SEGMENTS), 0.0)
		points.append_array([a * 0.42, b * 0.42, b * 0.26, a * 0.42, b * 0.26, a * 0.26])
	return _triangles(points)


static func _build_exclamation() -> Mesh:
	return _boxes([
		[Vector3(0, 0.2, 0), Vector3(0.26, 0.75, 0.01)],
		[Vector3(0, -0.42, 0), Vector3(0.26, 0.26, 0.01)],
	])


static func _triangles(points: PackedVector3Array) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points:
		tool.set_normal(Vector3.BACK)
		tool.add_vertex(point)
	return tool.commit()
