class_name Halo
extends MeshInstance3D
## A soft dark patch behind a person or a treasure. See halo.gdshader.

const SHADER := preload("res://scripts/look/halo.gdshader")

static var _material: ShaderMaterial


## `size` in metres, centred `height` above the thing's feet.
func _init(size: Vector2, height: float) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	mesh = quad
	position.y = height
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves the corners, so the engine can't know where they are.
	extra_cull_margin = size.length()
	material_override = shared_material()
	visible = false


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.render_priority = Palette.ORDER_HALO
	return _material
