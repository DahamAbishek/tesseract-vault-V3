class_name CharacterMotion
extends RefCounted
## Which clip a person plays, and how. A pure mapping from what the rules and
## the beats say, with no nodes, so it can be tested without a screen.

enum Kind { IDLE, TRAVEL, CLIMB, TAKE, SUSPECT, ALARM, HOLD, HELD, WIN }

## Names as Godot imports them: it drops "_Loop" and sets the clip to loop.
const CLIP: Dictionary[Kind, StringName] = {
	Kind.IDLE: &"Idle",
	Kind.TRAVEL: &"Jog_Fwd",
	Kind.CLIMB: &"Jump",
	Kind.TAKE: &"PickUp_Table",
	Kind.SUSPECT: &"Idle_Torch",
	Kind.ALARM: &"Spell_Simple_Idle",
	Kind.HOLD: &"Push",
	Kind.HELD: &"Zombie_Idle",
	Kind.WIN: &"Yes",
}
## Seconds the take clip lasts at normal speed.
const TAKE_LENGTH := 0.8333
## Metres per second a jogging foot covers on the ground, measured on the
## mannequin at its own size (see docs/ANIMATIONS.md).
const JOG_SPEED := 5.916
## Cross-fade into each new clip. Beats are short, so this is too.
const BLEND := 0.12

var kind := Kind.IDLE
## Clip seconds per second. Unused when the distance drives the clip.
var rate := 1.0
## The clip moves with the ground covered instead of with time, so the feet
## keep up however the movement speeds up or slows down.
var by_distance := false


static func make(of_kind: Kind, at_rate: float = 1.0) -> CharacterMotion:
	var motion := CharacterMotion.new()
	motion.kind = of_kind
	motion.rate = at_rate
	motion.by_distance = of_kind == Kind.TRAVEL
	return motion


func clip() -> StringName:
	return CLIP[kind]


# --- between beats: from the state -------------------------------------------------

static func player_at_rest(status: String, arrested: bool) -> CharacterMotion:
	if arrested:
		return make(Kind.HELD)
	return make(Kind.WIN if status == VaultTypes.WON else Kind.IDLE)


static func guard_at_rest(detection: String, holds_player: bool) -> CharacterMotion:
	if holds_player:
		# One frozen moment of the push clip: arms out, and no pedalling legs.
		return make(Kind.HOLD, 0.0)
	match detection:
		VaultTypes.SUSPICIOUS:
			return make(Kind.SUSPECT)
		VaultTypes.ALERTED:
			return make(Kind.ALARM)
	return make(Kind.IDLE)


# --- during a beat -------------------------------------------------------------------

## Null means "carry on": riding along with a room, or not moving at all.
static func while_moving(from: Vector3i, to: Vector3i, riding: bool) -> CharacterMotion:
	if riding or from == to:
		return null
	return make(Kind.CLIMB if from.y != to.y else Kind.TRAVEL)


static func taking(beat_seconds: float) -> CharacterMotion:
	return make(Kind.TAKE, TAKE_LENGTH / beat_seconds)
