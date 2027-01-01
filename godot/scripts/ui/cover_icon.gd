class_name CoverIcon
extends Control
## A ring while nobody sees the player, a filled triangle once somebody does:
## two shapes, so the colour is never the only sign. Drawing only.

const SIZE := 16.0

var _danger := false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE + 4.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_danger(danger: bool) -> void:
	_danger = danger
	queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var reach := SIZE / 2.0
	if _danger:
		draw_colored_polygon([middle + Vector2(0, -reach), middle + Vector2(reach, reach * 0.8),
				middle + Vector2(-reach, reach * 0.8)], Palette.STATE[VaultTypes.SUSPICIOUS])
	else:
		draw_arc(middle, reach - 2.0, 0.0, TAU, 32, UiColors.DIM, 2.0, true)
