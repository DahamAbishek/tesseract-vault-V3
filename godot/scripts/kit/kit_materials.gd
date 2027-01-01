class_name KitMaterials
extends RefCounted
## The architecture's shared materials. Every piece in the vault uses one of
## these; what differs per piece (fade, glow) is an instance uniform.

const SURFACE := preload("res://scripts/kit/surface.gdshader")
const TEXTURES := "res://assets/textures/"

const CONCRETE := "Concrete034"
const PLATE := "DiamondPlate008C"
const PAINT := "PaintedMetal004"
const STEEL := "Metal009"
const RUBBER := "Rubber004"
## Average linear brightness of each colour map, measured once.
const MEAN: Dictionary[String, float] = {
	CONCRETE: 0.479, PLATE: 0.148, PAINT: 0.252, STEEL: 0.294, RUBBER: 0.022,
}

static var _cache: Dictionary[String, ShaderMaterial] = {}


## Everything in the shader that a look may change, for all the materials at once.
static func apply_look(preset: LookPreset) -> void:
	for material: ShaderMaterial in [panel(), trim(), door_frame(), gasket(), door_leaf(), grating(), rail(), walkway()]:
		material.set_shader_parameter("corner_shade", preset.corner_shade)
		material.set_shader_parameter("edge_hold", preset.edge_hold)
		material.set_shader_parameter("haze", preset.haze)
		material.set_shader_parameter("haze_color", preset.haze_color)
	_set_opacity(panel(), preset.panel_opacity)
	_set_opacity(trim(), preset.trim_opacity)
	_set_opacity(door_frame(), preset.frame_opacity)
	_set_opacity(door_leaf(), preset.leaf_opacity)
	door_leaf().set_shader_parameter("accent_opacity", preset.cross_opacity)
	door_leaf().set_shader_parameter("accent_light", preset.cross_light)
	trim().set_shader_parameter("edge_light", preset.edge_light)


static func _set_opacity(material: ShaderMaterial, opacity: Vector3) -> void:
	material.set_shader_parameter("front_opacity", opacity.x)
	material.set_shader_parameter("back_opacity", opacity.y)
	material.set_shader_parameter("floor_opacity", opacity.z)


## Walls. They turn into floor plate when they face down.
static func panel() -> ShaderMaterial:
	return _shared("panel", CONCRETE, Color("#7d8087"), 0.0, Vector3(0.03, 0.34, 0.8), PLATE, Color("#8a8073"))


## The edges of every room: what the eye follows once the walls have faded.
static func trim() -> ShaderMaterial:
	return _shared("trim", STEEL, Color("#6c737d"), 0.5, Vector3(0.16, 0.6, 0.85))


static func door_frame() -> ShaderMaterial:
	return _shared("door_frame", PAINT, Color("#cfc8b4"), 0.1, Vector3(0.16, 0.7, 0.9))


static func gasket() -> ShaderMaterial:
	return _shared("gasket", RUBBER, Color("#26282c"), 0.0, Vector3(0.1, 0.6, 0.8))


## The leaf is the main colour and the X across it the accent.
static func door_leaf() -> ShaderMaterial:
	var material := _shared("door_leaf", PAINT, Color("#4d5a5c"), 0.2, Vector3(0.05, 0.62, 0.85))
	material.set_shader_parameter("accent_tint", Color("#a9a69c"))
	return material


## Covers an opening in a floor. Invisible in any other direction.
static func grating() -> ShaderMaterial:
	return _shared("grating", STEEL, Color("#9a958a"), 0.4, Vector3(0.0, 0.0, 0.9))


static func rail() -> ShaderMaterial:
	return _shared("rail", STEEL, Color("#b9b3a2"), 0.3, Vector3(0.75, 0.75, 0.75))


## The walkway between two rooms: only the side that faces down shows.
static func walkway() -> ShaderMaterial:
	return _shared("walkway", PLATE, Color("#a89c87"), 0.2, Vector3(0.0, 0.0, 0.85))


## `opacity` is front, back, floor.
static func _shared(
		key: String, texture_set: String, tint: Color, metallic: float, opacity: Vector3,
		floor_set: String = "", floor_tint: Color = Color.BLACK) -> ShaderMaterial:
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	var values: Dictionary[String, Variant] = {
		"albedo_map": _map(texture_set, "Color"), "normal_map": _map(texture_set, "NormalGL"),
		"roughness_map": _map(texture_set, "Roughness"), "albedo_mean": MEAN[texture_set],
		"tint": tint, "metallic": metallic,
		"front_opacity": opacity.x, "back_opacity": opacity.y, "floor_opacity": opacity.z,
	}
	if floor_set != "":
		values.merge({
			"has_floor_look": true, "floor_tint": floor_tint, "floor_albedo_mean": MEAN[floor_set],
			"floor_albedo_map": _map(floor_set, "Color"), "floor_normal_map": _map(floor_set, "NormalGL"),
		})
	for uniform in values:
		material.set_shader_parameter(uniform, values[uniform])
	_cache[key] = material
	return material


static func _map(texture_set: String, kind: String) -> Texture2D:
	return load("%s%s/%s_1K-JPG_%s.jpg" % [TEXTURES, texture_set, texture_set, kind])
