class_name FigureView
extends Node3D
## One person: a character, and an icon above its head. VaultView moves this
## node; everything the clips do happens below it. The origin is between the
## feet and +z is the way the person faces.

## How long the cue for a new state lasts. Calming down takes longer on
## purpose: the rules drop a guard back to unaware at once, and the player
## has to notice.
const ALARM_SECONDS := 0.6
const RELAX_SECONDS := 1.1
## Brightness of the light along the outline, per state.
const RIM: Dictionary[String, float] = {
	VaultTypes.UNAWARE: 0.7, VaultTypes.SUSPICIOUS: 1.5, VaultTypes.ALERTED: 2.2,
}
const PLAYER_RIM := 0.6
const FLASH := 6.0
const ICON_POP := 1.2

var model: CharacterModel
## Last state shown. Empty for the player.
var detection := ""

var _icon := MeshInstance3D.new()
var _icon_material: StandardMaterial3D
## Behind the icon. Fully clear in the Flat look.
var _backing := MeshInstance3D.new()
var _rim_boost := 1.0
var _icon_light := 1.0
var halo := Halo.new(Vector2(2.3, 3.0), Layout.FIGURE_HEIGHT / 2.0)
var _icon_scale := 1.0
var _color := Color.WHITE
var _rim := PLAYER_RIM
## The state being left, and how much of the cue is still to come (1..0).
var _old_icon: Mesh
var _old_color := Color.WHITE
var _cue := 0.0
var _relaxing := false


func _init(look: CharacterLook, color: Color, icon_mesh: Mesh) -> void:
	model = CharacterModel.new(look)
	add_child(model)
	_icon_material = Palette.icon(color)
	_icon.position.y = Layout.ICON_HEIGHT
	_icon.material_override = _icon_material
	_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icon.mesh = icon_mesh
	_color = color
	add_child(_icon)
	_backing.mesh = Shapes.backing()
	_backing.position.y = Layout.ICON_HEIGHT
	_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_backing.material_override = Palette.icon(Color(0.0, 0.0, 0.0, 0.0))
	(_backing.material_override as StandardMaterial3D).render_priority = Palette.ORDER_PLATE
	add_child(_backing)
	add_child(halo)
	_apply_cue()


static func for_guard(number: int, in_state: String) -> FigureView:
	var figure := FigureView.new(CharacterLook.guard(number), Palette.STATE[in_state], Shapes.state_icon(in_state))
	figure.show_detection(in_state, false)
	return figure


## Shape, colour and brightness change together, never colour alone. A change
## gets a cue if `animated`. Nothing here moves the person.
func show_detection(new_detection: String, animated: bool) -> void:
	if new_detection == detection:
		return
	_old_icon = _icon.mesh
	_old_color = _color
	_relaxing = new_detection == VaultTypes.UNAWARE
	_cue = 1.0 if animated else 0.0
	detection = new_detection
	_color = Palette.STATE[detection]
	_rim = RIM[detection]
	_icon.mesh = Shapes.state_icon(detection)
	_apply_cue()


func _process(delta: float) -> void:
	if _cue > 0.0:
		_cue = maxf(0.0, _cue - delta / (RELAX_SECONDS if _relaxing else ALARM_SECONDS))
		_apply_cue()


## Alarm: a flash, and the new icon pops. Relaxing: the old icon shrinks away
## first, then the ring grows while the light cools down.
func _apply_cue() -> void:
	var color := _color
	var size := 1.0
	if _relaxing and _cue > 0.0:
		var leaving := _cue > 0.5
		_icon.mesh = _old_icon if leaving else Shapes.state_icon(detection)
		size = maxf(0.05, _cue * 2.0 - 1.0 if leaving else 1.0 - _cue * 2.0)
		color = _color.lerp(_old_color, _cue)
	else:
		size += ICON_POP * _cue
	_icon_material.albedo_color = _lit_icon(color)
	_icon.scale = Vector3.ONE * size * _icon_scale
	_backing.scale = _icon.scale
	var flash := 0.0 if _relaxing else FLASH * _cue * _cue
	model.set_rim(Color(color, 1.0), _rim * _rim_boost + flash)


## The same hue with more light. Exactly the same colour at 1.
func _lit_icon(color: Color) -> Color:
	if _icon_light == 1.0:
		return color
	var lit := (color.srgb_to_linear() * _icon_light).linear_to_srgb()
	return Color(lit, color.a)


func set_look(preset: LookPreset) -> void:
	model.set_lift(preset.person_lift)
	_rim_boost = preset.rim_boost
	_icon_light = preset.icon_light
	(_backing.material_override as StandardMaterial3D).albedo_color = Color(0.01, 0.012, 0.018, preset.icon_backing)
	_backing.visible = preset.icon_backing > 0.0
	halo.visible = preset.halo > 0.0
	_apply_cue()


## Null keeps whatever is playing.
func play(motion: CharacterMotion) -> void:
	if motion != null:
		model.play(motion)


## Turns the body toward someone being held, `yaw` away from where the person
## officially faces. 0..1.
func set_reach(amount: float, yaw: float = 0.0) -> void:
	model.rotation.y = yaw * amount


func set_icon_scale(factor: float) -> void:
	_icon_scale = factor
	_apply_cue()
