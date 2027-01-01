class_name ControlsScreen
extends Screen
## Every key on one page, written from the InputMap.

const BACK := &"back"
## The groups in each column, left to right.
const COLUMNS: Array[Array] = [[GameKeys.MOVES, GameKeys.GAME], [GameKeys.LAYERS], [GameKeys.VIEW]]
const MOUSE: Array[Array] = [["Drag", "Look around"], ["Wheel", "Zoom"]]


func _init() -> void:
	super()
	_add_shade()
	var page := _add_dialog("Controls")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	for groups in COLUMNS:
		var column := VBoxContainer.new()
		for group: String in groups:
			column.add_child(make_label(group, "Overline"))
			column.add_child(_list(group))
		columns.add_child(column)
	var box := ScrollBox.new(true)
	box.accessibility_name = "List of keys"
	box.add_child(columns)
	page.add_child(box)
	page.add_child(HSeparator.new())
	_add_button(page, "Back", BACK).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _list(group: String) -> GridContainer:
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 16)
	for row in GameKeys.table():
		if row[1] == group:
			_add_row(list, GameKeys.key_text(row[0]), row[2])
	if group == GameKeys.VIEW:
		for row in MOUSE:
			_add_row(list, row[0], row[1])
	return list


static func _add_row(list: GridContainer, key: String, what: String) -> void:
	list.add_child(make_label(key, "Figures"))
	list.add_child(make_label(what, "Small"))
