class_name GiLab
extends Node3D
## The lighting candidates of Phase 3's M1, applied to a real LightingRig, and
## a small rig of rooms that shows light leaking from one into the next.
## Only tests/run_gi.gd uses this.

enum Candidate {
	## Phase 2's look: the control, right by construction.
	S0_FLAT,
	## Lamps that turn with their rooms, two light layers, corner shade.
	S1_LAMPS,
	## S1 plus SSAO, SSIL and SSR.
	S1_SCREEN_SPACE,
	## S1 with area lights instead of omnis.
	S1_AREA,
	## SDFGI with the rooms marked static, and nothing done about turns.
	S2A_SDFGI,
	## The same, rebuilt when a turn ends.
	S2B_SDFGI_REBUILT,
	## VoxelGI with the rooms in the dynamic mode.
	S3_VOXEL,
	## S1 with a reflection probe in every room.
	R1_PROBES,
	## Known bad: lamps that stay behind when their room turns.
	BAD_WORLD_LAMPS,
	## Known bad: one light layer and a long reach.
	BAD_LEAKY_LAMPS,
	## Known bad: lamps whose energy wobbles by 10%.
	BAD_WOBBLE,
	## S1 with every number and effect the game really uses at High.
	SHIPPED,
}

const LAMP_ENERGY := 2.4
const LEAKY_REACH := 9.0
const WOBBLE := 0.1
const VAULT_SIZE := 17.0
## The dark room whose floor is measured, the one next door through an open
## doorway, and the nearest one on the same light layer.
const DARK := Vector3i(1, 1, 1)
const NEXT_DOOR := Vector3i(2, 1, 1)
const SAME_LAYER := Vector3i(2, 1, 0)

var candidate := Candidate.S0_FLAT

var _rig: LightingRig
var _rooms: Dictionary[Vector3i, RoomView] = {}
var _stray_lamps: Dictionary[RoomLamp, Transform3D] = {}
var _voxels: VoxelGI
var _wobble_up := false


static func look_of(which: Candidate) -> LookPreset:
	if which == Candidate.SHIPPED:
		return LookPresets.by_name(LookPresets.HIGH)
	var look := LookPreset.new()
	look.title = Candidate.find_key(which)
	if which == Candidate.S0_FLAT:
		return look
	look.lamps = true
	look.lamp_energy = LAMP_ENERGY
	look.tube_energy = 1.6
	look.ambient_color = Color(0.72, 0.82, 1.0)
	look.ambient_energy = 0.45
	look.key_energy = 0.7
	look.corner_shade = 0.45
	return look


## Lights `rooms` with this candidate. `static_root` holds everything a bake may look at.
func set_up(which: Candidate, rig: LightingRig, rooms: Dictionary[Vector3i, RoomView], static_root: Node) -> void:
	candidate = which
	_rig = rig
	_rooms = rooms
	rig.apply(look_of(which))
	var world := rig.environment
	match which:
		Candidate.S1_SCREEN_SPACE:
			world.ssao_enabled = true
			world.ssil_enabled = true
			world.ssr_enabled = true
		Candidate.S2A_SDFGI, Candidate.S2B_SDFGI_REBUILT:
			world.sdfgi_enabled = true
			world.sdfgi_use_occlusion = true
			world.sdfgi_read_sky_light = false
	dress(rooms)
	if which == Candidate.S3_VOXEL:
		_voxels = VoxelGI.new()
		_voxels.size = Vector3.ONE * VAULT_SIZE
		_voxels.subdiv = VoxelGI.SUBDIV_128
		add_child(_voxels)
		_voxels.bake(static_root)


## What the candidate changes in every room. Again after every rebuild.
func dress(rooms: Dictionary[Vector3i, RoomView]) -> void:
	_rooms = rooms
	_stray_lamps.clear()
	for room: RoomView in rooms.values():
		if room.lamp == null:
			continue
		match candidate:
			Candidate.S1_AREA:
				_use_area_light(room)
			Candidate.S3_VOXEL:
				for piece in room.find_children("*", "MeshInstance3D", true, false):
					(piece as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
			Candidate.R1_PROBES:
				_add_probe(room)
			Candidate.BAD_WORLD_LAMPS:
				_stray_lamps[room.lamp] = room.lamp.global_transform
			Candidate.BAD_LEAKY_LAMPS:
				room.lamp.light.omni_range = LEAKY_REACH
				room.lamp.light.light_cull_mask = 0xFFFFF


## Called when a turn has ended.
func after_turn() -> void:
	if candidate == Candidate.S2B_SDFGI_REBUILT:
		# The only way the docs give to make it look again.
		_rig.environment.sdfgi_enabled = false
		await get_tree().process_frame
		_rig.environment.sdfgi_enabled = true


func _process(_delta: float) -> void:
	for lamp: RoomLamp in _stray_lamps:
		if is_instance_valid(lamp):
			lamp.global_transform = _stray_lamps[lamp]
	if candidate == Candidate.BAD_WOBBLE:
		_wobble_up = not _wobble_up
		for room: RoomView in _rooms.values():
			if is_instance_valid(room) and room.lamp != null:
				room.lamp.light.light_energy = LAMP_ENERGY * (1.0 + (WOBBLE if _wobble_up else -WOBBLE))


func _use_area_light(room: RoomView) -> void:
	room.lamp.light.visible = false
	var area := AreaLight3D.new()
	area.area_size = Vector2(RoomLamp.TUBE_LENGTH, 0.3)
	area.area_range = RoomLamp.REACH
	area.light_energy = LAMP_ENERGY
	area.light_color = room.lamp.light.light_color
	area.light_cull_mask = room.lamp.light.light_cull_mask
	area.shadow_enabled = false
	room.lamp.add_child(area)
	var toward := room.lamp.light.position.normalized()
	area.look_at_from_position(toward * 2.2, Vector3.ZERO, toward.cross(Vector3.UP))
	# The long side lies along the tube.
	area.rotate_object_local(Vector3.FORWARD, PI / 2.0)


func _add_probe(room: RoomView) -> void:
	var probe := ReflectionProbe.new()
	# Past the walls, and a thin margin, or the probe fades out where the walls are.
	probe.size = Vector3.ONE * (Layout.ROOM_SIZE + 0.3)
	probe.blend_distance = 0.05
	probe.interior = true
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	# The light is measured elsewhere: here only what surfaces reflect.
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	room.add_child(probe)


# --- the leak rig ------------------------------------------------------------------------

## Three rooms with plain walls, an open doorway between the dark one and its
## neighbour. Returns them by cell.
func build_leak_rig() -> Dictionary[Vector3i, RoomView]:
	var rig_rooms: Dictionary[Vector3i, RoomView] = {}
	for cell: Vector3i in [DARK, NEXT_DOOR, SAME_LAYER]:
		var room := RoomView.new(0, cell)
		add_child(room)
		room.position = Layout.cell_to_world(cell)
		room._lock_label.visible = false
		for face in room._faces:
			room._faces[face].mesh = KitMeshes.wall()
		rig_rooms[cell] = room
	rig_rooms[DARK]._faces["+x"].mesh = KitMeshes.door_frame()
	rig_rooms[NEXT_DOOR]._faces["-x"].mesh = KitMeshes.door_frame()
	return rig_rooms
