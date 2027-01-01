class_name KitSurface
extends RefCounted
## Collects flat polygons for one surface of a kit mesh. Textures always cover
## TEXTURE_METRES, so every piece has the same level of detail.

const TEXTURE_METRES := 2.0
const HOOP_SEGMENTS := 20

## Which way out of the room this surface looks. The shader fades by it.
var outward := Vector3.BACK

## Takes the material's accent colour instead of its main one.
var is_accent := false

var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func add_to(mesh: ArrayMesh, material: Material) -> void:
	_tool.generate_tangents()
	_tool.set_material(material)
	_tool.commit(mesh)


## A convex polygon seen from the side `normal` points to. Any winding.
func polygon(points: Array[Vector3], normal: Vector3) -> void:
	# Godot's front faces are clockwise.
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(normal) > 0.0:
		points.reverse()
	# Texture axes along the surface.
	var across := Vector3.RIGHT if absf(normal.x) < 0.7 else Vector3.BACK
	var along := normal.cross(across).normalized()
	across = along.cross(normal)
	for i in range(1, points.size() - 1):
		for point: Vector3 in [points[0], points[i], points[i + 1]]:
			_tool.set_normal(normal)
			_tool.set_color(Color(outward.x * 0.5 + 0.5, outward.y * 0.5 + 0.5, outward.z * 0.5 + 0.5,
					0.0 if is_accent else 1.0))
			_tool.set_uv(Vector2(point.dot(across), point.dot(along)) / TEXTURE_METRES)
			_tool.add_vertex(point)


## A square ring, or a full square if `inner` is 0, facing along z.
func ring(outer: float, inner: float, z: float, facing: float) -> void:
	var normal := Vector3.BACK * facing
	if inner <= 0.0:
		polygon([Vector3(-outer, -outer, z), Vector3(outer, -outer, z), Vector3(outer, outer, z), Vector3(-outer, outer, z)], normal)
		return
	for quarter in 4:
		var turn := Basis(Vector3.BACK, quarter * PI / 2.0)
		polygon([turn * Vector3(-outer, -outer, z), turn * Vector3(outer, -outer, z),
				turn * Vector3(inner, -inner, z), turn * Vector3(-inner, -inner, z)], normal)


## The four sides of a square tube along z. `facing` 1 looks out, -1 looks in.
func tube(half: float, from_z: float, to_z: float, facing: float) -> void:
	for quarter in 4:
		var turn := Basis(Vector3.BACK, quarter * PI / 2.0)
		polygon([turn * Vector3(-half, half, from_z), turn * Vector3(half, half, from_z),
				turn * Vector3(half, half, to_z), turn * Vector3(-half, half, to_z)], turn.y * facing)


## A flat bar that looks into the room.
func strip(centre: Vector3, half_width: float, half_height: float) -> void:
	_rectangle(centre, Vector3.RIGHT * half_width, Vector3.UP * half_height, Vector3.FORWARD)


## A flat patch that faces along z, `facing` being 1 or -1.
func patch(centre: Vector3, half_u: Vector3, half_v: Vector3, facing: float) -> void:
	_rectangle(centre, half_u, half_v, Vector3.BACK * facing)


## A flat plate that shows from both sides.
func plate(centre: Vector3, half_u: Vector3, half_v: Vector3) -> void:
	var normal := half_u.cross(half_v).normalized()
	_rectangle(centre, half_u, half_v, normal)
	_rectangle(centre, half_u, half_v, -normal)


func _rectangle(centre: Vector3, half_u: Vector3, half_v: Vector3, normal: Vector3) -> void:
	polygon([centre - half_u - half_v, centre + half_u - half_v, centre + half_u + half_v, centre - half_u + half_v], normal)


func box(centre: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	var half := size / 2.0
	for axis: int in 3:
		var normal := Vector3.ZERO
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		normal[axis] = 1.0
		u[(axis + 1) % 3] = half[(axis + 1) % 3]
		v[(axis + 2) % 3] = half[(axis + 2) % 3]
		for side: float in [1.0, -1.0]:
			_rectangle(centre + turn * (normal * half[axis] * side), turn * u, turn * v, turn * (normal * side))


## A bar of gold: a box whose top is `slope` smaller on every side.
func ingot(base: Vector3, size: Vector3, slope: float) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		low.append(base + Vector3(corner.x * size.x / 2.0, 0.0, corner.y * size.z / 2.0))
		high.append(base + Vector3(corner.x * (size.x / 2.0 - slope), size.y, corner.y * (size.z / 2.0 - slope)))
	polygon(high.duplicate(), Vector3.UP)
	for i in 4:
		var next := (i + 1) % 4
		var normal := (low[next] - low[i]).cross(high[i] - low[i]).normalized()
		if normal.y < 0.0:
			normal = -normal
		polygon([low[i], low[next], high[next], high[i]], normal)


## A flat hoop standing upright, facing z.
func hoop(centre: Vector3, outer: float, inner: float, depth: float) -> void:
	for i in HOOP_SEGMENTS:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / HOOP_SEGMENTS)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / HOOP_SEGMENTS)
		var front := Vector3.BACK * depth / 2.0
		for side: float in [1.0, -1.0]:
			polygon([centre + a * outer + front * side, centre + b * outer + front * side,
					centre + b * inner + front * side, centre + a * inner + front * side], Vector3.BACK * side)
			var radius := outer if side > 0.0 else inner
			polygon([centre + a * radius - front, centre + b * radius - front,
					centre + b * radius + front, centre + a * radius + front], (a + b).normalized() * side)
