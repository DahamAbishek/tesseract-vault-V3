class_name CharacterModel
extends Node3D
## A dressed, animated person, facing +z with the origin between the feet.
##
## The CC0 base models come in underwear, so clothes are made here: each vertex
## gets a cloth colour by the bone that moves it, and is pushed out a little.

const MODELS := "res://assets/characters/universal_base_characters/%s.glb"
const CLIPS := preload("res://assets/animations/vault_clips/vault_clips.res")
const SHADER := preload("res://scripts/characters/person.gdshader")
## The models are 1.8 m tall.
const SCALE := Layout.FIGURE_HEIGHT / 1.8
## How far cloth stands off the skin, in metres.
const JACKET_BULK := 0.022
const TROUSERS_BULK := 0.014
const BOOTS_BULK := 0.02
## Boots reach up to here.
const BOOT_TOP := 0.3
const CAP_RADIUS := 0.118

## Dressed meshes, shared by everyone with the same look.
static var _dressed: Dictionary[String, ArrayMesh] = {}

var motion: CharacterMotion

var _animation: AnimationPlayer
var _tinted: Array[MeshInstance3D] = []
var _last_position := Vector3.INF


func _init(look: CharacterLook) -> void:
	var model := (load(MODELS % look.model) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_dress(mesh, look)
	if look.has_cap:
		_add_cap(skeleton, look)
	_animation = AnimationPlayer.new()
	model.add_child(_animation)
	_animation.add_animation_library(&"", CLIPS)
	# Advanced by hand, because some clips follow the distance covered.
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	play(CharacterMotion.make(CharacterMotion.Kind.IDLE))


## Cross-fades to `wanted`, unless it is playing already.
func play(wanted: CharacterMotion) -> void:
	if motion != null and motion.kind == wanted.kind:
		return
	var is_first := motion == null
	motion = wanted
	_animation.play(wanted.clip(), 0.0 if is_first else CharacterMotion.BLEND)


## So that a crowd doesn't breathe in step.
func shift_phase(seconds: float) -> void:
	_animation.advance(seconds)


func set_rim(color: Color, strength: float) -> void:
	for mesh in _tinted:
		mesh.set_instance_shader_parameter("rim", color)
		mesh.set_instance_shader_parameter("rim_strength", strength)


func _process(delta: float) -> void:
	var moved := 0.0 if _last_position == Vector3.INF else global_position.distance_to(_last_position)
	_last_position = global_position
	advance(delta, moved)


## One frame: `delta` seconds, in which the person covered `metres`.
func advance(delta: float, metres: float) -> void:
	_animation.advance(metres / (CharacterMotion.JOG_SPEED * SCALE) if motion.by_distance else _clip_time(delta))


## A frozen clip still has to finish its cross-fade.
func _clip_time(delta: float) -> float:
	if motion.rate > 0.0:
		return delta * motion.rate
	return delta if _animation.current_animation_position < CharacterMotion.BLEND else 0.0


# --- clothes -------------------------------------------------------------------------------

func _dress(mesh: MeshInstance3D, look: CharacterLook) -> void:
	var is_body := "Body" in mesh.mesh.resource_name or mesh.mesh.get_faces().size() > 15000
	if not is_body:
		# A cap sits where the hair would be.
		mesh.visible = not (look.has_cap and "Hair" in mesh.name) and not "Eyelashes" in mesh.name
	for surface in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(surface, _material(mesh.mesh.surface_get_material(surface) as BaseMaterial3D))
	if is_body:
		var key := "%s %s" % [look.model, look.jacket.to_html()]
		if not _dressed.has(key):
			_dressed[key] = _make_clothes(mesh, look)
		var material := mesh.get_surface_override_material(0) as ShaderMaterial
		material.set_shader_parameter("has_clothes", true)
		mesh.mesh = _dressed[key]
		mesh.set_surface_override_material(0, material)
	_tinted.append(mesh)


static func _material(source: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = Palette.ORDER_THING
	material.set_shader_parameter("albedo_map", source.albedo_texture)
	material.set_shader_parameter("normal_map", source.normal_texture)
	material.set_shader_parameter("roughness_map", source.roughness_texture)
	return material


static func _make_clothes(body: MeshInstance3D, look: CharacterLook) -> ArrayMesh:
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var influences := bones.size() / points.size()
	var colors := PackedColorArray()
	colors.resize(points.size())
	for i in points.size():
		var strongest := i * influences
		for j in range(i * influences, (i + 1) * influences):
			if weights[j] > weights[strongest]:
				strongest = j
		var bone := body.skin.get_bind_name(bones[strongest])
		var cloth := _cloth(bone, points[i].y, look)
		colors[i] = cloth[0]
		points[i] += normals[i] * (cloth[1] as float)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var dressed := ArrayMesh.new()
	dressed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return dressed


## [colour, bulk] of what covers the body at this bone.
static func _cloth(bone: String, height: float, look: CharacterLook) -> Array:
	for part: String in ["Head", "neck"]:
		if bone.begins_with(part):
			return [Color.TRANSPARENT, 0.0]
	for part: String in ["hand", "index", "middle", "pinky", "ring", "thumb"]:
		if bone.begins_with(part):
			return [look.gloves, 0.0]
	if bone.begins_with("foot") or bone.begins_with("ball") or (bone.begins_with("calf") and height < BOOT_TOP):
		return [look.boots, BOOTS_BULK]
	for part: String in ["pelvis", "thigh", "calf"]:
		if bone.begins_with(part):
			return [look.trousers, TROUSERS_BULK]
	return [look.jacket, JACKET_BULK]


func _add_cap(skeleton: Skeleton3D, look: CharacterLook) -> void:
	var holder := BoneAttachment3D.new()
	holder.bone_name = "Head"
	skeleton.add_child(holder)
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	var crown := CylinderMesh.new()
	crown.top_radius = CAP_RADIUS * 1.12
	crown.bottom_radius = CAP_RADIUS
	crown.height = 0.1
	var peak := BoxMesh.new()
	peak.size = Vector3(0.17, 0.018, 0.12)
	# Measured from the neck up, in the pose the model was made in.
	for part: Array in [[crown, Vector3(0.0, 0.17, 0.02)], [peak, Vector3(0.0, 0.125, 0.15)]]:
		var piece := MeshInstance3D.new()
		piece.mesh = part[0]
		piece.material_override = Palette.lit(look.trousers)
		piece.transform = head.affine_inverse() * Transform3D(Basis.IDENTITY, head.origin + part[1])
		holder.add_child(piece)
