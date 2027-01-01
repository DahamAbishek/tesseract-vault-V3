class_name LookPresets
extends RefCounted
## The looks of the quality tiers. All four are the same picture; the cheaper
## ones leave things out. Flat is Phase 2's look, which tests compare with.

const FLAT := "flat"
const LOW := "low"
const MEDIUM := "medium"
const HIGH := "high"
## Density of the haze in pictures. Any that can be seen at all pulls open
## doorways and walls closer together than READABILITY allows, so no tier that
## is played has it: see QualityManager.haze.
const PICTURE_HAZE := 0.03
const CINEMATIC := "cinematic"


static func by_name(tier: String) -> LookPreset:
	match tier:
		FLAT:
			return LookPreset.new()
		LOW:
			return _low()
		MEDIUM:
			return _medium()
		CINEMATIC:
			return _cinematic()
		_:
			return _high()


## Everything that carries meaning or mood, and nothing that only polishes it.
static func _low() -> LookPreset:
	var look := _vault("Low")
	look.key_shadows = false
	look.msaa = Viewport.MSAA_2X
	return look


static func _medium() -> LookPreset:
	var look := _vault("Medium")
	look.glow = 0.2
	return look


static func _high() -> LookPreset:
	var look := _medium()
	look.title = "High"
	look.grain = 0.015
	look.dust = true
	return look


## For pictures and video, with no budget.
static func _cinematic() -> LookPreset:
	var look := _high()
	look.title = "Cinematic"
	look.msaa = Viewport.MSAA_8X
	look.render_scale = 1.5
	return look


## Cool and dim around, warm lamps inside.
static func _vault(title: String) -> LookPreset:
	var look := LookPreset.new()
	look.title = title
	look.background = Color(0.05, 0.057, 0.073)
	# Dark, but never black: the shape of every room must survive without its lamp.
	look.ambient_color = Color(0.62, 0.76, 1.0)
	look.ambient_energy = 0.34
	# Only enough for the people's shadows to ground them.
	look.key_color = Color(0.78, 0.87, 1.0)
	look.key_energy = 0.45
	look.sky_energy = 0.5
	look.lamps = true
	look.lamp_energy = 5.5
	look.treasure_glow = 0.6
	look.tube_energy = 1.5
	look.exit_glow = 1.2
	look.player_fill = 1.6
	look.person_lift = 1.0
	look.rim_boost = 1.8
	look.icon_light = 1.13
	look.icon_backing = 0.97
	look.halo = 1.0
	look.corner_shade = 0.35
	# Far walls are concrete again, near ones a frame around their room.
	look.panel_opacity = Vector3(0.02, 0.62, 0.9)
	look.trim_opacity = Vector3(0.3, 0.8, 0.92)
	look.frame_opacity = Vector3(0.58, 0.95, 0.97)
	look.leaf_opacity = Vector3(0.24, 0.94, 0.95)
	look.cross_opacity = Vector3(0.5, 0.95, 0.97)
	look.edge_hold = 0.14
	look.edge_light = 0.05
	look.cross_light = 0.4
	look.grade = true
	look.vignette = 0.3
	look.haze = 0.12
	return look
