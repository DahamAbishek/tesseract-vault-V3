class_name LightingRig
extends Node3D
## All the light in the game. The key light is fixed to the world. Everything
## that belongs to a room is a child of that room's node.

var preset := LookPreset.new()
var environment := Environment.new()
var key := DirectionalLight3D.new()

var _world := WorldEnvironment.new()
var _film := FilmOverlay.new()
var _vault: VaultView
## Green means the exit. It hangs low in the exit room, as a child of whichever
## room is there, and is out while a turn carries that room away.
var _exit_glow := OmniLight3D.new()
## The one light a person carries. It lights people only, so it can't make a
## room look watched or a door look open.
var _player_fill := OmniLight3D.new()

var _drift := 0.0

const GRADE := preload("res://assets/look/vault_grade/vault_grade.png")
const EXIT_GLOW_DROP := 1.1
const EXIT_GLOW_REACH := 2.8
const PLAYER_FILL_REACH := 2.4
## How far from the camera haze is worked out. Past the vault at the default view.
const HAZE_LENGTH := 64.0
## In front of the chest and a little above, in the player's own space.
const PLAYER_FILL_AT := Vector3(0.0, 1.9, 1.2)


func _init() -> void:
	_world.name = "WorldEnvironment"
	_world.environment = environment
	add_child(_world)
	key.name = "Key"
	# Over the viewer's shoulder at the default view, a little from the left.
	key.transform = Transform3D(Basis(Vector3(0.868243, 0.0, -0.496139), Vector3(-0.390567, 0.616592, -0.683553),
			Vector3(0.305888, 0.787283, 0.535356)), Vector3(4.0, 10.0, 7.0))
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 80.0
	add_child(key)
	add_child(_film)
	environment.background_mode = Environment.BG_COLOR
	environment.sky = preload("res://scenes/lighting/warehouse_sky.tres")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY


## Lights this vault from now on, also after it is rebuilt.
func attach(vault: VaultView) -> void:
	_vault = vault
	vault.rooms_built.connect(_light_rooms)
	vault.exit_room_changed.connect(_move_exit_glow)
	vault.rooms_leaving.connect(_move_exit_glow.bind(null))
	_exit_glow.light_color = Palette.EXIT
	_exit_glow.omni_range = EXIT_GLOW_REACH
	_exit_glow.light_specular = 0.0
	_player_fill.omni_range = PLAYER_FILL_REACH
	_player_fill.position = PLAYER_FILL_AT
	_player_fill.light_cull_mask = RoomLamp.SHARED_LAYER
	_player_fill.light_specular = 0.0


func apply(new_preset: LookPreset) -> void:
	preset = new_preset
	# The engine dims the background along with the sky.
	environment.background_color = (preset.background.srgb_to_linear() * (1.0 / preset.sky_energy)).linear_to_srgb()
	environment.ambient_light_color = preset.ambient_color
	environment.ambient_light_energy = preset.ambient_energy
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if preset.ambient_sky > 0.0 \
			else Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = preset.ambient_sky
	key.light_color = preset.key_color
	key.light_energy = preset.key_energy
	key.shadow_enabled = preset.key_shadows
	if environment.background_energy_multiplier != preset.sky_energy:
		environment.background_energy_multiplier = preset.sky_energy
		# The engine works out a sky's reflections once, at the energy of that
		# moment. Only a new sky makes it do so again.
		environment.sky = environment.sky.duplicate()
	KitMaterials.apply_look(preset)
	_film.apply(preset)
	_finish_picture()
	if _vault != null:
		_light_rooms()


func _finish_picture() -> void:
	# The others bend the guards' colours toward each other. Measured, see the report.
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.glow_enabled = preset.glow > 0.0
	environment.glow_intensity = preset.glow
	environment.glow_hdr_threshold = LookPreset.GLOW_FROM
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.adjustment_enabled = preset.grade
	environment.adjustment_color_correction = GRADE if preset.grade else null
	_set_volumetric(preset.volumetric)
	var viewport := get_viewport()
	viewport.msaa_3d = preset.msaa
	viewport.scaling_3d_scale = preset.render_scale


## Each room holds its own haze (RoomView.set_haze). This only switches it on.
func _set_volumetric(density: float) -> void:
	environment.volumetric_fog_enabled = density > 0.0
	# The air outside the rooms is clear, so the black around the vault stays.
	environment.volumetric_fog_density = 0.0
	environment.volumetric_fog_length = HAZE_LENGTH
	# It would smear turning rooms and depend on earlier frames.
	environment.volumetric_fog_temporal_reprojection_enabled = false
	environment.volumetric_fog_ambient_inject = 0.0


func _process(delta: float) -> void:
	if preset.dust and not Determinism.holds_still():
		_drift += delta
		RoomDust.shared_material().set_shader_parameter("drift", _drift)


func _light_rooms() -> void:
	for room: RoomView in _vault.rooms().values():
		room.set_dust(preset.dust)
		room.set_haze(preset.volumetric)
		room.set_lamp(preset.lamps, preset.lamp_energy, preset.tube_energy)
	for person in _vault.people():
		person.set_look(preset)
	Halo.shared_material().set_shader_parameter("strength", preset.halo)
	_vault.set_item_halos(preset.halo > 0.0)
	for treasure in _vault.treasures():
		treasure.emission_energy_multiplier = preset.treasure_glow
	_light_player()
	_move_exit_glow(_vault.exit_room())


func _light_player() -> void:
	_move(_player_fill, _vault.people()[0] if preset.player_fill > 0.0 else null)
	_player_fill.light_energy = preset.player_fill


## Lights that are not in use stay out of the scene altogether.
func _move(light: Light3D, to: Node3D) -> void:
	if light.get_parent() == to:
		return
	if light.get_parent() != null:
		light.get_parent().remove_child(light)
	if to != null:
		to.add_child(light)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_spare(_exit_glow)
		_free_spare(_player_fill)


## One that hangs on a room or a person goes with it, maybe already has.
static func _free_spare(light: Variant) -> void:
	if is_instance_valid(light) and (light as Node).get_parent() == null:
		(light as Node).free()


func _move_exit_glow(room: RoomView) -> void:
	_move(_exit_glow, room if preset.exit_glow > 0.0 else null)
	if _exit_glow.get_parent() == null:
		return
	# Down in the world, whichever way the room has been turned.
	_exit_glow.position = room.home.basis.inverse() * (Vector3.DOWN * EXIT_GLOW_DROP)
	_exit_glow.light_cull_mask = RoomLamp.SHARED_LAYER | RoomLamp.layer_of(room.origin)
	_exit_glow.light_energy = preset.exit_glow
