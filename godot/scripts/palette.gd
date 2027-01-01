class_name Palette
extends RefCounted
## Colours that carry meaning. The vault (see KitMaterials) stays desaturated, and saturated colour is kept
## for meaning (GDD sec 3).

## Painted marks, by the floor a room starts on. Muted, because bright colour
## is kept for guards, treasure and the exit.
const ROOM_MARK: Array[Color] = [Color("#00000000"), Color("#8a5f4d"), Color("#4c6c70")]
const EXIT := Color("#4fdc86")
const HIGHLIGHT := Color("#eef1f5")
const GOLD := Color("#ffc933")
const KEY := Color("#c58bff")
const BACKGROUND := Color("#14161b")

## Draw order over the see-through panels, which write no depth and would
## otherwise tint everything behind them. Higher is drawn later.
const ORDER_HALO := 1
const ORDER_MARK := 2
const ORDER_THING := 5
const ORDER_TEXT := 8
## The dark disc behind an icon covers text, never an icon.
const ORDER_PLATE := 9
const ORDER_ICON := 10

## Never the only cue: each state has its own icon shape too (Shapes.state_icon).
const STATE: Dictionary[String, Color] = {
	VaultTypes.UNAWARE: Color("#7f9cc4"),
	VaultTypes.SUSPICIOUS: Color("#ff8a1f"),
	VaultTypes.ALERTED: Color("#ff3b30"),
}


## Flat, always the exact colour given.
static func unlit(color: Color, order: int = ORDER_THING) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_draw_over_panels(material, order)
	return material


## Joins the see-through pass, after the panels. Solid things write depth, so
## they still hide each other. See-through ones don't, or they would cut holes
## in whatever is drawn after them.
static func _draw_over_panels(material: StandardMaterial3D, order: int) -> void:
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS if material.albedo_color.a == 1.0 \
			else BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.render_priority = order
	# What carries meaning is never hazed (only Cinematic has real haze).
	material.disable_fog = true


## Faces the camera and draws on top of everything, so a state is never hidden.
static func icon(color: Color) -> StandardMaterial3D:
	var material := unlit(color, ORDER_ICON)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.no_depth_test = true
	return material


static func lit(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	_draw_over_panels(material, ORDER_THING)
	return material


## For treasure: shiny, with a little light of its own so it never goes dark.
static func metal(color: Color) -> StandardMaterial3D:
	var material := lit(color)
	material.metallic = 0.45
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.08
	return material


## Text that always faces the camera and is never covered.
static func label(text: String, color: Color, font_size: int) -> Label3D:
	var text_label := Label3D.new()
	text_label.text = text
	text_label.font_size = font_size
	@warning_ignore("integer_division")
	text_label.outline_size = font_size / 4
	text_label.modulate = color
	text_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text_label.no_depth_test = true
	text_label.render_priority = ORDER_TEXT
	text_label.outline_render_priority = ORDER_TEXT - 1
	return text_label
