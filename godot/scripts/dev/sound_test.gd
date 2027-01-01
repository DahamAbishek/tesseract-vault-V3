extends Control
## Every cue with a play button, its bus and its gain, for listening. Run the
## scene from the editor (F6). Uses the volumes of the saved settings.

const MARGIN := 24
const WIDTHS: Array[float] = [190.0, 110.0, 90.0, 90.0, 560.0]


func _ready() -> void:
	if not DevGate.is_open():
		get_tree().quit()
		return
	theme = Hud.THEME
	AudioCues.apply_volumes(AppSettings.load_from(DataFolder.path_of(AppSettings.FILE)))
	var board := SoundBoard.new()
	add_child(board)
	var background := ColorRect.new()
	background.color = UiColors.INK
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	add_child(scroll)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	list.add_child(Screen.make_label("Sound test. The room tone plays all the time.", "Heading"))
	list.add_child(_row(["Cue", "Bus", "Gain", "Files", "Heard when"]))
	for cue in AudioCues.TABLE:
		var button := Button.new()
		button.text = cue
		button.pressed.connect(board.play.bind(cue))
		var row: Array = AudioCues.TABLE[cue]
		list.add_child(_row([button, row[1], "%.0f dB" % row[2], str((row[0] as Array).size()), ", ".join(_events_of(cue))]))


static func _events_of(cue: StringName) -> Array[String]:
	var events: Array[String] = []
	for event in AudioCues.EVENTS:
		if AudioCues.EVENTS[event] == cue:
			events.append(event.replace("_", " "))
	return events


static func _row(cells: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	for i in cells.size():
		var cell: Control = cells[i] if cells[i] is Control else Screen.make_label(str(cells[i]))
		cell.custom_minimum_size.x = WIDTHS[i]
		row.add_child(cell)
	return row
