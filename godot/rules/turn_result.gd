class_name TurnResult
extends RefCounted
## What VaultTurn.play_turn() returns. GDScript has no exceptions, so an
## illegal move comes back as ok = false with the engine's message.

var ok: bool = false
var error_message: String = ""
var state: VaultState
## The vault after the player's action, before any guard responded.
var after_action: VaultState
## What happened, in order. The first entry is the player's own action.
var events: Array[String] = []


static func invalid(message: String) -> TurnResult:
	var result := TurnResult.new()
	result.error_message = message
	return result
