class_name RoomLamp
extends Node3D
## One room's own light: a tube along one of its edges, and a lamp beside it.
## A child of its room, so it turns with the room and can never be left behind.
##
## Nothing in the vault casts a shadow, so walls do not stop this light. What
## keeps it inside its room is measured out instead:
## - Rooms take turns between two layers, like a chessboard. The four to six
##   neighbours next door are always on the other layer. A quarter turn keeps
##   x + y + z even or odd, so a room never changes layer.
## - The nearest room on the same layer sits across an edge. REACH ends before it.

## People, things and connectors: lit by any lamp near enough.
const SHARED_LAYER := 1
const EVEN_LAYER := 2
const ODD_LAYER := 4
## From the room's centre toward the tube, along both of its axes. Off centre,
## so a lamp can never end up inside somebody standing in the middle.
const OFFSET := 0.7
## Just short of the nearest room on the same layer: sqrt(2) * (pitch - half a room - OFFSET).
const REACH := 3.75
## Softer than real light, so the pool reaches the walls.
const FALLOFF := 1.1
const TUBE_EDGE := 1.74
const TUBE_LENGTH := 2.4
const TUBE_WIDTH := 0.09
## One colour per starting floor, bottom to top: sodium, bulb and daylight. It
## stays with the room, like the painted marks (Palette.ROOM_MARK), so a room
## that has moved to another floor shows where it came from. Muted: strong
## colour is kept for meaning.
const FLOOR_COLOR: Array[Color] = [Color("#ffb67c"), Color("#f4e8d2"), Color("#b6d0f0")]
## One room in this many has a tired tube. Its light sags by this share, a few
## times a minute, never enough to look like a signal.
const TIRED_EVERY := 9
const SAG := 0.22
const SAG_SPEED := 2.3

## Stands still for tests and pictures.
static var is_still := Determinism.is_on()

var light := OmniLight3D.new()

var _tube := MeshInstance3D.new()
var _energy := 1.0
var _tube_energy := 1.0
var _seed := 0
var _time := 0.0


## `origin` is the cell the room starts in, and decides everything that
## differs from lamp to lamp.
func _init(origin: Vector3i) -> void:
	var toward := offset_of(origin) / OFFSET
	_seed = origin.x + 3 * origin.y + 9 * origin.z
	set_process(is_tired())
	var color := FLOOR_COLOR[origin.y]
	light.position = offset_of(origin)
	light.omni_range = REACH
	light.omni_attenuation = FALLOFF
	light.light_color = color
	# A hard highlight on every wall would compete with the state icons.
	light.light_specular = 0.3
	light.shadow_enabled = false
	light.light_cull_mask = SHARED_LAYER | layer_of(origin)
	add_child(light)

	_tube.mesh = BoxMesh.new()
	(_tube.mesh as BoxMesh).size = Vector3(TUBE_WIDTH, TUBE_WIDTH, TUBE_LENGTH)
	_tube.position = toward * TUBE_EDGE
	_tube.rotation.y = 0.0 if toward.x != 0.0 else PI / 2.0
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = color
	_tube.material_override = glass
	add_child(_tube)


## Toward one of the two ceiling edges that the default view looks at.
static func offset_of(origin: Vector3i) -> Vector3:
	return (Vector3.UP + (Vector3.LEFT if (origin.x + origin.z) % 2 == 0 else Vector3.FORWARD)) * OFFSET


static func layer_of(origin: Vector3i) -> int:
	return EVEN_LAYER if (origin.x + origin.y + origin.z) % 2 == 0 else ODD_LAYER


func set_energy(energy: float, tube_energy: float) -> void:
	_energy = energy
	_tube_energy = tube_energy
	_burn(1.0)


func is_tired() -> bool:
	return _seed % TIRED_EVERY == 4


func _process(delta: float) -> void:
	if not is_still:
		_time += delta
	_burn(brightness_at(_time + _seed) if not is_still else 1.0)


## Mostly 1. Three waves that seldom meet make the sags irregular.
static func brightness_at(time: float) -> float:
	var waves := sin(time * SAG_SPEED) * sin(time * SAG_SPEED * 2.7) * sin(time * SAG_SPEED * 0.31)
	return 1.0 - SAG * smoothstep(0.35, 0.8, waves)


func _burn(brightness: float) -> void:
	light.light_energy = _energy * brightness
	# Unshaded colours may go above 1: that is what makes a tube glow.
	var glass := _tube.material_override as StandardMaterial3D
	glass.albedo_color = Color(light.light_color * _tube_energy * brightness, 1.0)
