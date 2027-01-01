class_name LightingRig
extends Node3D
## All the light in the game. The key light is fixed to the world. Everything
## that belongs to a room is a child of that room's node.

var preset := LookPreset.new()
var environment := Environment.new()
var key := DirectionalLight3D.new()

var _world := WorldEnvironment.new()
var _vault: VaultView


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
	environment.background_mode = Environment.BG_COLOR
	environment.sky = preload("res://scenes/lighting/warehouse_sky.tres")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY


## Lights this vault from now on, also after it is rebuilt.
func attach(vault: VaultView) -> void:
	_vault = vault
	vault.rooms_built.connect(_light_rooms)


func apply(new_preset: LookPreset) -> void:
	preset = new_preset
	environment.background_color = preset.background
	environment.ambient_light_color = preset.ambient_color
	environment.ambient_light_energy = preset.ambient_energy
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if preset.ambient_sky > 0.0 \
			else Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = preset.ambient_sky
	key.light_color = preset.key_color
	key.light_energy = preset.key_energy
	key.shadow_enabled = preset.key_shadows
	KitMaterials.apply_look(preset)
	if _vault != null:
		_light_rooms()


func _light_rooms() -> void:
	for room: RoomView in _vault.rooms().values():
		room.set_lamp(preset.lamps, preset.lamp_energy, preset.tube_energy)
