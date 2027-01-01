class_name RoomDust
extends MultiMeshInstance3D
## A few slow motes in one room's air. A child of the room, so they turn along.

const SHADER := preload("res://scripts/look/dust.gdshader")
const MOTES := 14
const SPECK := 0.035
## Motes keep this far from the walls.
const SPREAD := 3.2

static var _material: ShaderMaterial


func _init(origin: Vector3i) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(origin)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	(multimesh.mesh as QuadMesh).size = Vector2.ONE * SPECK
	multimesh.instance_count = MOTES
	for i in MOTES:
		var seeds := Vector3(random.randf(), random.randf(), random.randf())
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, (seeds - Vector3.ONE * 0.5) * SPREAD))
		multimesh.set_instance_custom_data(i, Color(seeds.x, seeds.y, seeds.z))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = shared_material()


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material
