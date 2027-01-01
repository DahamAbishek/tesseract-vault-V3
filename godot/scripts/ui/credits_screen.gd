class_name CreditsScreen
extends Screen
## Who made what, from CreditsData.

const WIDTH := 760.0


func _init() -> void:
	super()
	_add_shade()
	var page := _add_dialog("Credits")
	var box := ScrollBox.new(true)
	box.accessibility_name = "List of credits"
	box.reserve = 240.0
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = WIDTH
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(list)
	page.add_child(box)
	page.add_child(HSeparator.new())
	_add_button(page, "Back", ControlsScreen.BACK).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_fill(list, load(CreditsData.PATH))


func _fill(list: VBoxContainer, credits: CreditsData) -> void:
	list.add_child(make_label("%s %s" % [AppInfo.title(), AppInfo.version()]))
	if AppInfo.AUTHOR != "":
		list.add_child(make_label("By %s" % AppInfo.AUTHOR))
	list.add_child(make_label("Made with Godot Engine (MIT), godotengine.org", "Small"))
	var kinds: Array[String] = []
	for entry in credits.entries:
		if entry["kind"] not in kinds:
			kinds.append(entry["kind"])
	for kind in kinds:
		list.add_child(make_label(kind, "Overline"))
		for entry in credits.entries:
			if entry["kind"] == kind:
				list.add_child(_wrapped(make_label("%s, %s" % [entry["name"], entry["author"]])))
				list.add_child(_wrapped(make_label("%s, %s" % [entry["licence"], entry["source"]], "Small")))


static func _wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
