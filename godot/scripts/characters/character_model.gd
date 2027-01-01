class_name CharacterModel
extends Node3D
## A dressed, animated person, facing +z with the origin between the feet.
##
## The CC0 base models come in underwear. Garments cuts clothes for them, and the
## gear on top (vest, belt, backpack, cap) is built here.

const MODELS := "res://assets/characters/universal_base_characters/%s.glb"
const CLIPS := preload("res://assets/animations/vault_clips/vault_clips.res")
const SHADER := preload("res://scripts/characters/person.gdshader")
## The models are 1.8 m tall.
const SCALE := Layout.FIGURE_HEIGHT / 1.8
const CAP_RADIUS := 0.118

## Dressed meshes, shared by everyone with the same look.
static var _dressed: Dictionary[String, ArrayMesh] = {}
## Kept loaded: reading one takes a third of a second.
static var _scenes: Dictionary[String, PackedScene] = {}
## One pattern per model, used for every look in that size.
static var _fits: Dictionary[String, Garments] = {}

var motion: CharacterMotion

var _animation: AnimationPlayer
var _tinted: Array[MeshInstance3D] = []
var _last_position := Vector3.INF


func _init(look: CharacterLook) -> void:
	if not _scenes.has(look.model):
		_scenes[look.model] = load(MODELS % look.model)
	var model := _scenes[look.model].instantiate() as Node3D
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var body: MeshInstance3D
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if _is_body(mesh):
			body = mesh
		_dress(mesh, look)
	_add_gear(skeleton, body, look)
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


## How much of the person's own colour shows without any light.
func set_lift(share: float) -> void:
	for mesh in _tinted:
		mesh.set_instance_shader_parameter("lift", share)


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

static func _is_body(mesh: MeshInstance3D) -> bool:
	return "Body" in mesh.mesh.resource_name or mesh.mesh.get_faces().size() > 15000


func _dress(mesh: MeshInstance3D, look: CharacterLook) -> void:
	var is_body := _is_body(mesh)
	if not is_body:
		# A cap sits where the hair would be.
		mesh.visible = not (look.has_cap and "Hair" in mesh.name) and not "Eyelashes" in mesh.name
	for surface in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(surface, _material(mesh.mesh.surface_get_material(surface) as BaseMaterial3D))
	if is_body:
		var key := "%s %s" % [look.model, look.jacket.to_html()]
		if not _dressed.has(key):
			if not _fits.has(look.model):
				_fits[look.model] = Garments.new(mesh)
			_dressed[key] = _fits[look.model].dress(look)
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


# --- gear. Rigid pieces that ride on one bone, placed in the pose the model was made in. ----

func _add_gear(skeleton: Skeleton3D, body: MeshInstance3D, look: CharacterLook) -> void:
	var fit := _fits[look.model]
	var height := body.mesh.get_aabb().end.y
	var waist := fit.trunk_at(height * 0.585)
	var chest := fit.trunk_at(height * 0.73)
	_add_piece(skeleton, "pelvis", _band(waist + Vector3(0.05, 0.05, 0.0), 0.05), Vector3(0, height * 0.585, waist.z), look.gear)
	if look.has_cap:
		# A vest plate front and back, a radio on the shoulder, a holster.
		var plate := Vector3(chest.x * 1.25, height * 0.17, 0.05)
		for side: float in [1.0, -1.0]:
			_add_piece(skeleton, "spine_03", _box(plate), Vector3(0, height * 0.72, chest.z + side * (chest.y + 0.035)), look.gear)
		_add_piece(skeleton, "spine_03", _box(Vector3(0.05, 0.11, 0.04)), Vector3(chest.x * 0.55, height * 0.79, chest.z + chest.y + 0.07), look.trousers.lightened(0.25))
		_add_piece(skeleton, "pelvis", _box(Vector3(0.06, 0.17, 0.1)), Vector3(-waist.x - 0.085, height * 0.54, waist.z), look.gear)
	else:
		# A backpack: the player's outline is unlike any guard's.
		_add_piece(skeleton, "spine_03", _box(Vector3(chest.x * 1.35, height * 0.24, 0.15)), Vector3(0, height * 0.70, chest.z - chest.y - 0.1), look.gear)
		_add_piece(skeleton, "spine_03", _box(Vector3(chest.x * 1.0, height * 0.11, 0.06)), Vector3(0, height * 0.66, chest.z - chest.y - 0.2), look.gear.lightened(0.12))
		for side: float in [1.0, -1.0]:
			_add_piece(skeleton, "spine_03", _box(Vector3(0.035, height * 0.17, 0.02)), Vector3(side * chest.x * 0.55, height * 0.73, chest.z + chest.y + 0.035), look.gear)


static func _box(size: Vector3) -> Mesh:
	var box := BoxMesh.new()
	box.size = size
	return box


## An oval belt, `size` being its half-widths.
static func _band(size: Vector3, tall: float) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round_mesh := CylinderMesh.new()
	round_mesh.top_radius = 1.0
	round_mesh.bottom_radius = 1.0
	round_mesh.height = tall
	round_mesh.cap_top = false
	round_mesh.cap_bottom = false
	round_mesh.radial_segments = 20
	round_mesh.rings = 0
	surface.append_from(round_mesh, 0, Transform3D(Basis.from_scale(Vector3(size.x, 1.0, size.y)), Vector3.ZERO))
	return surface.commit()


func _add_piece(skeleton: Skeleton3D, bone: String, mesh: Mesh, at: Vector3, color: Color) -> void:
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	skeleton.add_child(holder)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = Palette.lit(color)
	piece.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * Transform3D(Basis.IDENTITY, at)
	holder.add_child(piece)


func _add_cap(skeleton: Skeleton3D, look: CharacterLook) -> void:
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin
	var crown := CylinderMesh.new()
	crown.top_radius = CAP_RADIUS * 1.12
	crown.bottom_radius = CAP_RADIUS
	crown.height = 0.1
	# Measured from the neck up.
	_add_piece(skeleton, "Head", crown, head + Vector3(0.0, 0.17, 0.02), look.trousers)
	_add_piece(skeleton, "Head", _box(Vector3(0.17, 0.018, 0.12)), head + Vector3(0.0, 0.125, 0.15), look.trousers)
