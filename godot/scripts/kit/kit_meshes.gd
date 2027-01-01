class_name KitMeshes
extends RefCounted
## Builds the room kit in code. Each mesh is made once and shared.
##
## Faces lie in the XY plane with +z pointing out of the room. They look the
## same after any quarter turn, on purpose: a turn can bring a face round
## sideways, and it must not look different from a fresh one.

const FACE_HALF := Layout.ROOM_SIZE / 2.0
const SKIN := Layout.PANEL_THICKNESS / 2.0
## Inner surfaces stop here, mitred against the neighbouring faces.
const INNER_HALF := FACE_HALF - Layout.PANEL_THICKNESS
const TRIM_HALF := INNER_HALF - 0.06
const OPENING_HALF := Layout.DOORWAY / 2.0
## How far a door frame stands proud of the wall.
const FRAME_RELIEF := 0.04
const PANEL_RECESS := 0.03
const MARK_RELIEF := 0.004
## Inner edge of the painted marks on a wall. Wider than a door frame allows.
const WALL_MARK_HALF := 1.42
const CORNER_MARK := 0.8
const SIDE_MARK := 1.5
const BRACE_WIDTH := 0.22
const GRATING_BARS := 11
const GRATING_BAR_WIDTH := 0.06
const RAIL_WIDTH := 0.1

static var _cache: Dictionary[String, Mesh] = {}


static func _shared(key: String, build: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = build.call()
	return _cache[key]


# --- room faces --------------------------------------------------------------------

## `pattern` is 0..2, see _add_marks.
static func wall(pattern: int = 0) -> Mesh:
	return _shared("wall %d" % pattern, func() -> Mesh:
		var mesh := ArrayMesh.new()
		var panel := KitSurface.new()
		panel.ring(TRIM_HALF, 0.0, SKIN - PANEL_RECESS, 1.0)
		panel.ring(TRIM_HALF, 0.0, -SKIN, -1.0)
		_add_marks(panel, pattern, -SKIN - MARK_RELIEF, WALL_MARK_HALF)
		panel.add_to(mesh, KitMaterials.panel())
		_add_trim(mesh)
		return mesh)


## A door's frame, with the opening left empty.
static func door_frame(pattern: int = 0) -> Mesh:
	return _shared("door_frame %d" % pattern, func() -> Mesh:
		var mesh := ArrayMesh.new()
		_add_trim(mesh)
		var depth := SKIN + FRAME_RELIEF
		var frame := KitSurface.new()
		for side: float in [1.0, -1.0]:
			frame.ring(TRIM_HALF, OPENING_HALF, side * depth, side)
			frame.tube(TRIM_HALF, side * SKIN, side * depth, 1.0)
		for side: float in [1.0, -1.0]:
			_add_marks(frame, pattern, side * (depth + MARK_RELIEF), OPENING_HALF + 0.01)
		frame.add_to(mesh, KitMaterials.door_frame())
		var gasket := KitSurface.new()
		gasket.tube(OPENING_HALF, -depth, depth, -1.0)
		gasket.add_to(mesh, KitMaterials.gasket())
		var grating := KitSurface.new()
		for bar in GRATING_BARS:
			var at := lerpf(-OPENING_HALF, OPENING_HALF, (bar + 0.5) / GRATING_BARS)
			grating.strip(Vector3(at, 0.0, -SKIN), GRATING_BAR_WIDTH / 2.0, OPENING_HALF)
			grating.strip(Vector3(0.0, at, -SKIN), OPENING_HALF, GRATING_BAR_WIDTH / 2.0)
		grating.add_to(mesh, KitMaterials.grating())
		return mesh)


## Paint that tells rooms apart: 0 is plain, 1 has marked corners, 2 has marked
## sides. Shape first, colour second, and the same after any quarter turn.
##
## In the same surface as what it is painted on, so the order is fixed.
static func _add_marks(surface: KitSurface, pattern: int, z: float, inner: float) -> void:
	if pattern == 0:
		return
	var outer := TRIM_HALF - 0.01
	var middle := (outer + inner) / 2.0
	var wide := outer - inner
	surface.is_accent = true
	for quarter in 4:
		var turn := Basis(Vector3.BACK, quarter * PI / 2.0)
		if pattern == 2:
			surface.patch(turn * Vector3(0.0, middle, z), turn.x * SIDE_MARK / 2.0, turn.y * wide / 2.0, signf(z))
			continue
		surface.patch(turn * Vector3(outer - CORNER_MARK / 2.0, middle, z), turn.x * CORNER_MARK / 2.0, turn.y * wide / 2.0, signf(z))
		var arm := (CORNER_MARK - wide) / 2.0
		surface.patch(turn * Vector3(middle, inner - arm, z), turn.x * wide / 2.0, turn.y * arm, signf(z))
	surface.is_accent = false


static func _add_trim(mesh: ArrayMesh) -> void:
	var trim := KitSurface.new()
	trim.ring(FACE_HALF, TRIM_HALF, SKIN, 1.0)
	trim.tube(TRIM_HALF, SKIN - PANEL_RECESS, SKIN, -1.0)
	trim.ring(INNER_HALF, TRIM_HALF, -SKIN, -1.0)
	trim.add_to(mesh, KitMaterials.trim())


## Fills a door's opening when it leads nowhere. The X means "shut" even when
## the leaf itself has faded.
static func door_leaf() -> Mesh:
	return _shared("door_leaf", func() -> Mesh:
		var mesh := ArrayMesh.new()
		var depth := SKIN / 2.0
		var leaf := KitSurface.new()
		leaf.ring(OPENING_HALF, 0.0, depth, 1.0)
		leaf.ring(OPENING_HALF, 0.0, -depth, -1.0)
		leaf.is_accent = true
		var length := 2.0 * OPENING_HALF * sqrt(2.0) - BRACE_WIDTH
		for angle: float in [PI / 4.0, -PI / 4.0]:
			leaf.box(Vector3.ZERO, Vector3(length, BRACE_WIDTH, Layout.PANEL_THICKNESS), Basis(Vector3.BACK, angle))
		leaf.add_to(mesh, KitMaterials.door_leaf())
		return mesh)


# --- between two rooms. The z axis runs from one to the other. ------------------------

## Four rails and a walkway. There is a walkway on all four sides, and the
## shader shows the one facing down, so it is right however the layer turns.
static func connector() -> Mesh:
	return _shared("connector", func() -> Mesh:
		var mesh := ArrayMesh.new()
		var length := Layout.ROOM_GAP - 2.0 * FRAME_RELIEF
		var rails := KitSurface.new()
		var at := OPENING_HALF + RAIL_WIDTH / 2.0
		for corner: Vector3 in [Vector3(at, at, 0), Vector3(-at, at, 0), Vector3(at, -at, 0), Vector3(-at, -at, 0)]:
			rails.box(corner, Vector3(RAIL_WIDTH, RAIL_WIDTH, length))
		rails.add_to(mesh, KitMaterials.rail())
		var walkway := KitSurface.new()
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
			walkway.outward = side
			walkway.plate(side * Layout.FLOOR_OFFSET, side.cross(Vector3.BACK) * OPENING_HALF, Vector3.BACK * length / 2.0)
		walkway.add_to(mesh, KitMaterials.walkway())
		return mesh)


# --- props. The origin is on the floor, in the middle. -----------------------------------

## Three ingots, two below and one on top.
static func gold() -> Mesh:
	return _shared("gold", func() -> Mesh:
		var surface := KitSurface.new()
		for base: Vector3 in [Vector3(0, 0, -0.34), Vector3(0, 0, 0.34), Vector3(0, 0.42, 0)]:
			surface.ingot(base, Vector3(1.3, 0.4, 0.6), 0.1)
		var mesh := ArrayMesh.new()
		surface.add_to(mesh, null)
		return mesh)


## Standing on its bit, ring at the top, as tall as a person's chest.
static func key() -> Mesh:
	return _shared("key", func() -> Mesh:
		var surface := KitSurface.new()
		surface.box(Vector3(0, 0.55, 0), Vector3(0.16, 0.9, 0.16))
		surface.box(Vector3(0.22, 0.2, 0), Vector3(0.34, 0.16, 0.14))
		surface.box(Vector3(0.18, 0.48, 0), Vector3(0.26, 0.16, 0.14))
		surface.hoop(Vector3(0, 1.28, 0), 0.38, 0.2, 0.16)
		var mesh := ArrayMesh.new()
		surface.add_to(mesh, null)
		return mesh)


## Four brackets on the floor of the room you have to reach.
static func exit_floor() -> Mesh:
	return _shared("exit_floor", func() -> Mesh:
		var surface := KitSurface.new()
		for quarter in 4:
			var turn := Basis(Vector3.UP, quarter * PI / 2.0)
			surface.box(turn * Vector3(1.0, 0.0, 1.35), Vector3(0.84, 0.03, 0.14), turn)
			surface.box(turn * Vector3(1.35, 0.0, 0.93), Vector3(0.14, 0.03, 0.7), turn)
		var mesh := ArrayMesh.new()
		surface.add_to(mesh, null)
		return mesh)


## A thin outline with heavy corners. Lies like a room face.
static func exit_marker() -> Mesh:
	return _shared("exit", func() -> Mesh:
		var surface := KitSurface.new()
		var thin := 0.06
		var thick := 0.2
		var arm := 1.1
		for quarter in 4:
			var turn := Basis(Vector3.BACK, quarter * PI / 2.0)
			surface.box(turn * Vector3(0, FACE_HALF, 0), Vector3(2.0 * FACE_HALF, thin, thin), turn)
			surface.box(turn * Vector3(FACE_HALF - arm / 2.0, FACE_HALF, 0), Vector3(arm, thick, thick), turn)
			surface.box(turn * Vector3(-FACE_HALF + arm / 2.0, FACE_HALF, 0), Vector3(arm, thick, thick), turn)
		var mesh := ArrayMesh.new()
		surface.add_to(mesh, null)
		return mesh)
