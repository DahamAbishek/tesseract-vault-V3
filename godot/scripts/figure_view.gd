class_name FigureView
extends Node3D
## One person: a character, and an icon above its head. VaultView moves this
## node; everything the clips do happens below it. The origin is between the
## feet and +z is the way the person faces.

var model: CharacterModel

var _icon := MeshInstance3D.new()


func _init(look: CharacterLook, color: Color, icon_mesh: Mesh) -> void:
	model = CharacterModel.new(look)
	add_child(model)
	_icon.position.y = Layout.ICON_HEIGHT
	_icon.material_override = Palette.icon(color)
	_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_icon)
	set_look(color, icon_mesh)


## Shape and colour change together, never colour alone.
func set_look(color: Color, icon_mesh: Mesh) -> void:
	_icon.mesh = icon_mesh
	(_icon.material_override as StandardMaterial3D).albedo_color = color
	model.set_rim(color)


## Null keeps whatever is playing.
func play(motion: CharacterMotion) -> void:
	if motion != null:
		model.play(motion)


## Turns the body toward someone being held, `yaw` away from where the person
## officially faces. 0..1.
func set_reach(amount: float, yaw: float = 0.0) -> void:
	model.rotation.y = yaw * amount


func set_icon_scale(factor: float) -> void:
	_icon.scale = Vector3.ONE * factor
