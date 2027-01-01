class_name Garments
extends RefCounted
## Cuts real clothes from a base model's own skin, so they fit and move with
## the same skeleton. Each garment is a separate shell over the body: smoothed,
## so no muscles show through, and with its own open hems.

enum Part { SKIN, GLOVES, JACKET, TROUSERS, BOOTS }

## How far each garment stands off the body, in metres.
const BULK: Dictionary[Part, float] = {Part.JACKET: 0.03, Part.TROUSERS: 0.02, Part.BOOTS: 0.026}
## Extra room at the jacket's hem, at the trouser cuffs and around the boot tops.
const FLARE := 0.022
const BOOT_TOP := 0.27
## Trousers hang a little over the boots.
const CUFF := 0.2
## Share of the model's height where the jacket ends and the collar stands.
const HEM := 0.515
const COLLAR := 0.862
const SMOOTHING_PASSES := 8
## Vertices closer than this are one point that was split for its texture.
const WELD := 0.0005

var points: PackedVector3Array
var _normals: PackedVector3Array
var _indices: PackedInt32Array
var _arrays: Array
var _bones: Array[String] = []
var _height := 1.8
## Welded point of each vertex, and the smoothed body without muscles.
var _welded: PackedInt32Array
var _smooth: PackedVector3Array
var _smooth_normals: PackedVector3Array


func _init(body: MeshInstance3D) -> void:
	_arrays = body.mesh.surface_get_arrays(0)
	points = _arrays[Mesh.ARRAY_VERTEX]
	_normals = _arrays[Mesh.ARRAY_NORMAL]
	_indices = _arrays[Mesh.ARRAY_INDEX]
	_height = body.mesh.get_aabb().end.y
	_read_bones(body.skin)
	_smooth_body()


## The bone that moves each vertex most.
func _read_bones(skin: Skin) -> void:
	var bones: PackedInt32Array = _arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = _arrays[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var influences := bones.size() / points.size()
	for i in points.size():
		var strongest := i * influences
		for j in range(i * influences, (i + 1) * influences):
			if weights[j] > weights[strongest]:
				strongest = j
		_bones.append(skin.get_bind_name(bones[strongest]))


## Averages every point with its neighbours a few times.
func _smooth_body() -> void:
	var known: Dictionary[Vector3i, int] = {}
	var spots := PackedVector3Array()
	_welded.resize(points.size())
	for i in points.size():
		var key := Vector3i((points[i] / WELD).round())
		if not known.has(key):
			known[key] = spots.size()
			spots.append(points[i])
		_welded[i] = known[key]
	for _pass in SMOOTHING_PASSES:
		var sums := PackedVector3Array()
		var counts := PackedInt32Array()
		sums.resize(spots.size())
		counts.resize(spots.size())
		for t in range(0, _indices.size(), 3):
			var a := _welded[_indices[t]]
			var b := _welded[_indices[t + 1]]
			var c := _welded[_indices[t + 2]]
			sums[a] += spots[b] + spots[c]
			sums[b] += spots[a] + spots[c]
			sums[c] += spots[a] + spots[b]
			counts[a] += 2
			counts[b] += 2
			counts[c] += 2
		for i in spots.size():
			if counts[i] > 0:
				spots[i] = spots[i].lerp(sums[i] / counts[i], 0.5)
	_smooth = spots
	_smooth_normals.resize(spots.size())
	for t in range(0, _indices.size(), 3):
		var a := _welded[_indices[t]]
		var b := _welded[_indices[t + 1]]
		var c := _welded[_indices[t + 2]]
		# Godot's front faces are clockwise.
		var normal := (spots[c] - spots[a]).cross(spots[b] - spots[a])
		_smooth_normals[a] += normal
		_smooth_normals[b] += normal
		_smooth_normals[c] += normal
	for i in _smooth_normals.size():
		_smooth_normals[i] = _smooth_normals[i].normalized()


## The body with clothes over it. Cloth is marked in COLOR, see person.gdshader.
func dress(look: CharacterLook) -> ArrayMesh:
	var colors: Dictionary[Part, Color] = {
		Part.SKIN: Color.TRANSPARENT, Part.GLOVES: look.gloves, Part.JACKET: look.jacket,
		Part.TROUSERS: look.trousers, Part.BOOTS: look.boots,
	}
	var sources := PackedInt32Array()
	var placed := PackedVector3Array()
	var normals := PackedVector3Array()
	var cloth := PackedColorArray()
	var triangles := PackedInt32Array()
	# The body itself first, coloured like what covers it, so that no skin
	# shows inside a hem.
	for i in points.size():
		sources.append(i)
		placed.append(points[i])
		normals.append(_normals[i])
		cloth.append(colors[_base_part(i)])
	triangles.append_array(_indices)
	for part: Part in BULK:
		var copies: Dictionary[int, int] = {}
		for t in range(0, _indices.size(), 3):
			if not (_wears(_indices[t], part) and _wears(_indices[t + 1], part) and _wears(_indices[t + 2], part)):
				continue
			for corner in 3:
				var i := _indices[t + corner]
				if not copies.has(i):
					copies[i] = sources.size()
					sources.append(i)
					normals.append(_smooth_normals[_welded[i]])
					placed.append(_smooth[_welded[i]] + normals[-1] * _bulk(i, part))
					cloth.append(colors[part])
				triangles.append(copies[i])
	return _commit(sources, placed, normals, cloth, triangles)


func _base_part(i: int) -> Part:
	for part: Part in [Part.BOOTS, Part.JACKET, Part.TROUSERS]:
		if _wears(i, part):
			return part
	return Part.GLOVES if _is_hand(_bones[i]) else Part.SKIN


func _wears(i: int, part: Part) -> bool:
	var bone := _bones[i]
	var height := points[i].y
	match part:
		Part.BOOTS:
			return bone.begins_with("foot") or bone.begins_with("ball") or (bone.begins_with("calf") and height < BOOT_TOP)
		Part.TROUSERS:
			return bone.begins_with("pelvis") or bone.begins_with("thigh") or (bone.begins_with("calf") and height > CUFF)
		Part.JACKET:
			if bone.begins_with("neck"):
				return height < COLLAR * _height
			if bone.begins_with("pelvis") or bone.begins_with("thigh"):
				return height > HEM * _height
			return not (bone.begins_with("Head") or bone.begins_with("calf") or bone.begins_with("foot")
					or bone.begins_with("ball") or _is_hand(bone))
	return false


static func _is_hand(bone: String) -> bool:
	return ["hand", "index", "middle", "pinky", "ring", "thumb"].any(
			func(part: String) -> bool: return bone.begins_with(part))


## Wider toward an open end.
func _bulk(i: int, part: Part) -> float:
	var height := points[i].y
	match part:
		Part.JACKET:
			var hem := 1.0 - smoothstep(HEM * _height, HEM * _height + 0.12, height)
			var collar := smoothstep(COLLAR * _height - 0.04, COLLAR * _height, height)
			return BULK[part] + FLARE * maxf(hem, collar)
		Part.TROUSERS:
			return BULK[part] + FLARE * (1.0 - smoothstep(CUFF, CUFF + 0.15, height))
	return BULK[part]


func _commit(
		sources: PackedInt32Array, placed: PackedVector3Array, normals: PackedVector3Array,
		cloth: PackedColorArray, triangles: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = placed
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cloth
	arrays[Mesh.ARRAY_INDEX] = triangles
	# Everything else is copied from the vertex each one came from.
	for slot: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var from: Variant = _arrays[slot]
		@warning_ignore("integer_division")
		var stride: int = from.size() / points.size()
		var to: Variant = from.duplicate()
		to.resize(sources.size() * stride)
		for i in range(points.size(), sources.size()):
			for j in stride:
				to[i * stride + j] = from[sources[i] * stride + j]
		arrays[slot] = to
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Size of the trunk at a height, as x and z half-widths and the middle z. For
## fitting belts, vests and bags.
func trunk_at(height: float) -> Vector3:
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in points.size():
		var bone := _bones[i]
		if absf(points[i].y - height) < 0.03 and (bone.begins_with("spine") or bone.begins_with("pelvis")):
			low = low.min(points[i])
			high = high.max(points[i])
	return Vector3(high.x - low.x, high.z - low.z, high.z + low.z) / 2.0
