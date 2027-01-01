class_name LookPresets
extends RefCounted
## The looks of the quality tiers. All four are the same picture; the cheaper
## ones leave things out. Flat is Phase 2's look, which tests compare with.

const FLAT := "flat"
const LOW := "low"
const MEDIUM := "medium"
const HIGH := "high"
const CINEMATIC := "cinematic"


static func by_name(tier: String) -> LookPreset:
	match tier:
		FLAT:
			return LookPreset.new()
		_:
			return _vault()


## Cool and dim around, warm lamps inside.
static func _vault() -> LookPreset:
	var look := LookPreset.new()
	look.title = "Vault"
	look.background = Color(0.042, 0.048, 0.062)
	# Dark, but never black: the shape of every room must survive without its lamp.
	look.ambient_color = Color(0.62, 0.76, 1.0)
	look.ambient_energy = 0.34
	# Only enough for the people's shadows to ground them.
	look.key_color = Color(0.78, 0.87, 1.0)
	look.key_energy = 0.45
	look.sky_energy = 0.5
	look.lamps = true
	look.lamp_energy = 4.6
	look.treasure_glow = 0.45
	look.tube_energy = 1.5
	look.exit_glow = 1.2
	look.player_fill = 1.6
	look.person_lift = 0.5
	look.corner_shade = 0.35
	# Far walls are concrete again, near ones a frame around their room.
	look.panel_opacity = Vector3(0.02, 0.62, 0.9)
	look.trim_opacity = Vector3(0.3, 0.8, 0.92)
	look.frame_opacity = Vector3(0.3, 0.85, 0.95)
	look.leaf_opacity = Vector3(0.2, 0.85, 0.94)
	look.cross_opacity = Vector3(0.5, 0.95, 0.97)
	look.edge_hold = 0.14
	look.edge_light = 0.05
	return look
