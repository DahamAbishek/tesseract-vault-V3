extends SceneTree
## Writes resources/vault_theme.tres, the one Theme of the whole interface:
##
##   godot --headless --path godot -s res://tools/make_theme.gd
##
## Sizes are canvas units: pixels on a 1280x720 window, 1.5 pixels at 1080p.

const PATH := "res://resources/vault_theme.tres"
const BODY := preload("res://assets/fonts/barlow/Barlow-Regular.ttf")
const MEDIUM := preload("res://assets/fonts/barlow/Barlow-Medium.ttf")
const CONDENSED := preload("res://assets/fonts/barlow_condensed/BarlowCondensed-SemiBold.ttf")
const MONO := preload("res://assets/fonts/ibm_plex_mono/IBMPlexMono-Medium.ttf")

const TEXT_SIZE := 16
const SMALL_SIZE := 15
const PADDING := 12.0

var _theme := Theme.new()


func _init() -> void:
	_theme.default_font = BODY
	_theme.default_font_size = TEXT_SIZE
	_theme.set_color("font_color", "Label", UiColors.TEXT)
	_label("Title", _spaced(2), 62, UiColors.TEXT)
	_label("Heading", _spaced(1), 30, UiColors.TEXT)
	_label("Overline", _spaced(1), SMALL_SIZE, UiColors.DIM)
	_label("Small", BODY, SMALL_SIZE, UiColors.DIM)
	_label("Number", MONO, 34, UiColors.TEXT)
	_label("Figures", MONO, SMALL_SIZE, UiColors.TEXT)
	_panels()
	_buttons()
	_lines()
	quit(ResourceSaver.save(_theme, PATH))


func _spaced(pixels: int) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = CONDENSED
	font.spacing_glyph = pixels
	return font


func _label(variation: String, font: Font, size: int, color: Color) -> void:
	_theme.set_type_variation(variation, "Label")
	_theme.set_font("font", variation, font)
	_theme.set_font_size("font_size", variation, size)
	_theme.set_color("font_color", variation, color)


func _panels() -> void:
	_theme.set_stylebox("panel", "PanelContainer", _box(UiColors.PANEL, UiColors.LINE, 1, PADDING))
	_theme.set_type_variation("Dialog", "PanelContainer")
	_theme.set_stylebox("panel", "Dialog", _box(UiColors.PANEL, UiColors.LINE, 1, 28.0))
	# The rail's own padding depends on the window: see Hud.
	_theme.set_type_variation("Rail", "PanelContainer")
	_theme.set_stylebox("panel", "Rail", _box(UiColors.INK, UiColors.LINE, 0, 0.0))
	for gap: Array in [["VBoxContainer", 8], ["HBoxContainer", 10]]:
		_theme.set_constant("separation", gap[0], gap[1])


func _buttons() -> void:
	for type: String in ["Button", "OptionButton", "CheckButton"]:
		_theme.set_font("font", type, MEDIUM)
		_theme.set_font_size("font_size", type, 18)
		_theme.set_color("font_color", type, UiColors.TEXT)
		_theme.set_color("font_hover_color", type, UiColors.FOCUS)
		_theme.set_color("font_focus_color", type, UiColors.FOCUS)
		_theme.set_color("font_hover_pressed_color", type, UiColors.FOCUS)
		_theme.set_color("font_pressed_color", type, UiColors.FOCUS)
		_theme.set_color("font_disabled_color", type, UiColors.DISABLED)
		_theme.set_stylebox("normal", type, _box(UiColors.BUTTON, UiColors.LINE, 1, PADDING, 7.0))
		_theme.set_stylebox("hover", type, _box(UiColors.HOVER, UiColors.DIM, 1, PADDING, 7.0))
		_theme.set_stylebox("pressed", type, _box(Color(UiColors.FOCUS, 0.2), UiColors.FOCUS, 1, PADDING, 7.0))
		_theme.set_stylebox("disabled", type, _box(Color.TRANSPARENT, Color(UiColors.LINE, 0.15), 1, PADDING, 7.0))
		# Drawn over the others, so it is only an outline.
		_theme.set_stylebox("focus", type, _outline())
	_theme.set_stylebox("focus", "HSlider", _outline())
	_theme.set_stylebox("focus", "ScrollContainer", _outline())


func _lines() -> void:
	for side: Array in [["HSeparator", false], ["VSeparator", true]]:
		var line := StyleBoxLine.new()
		line.color = UiColors.LINE
		line.vertical = side[1]
		_theme.set_stylebox("separator", side[0], line)


func _box(fill: Color, line: Color, width: int, across: float, down: float = -1.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(width)
	box.content_margin_left = across
	box.content_margin_right = across
	box.content_margin_top = across if down < 0.0 else down
	box.content_margin_bottom = across if down < 0.0 else down
	return box


func _outline() -> StyleBoxFlat:
	var box := _box(Color.TRANSPARENT, UiColors.FOCUS, 2, 0.0)
	box.draw_center = false
	return box
