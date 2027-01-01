class_name LookPreset
extends RefCounted
## Every number that makes up one look. The values below are Phase 2's look,
## so a preset only lists what it changes, and a plain LookPreset.new() is the
## hidden Flat tier that tests compare with.

var title := "Flat"

# --- the key light and the ambient light ---------------------------------------------

var background := Color(0.078, 0.086, 0.106)
var ambient_color := Color(0.9, 0.94, 1.0)
var ambient_energy := 0.75
## Share of the ambient light that comes from the HDRI instead of the colour.
var ambient_sky := 0.0
var key_color := Color(1.0, 0.96, 0.9)
var key_energy := 1.1
var key_shadows := true

# --- lamps, one per room ---------------------------------------------------------------

var lamps := false
var lamp_energy := 0.0
## Brightness of the tube itself. Above 1 it can glow.
var tube_energy := 1.0

# --- the kit shader --------------------------------------------------------------------

## Darkening toward the edges of every room, drawn in the room's own space.
var corner_shade := 0.0
