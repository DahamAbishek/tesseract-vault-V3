class_name LookPreset
extends RefCounted
## Every number that makes up one look. The values below are Phase 2's look,
## so a preset only lists what it changes, and a plain LookPreset.new() is the
## hidden Flat tier that tests compare with.

var title := "Flat"

## What can be switched off on its own, and the numbers that belong to it.
const EFFECTS: Dictionary[String, Array] = {
	"lamps": ["lamps"],
	"exit and player light": ["exit_glow", "player_fill"],
	"people and icon backing": ["person_lift", "rim_boost", "icon_light", "icon_backing", "halo"],
	"wall profile": ["cross_light", "panel_opacity", "trim_opacity", "frame_opacity", "leaf_opacity", "cross_opacity",
			"edge_hold", "edge_light", "corner_shade"],
	"glow": ["glow"],
	"grade": ["grade"],
	"grain and vignette": ["grain", "vignette"],
	"haze": ["haze", "volumetric"],
	"dust": ["dust"],
	"antialiasing": ["msaa", "render_scale"],
}


## The same look with one effect back at Phase 2's values.
func without(effect: String) -> LookPreset:
	var copy := LookPreset.new()
	for property in get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["name"] not in EFFECTS[effect]:
			copy.set(property["name"], get(property["name"]))
	return copy

# --- the key light and the ambient light ---------------------------------------------

var background := Color(0.078, 0.086, 0.106)
var ambient_color := Color(0.9, 0.94, 1.0)
var ambient_energy := 0.75
## Share of the ambient light that comes from the HDRI instead of the colour.
var ambient_sky := 0.0
var key_color := Color(1.0, 0.96, 0.9)
var key_energy := 1.1
var key_shadows := true
## Brightness of what the HDRI reflects. It is light from outside the vault,
## the same in every room.
var sky_energy := 1.0

# --- lamps, one per room ---------------------------------------------------------------

var lamps := false
var lamp_energy := 0.0
## Brightness of the tube itself. Above 1 it can glow.
var tube_energy := 1.0
## A small green light in the exit room, and a soft one on the player.
var exit_glow := 0.0
var player_fill := 0.0
## Light of their own that the gold and the key give off.
var treasure_glow := 0.08
## Share of a person's own colour that shows without any light on them, so a
## dark uniform never sinks into a dark room.
var person_lift := 0.0
## Times the light along a person's outline.
var rim_boost := 1.0
## Times the brightness of a state icon. Keep it below GLOW_FROM. It makes up for
## the dark disc dimming the icon's edges, which brings amber and red closer.
var icon_light := 1.0
## How dark the disc behind a state icon is.
var icon_backing := 0.0
## How dark the soft patch behind people and treasure is.
var halo := 0.0

# --- the kit shader --------------------------------------------------------------------

## Darkening toward the edges of every room, drawn in the room's own space.
var corner_shade := 0.0
## How solid each part is as a near wall, a far wall and a floor.
var panel_opacity := Vector3(0.03, 0.34, 0.8)
var trim_opacity := Vector3(0.16, 0.6, 0.85)
var frame_opacity := Vector3(0.16, 0.7, 0.9)
var leaf_opacity := Vector3(0.05, 0.62, 0.85)
var cross_opacity := Vector3(0.14, 0.75, 0.9)
## Extra solidity of a near wall toward its edges, so a faded wall is a frame
## around its room and not a pane of smoky glass.
var edge_hold := 0.0
## A faint light along the edges of every room: what makes 27 boxes countable.
var edge_light := 0.0
## A faint light on the X of a closed door, so it is never lost in the dark.
var cross_light := 0.0

# --- after the picture is drawn ----------------------------------------------------------

## Bloom around whatever is brighter than GLOW_FROM.
var glow := 0.0
## Just above white. State colours and lit walls stay below it, tubes don't.
const GLOW_FROM := 1.15
## The colour table on or off. Its strength is set in tools/make_grade.gd.
var grade := false
## Most a pixel moves is half of this.
var grain := 0.0
var vignette := 0.0
## How far the back of the vault sinks into haze. In the kit's shader, so that
## people, icons and treasure are never hazed.
var haze := 0.0
var haze_color := Color(0.1, 0.13, 0.18)
## Density of real haze that catches the lamps. Each room holds its own, so the
## black around the vault stays black. For pictures only: see the Phase 3 report.
var volumetric := 0.0
var dust := false
var msaa := Viewport.MSAA_4X
## Above 1 draws more pixels than the screen has.
var render_scale := 1.0
