class_name FilmOverlay
extends CanvasLayer
## Grain and vignette. Sits between the 3D picture and the HUD, so neither
## ever touches a word the player has to read.

const SHADER := preload("res://scripts/look/film.gdshader")
const BELOW_HUD := -1
const SEEDS := 1000.0

var _sheet := ColorRect.new()
var _material := ShaderMaterial.new()


func _init() -> void:
	layer = BELOW_HUD
	_material.shader = SHADER
	_sheet.material = _material
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)


func apply(preset: LookPreset) -> void:
	visible = preset.grain > 0.0 or preset.vignette > 0.0
	set_process(visible and preset.grain > 0.0 and not Determinism.holds_still())
	_material.set_shader_parameter("grain", preset.grain)
	_material.set_shader_parameter("vignette", preset.vignette)


func _process(_delta: float) -> void:
	_material.set_shader_parameter("seed", randf() * SEEDS)
