extends Stage
## Which rendering effects reach what in this game? For each effect: how much
## the picture changes on the kit, on a person and on an opaque control box
## when the effect is switched on. Settles by measurement what the docs leave
## open. Needs a screen.
##
##   godot --path godot -s res://tests/probe_effects.gd --fixed-fps 60 --resolution 1920x1080
##
## A change under NOTICEABLE (of 255) counts as "does not reach it".

const NOTICEABLE := 0.35
const WAIT := 40
## Three things side by side: one kit room, a person, and a plain opaque box.
const SUBJECTS: Dictionary[String, Vector3] = {
	"kit": Vector3(-5.0, 0.0, 0.0), "person": Vector3(0.0, 0.0, 0.0), "opaque": Vector3(5.0, 0.0, 0.0),
}

var _environment: Environment
var _camera := Camera3D.new()
var _extra := Node3D.new()
var _room := RoomView.new(1)


func label() -> String:
	return "PROBE"


func run() -> void:
	_build()
	await frames(2)
	root.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(WAIT)
	var folder := OS.get_cmdline_user_args()
	if not folder.is_empty():
		(await picture()).save_jpg(folder[0].path_join("probe.jpg"))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _probe("ssao", func(on: bool) -> void:
		_environment.ssao_enabled = on
		_environment.ssao_intensity = 6.0
		_environment.ssao_radius = 1.5)
	await _probe("ssil", func(on: bool) -> void:
		_environment.ssil_enabled = on
		_environment.ssil_intensity = 4.0)
	await _probe("ssr", func(on: bool) -> void: _environment.ssr_enabled = on)
	await _probe("glow", func(on: bool) -> void:
		_environment.glow_enabled = on
		_environment.glow_hdr_threshold = 0.3)
	await _probe("depth fog", func(on: bool) -> void:
		_environment.fog_enabled = on
		_environment.fog_density = 0.02)
	await _probe("volumetric fog", func(on: bool) -> void:
		_environment.volumetric_fog_enabled = on
		_environment.volumetric_fog_density = 0.03)
	await _probe_nodes("fog volume", func(at: Vector3) -> Node3D:
		var fog := FogVolume.new()
		fog.size = Vector3.ONE * 4.0
		fog.material = FogMaterial.new()
		(fog.material as FogMaterial).density = 0.3
		fog.position = at
		return fog, true)
	await _probe_nodes("omni, no shadow", func(at: Vector3) -> Node3D:
		var omni := OmniLight3D.new()
		omni.omni_range = 4.0
		omni.position = at + Vector3(0.0, 1.4, 1.2)
		return omni)
	await _probe_nodes("area light", func(at: Vector3) -> Node3D:
		var area := AreaLight3D.new()
		area.position = at + Vector3(0.0, 1.7, 1.0)
		area.rotation.x = -PI / 2.0
		return area)
	await _probe_nodes("reflection probe", func(at: Vector3) -> Node3D:
		var probe := ReflectionProbe.new()
		probe.size = Vector3.ONE * 4.2
		probe.interior = true
		probe.position = at
		return probe)
	await _probe_nodes("decal", func(at: Vector3) -> Node3D:
		var decal := Decal.new()
		decal.size = Vector3(3.0, 4.0, 3.0)
		decal.texture_albedo = load("res://icon.svg")
		decal.position = at
		return decal)
	finish()


func _build() -> void:
	var lighting := (load("res://scenes/dev_lighting.tscn") as PackedScene).instantiate()
	root.add_child(lighting)
	_environment = (lighting.get_node("WorldEnvironment") as WorldEnvironment).environment
	root.add_child(_room)
	_room.position = SUBJECTS["kit"]
	for face: MeshInstance3D in _room._faces.values():
		face.mesh = KitMeshes.wall(1)
	_room._lock_label.visible = false
	var person := CharacterModel.new(CharacterLook.guard(0))
	root.add_child(person)
	person.scale *= 2.0
	person.position = SUBJECTS["person"] + Vector3.DOWN * 2.0
	person.process_mode = Node.PROCESS_MODE_DISABLED
	var floor_slab := MeshInstance3D.new()
	floor_slab.mesh = BoxMesh.new()
	(floor_slab.mesh as BoxMesh).size = Vector3(4.0, 0.2, 4.0)
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	(box.mesh as BoxMesh).size = Vector3.ONE * 1.5
	var shiny := StandardMaterial3D.new()
	shiny.albedo_color = Color(0.35, 0.35, 0.35)
	shiny.roughness = 0.1
	for solid: MeshInstance3D in [floor_slab, box]:
		solid.material_override = shiny
		root.add_child(solid)
	floor_slab.position = SUBJECTS["opaque"] + Vector3.DOWN * 1.9
	box.position = SUBJECTS["opaque"] + Vector3.DOWN * 1.05
	root.add_child(_extra)
	_camera.fov = Layout.CAMERA_FOV
	root.add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 9.0, 17.0), Vector3.ZERO)
	_camera.current = true


func _probe_nodes(what: String, make: Callable, needs_fog: bool = false) -> void:
	_environment.volumetric_fog_enabled = needs_fog
	_environment.volumetric_fog_density = 0.0
	await _probe(what, func(on: bool) -> void:
		for old in _extra.get_children():
			old.queue_free()
		if on:
			for at: Vector3 in SUBJECTS.values():
				_extra.add_child(make.call(at) as Node3D))
	_environment.volumetric_fog_enabled = false


func _probe(what: String, set_effect: Callable) -> void:
	set_effect.call(false)
	await frames(WAIT)
	var off := await picture()
	var idle := await _gpu()
	set_effect.call(true)
	await frames(WAIT)
	var on := await picture()
	var busy := await _gpu()
	set_effect.call(false)
	var line := "PROBE %-17s" % what
	for subject in SUBJECTS:
		var change := _change(off, on, SUBJECTS[subject])
		line += " %s %6.2f %-3s" % [subject, change, "yes" if change > NOTICEABLE else "NO"]
	print(line + "  gpu %+.2f ms" % (busy - idle))
	check(off.get_size() == SIZE, "%s was measured at %s" % [what, off.get_size()])


func _gpu() -> float:
	var samples := PackedFloat64Array()
	for _i in 60:
		await process_frame
		samples.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	samples.sort()
	return samples[samples.size() / 2]


func _change(a: Image, b: Image, at: Vector3) -> float:
	var centre := Vector2i(on_picture(_camera, at))
	var half := 130
	var area := Rect2i(centre - Vector2i.ONE * half, Vector2i.ONE * half * 2)
	return Stage.compare(a.get_region(area), b.get_region(area))["mean"]
