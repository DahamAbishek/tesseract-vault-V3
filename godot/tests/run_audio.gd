extends AppStage
## Sounds: the buses, the files, the cue table, and which cue plays when.
## Nobody has listened to anything here:
##
##   godot --headless --path godot -s res://tests/run_audio.gd --fixed-fps 60 -- --deterministic --data-dir=<folder>

const SHORTEST := 0.02
const LONGEST := 2.0
const LONGEST_LOOP := 60.0
## -3 dBFS.
const LOUDEST := 0.708
const MANY_CUES := 200

## Three games of level 1, and what must be heard. Worked out from the golden
## files (events, doorways and guards' places), not from this code.
const WIN: Array[StringName] = [
	&"step_player", &"step_guard",
	&"turn_start", &"doors_shut", &"turn_settle", &"doors_open", &"step_guard",
	&"turn_start", &"doors_shut", &"turn_settle", &"doors_open", &"step_guard",
	&"step_player", &"step_guard",
	&"pick_gold", &"win", &"new_best",
]
const SUSPICION: Array[StringName] = [
	&"turn_start", &"doors_shut", &"turn_settle", &"doors_open", &"step_guard",
	&"step_player", &"step_guard", &"suspicious",
	&"turn_start", &"doors_shut", &"turn_settle", &"doors_open", &"step_guard", &"calm",
	&"step_guard",
]
const CAUGHT: Array[StringName] = [
	&"turn_start", &"doors_shut", &"turn_settle", &"doors_open", &"step_guard",
	&"step_player", &"alerted", &"arrest",
]

var _log := LogWatch.new()


func label() -> String:
	return "AUDIO"


func run() -> void:
	OS.add_logger(_log)
	_test_buses()
	_test_volumes()
	_test_files()
	_test_table()
	await open_app(Vector2i(640, 360))
	await _test_games()
	await _test_interface()
	await _test_players()
	await close_app()
	var problems := _log.take()
	check(problems.is_empty(), "problems in the log: %s" % [problems.slice(0, 3)])
	OS.remove_logger(_log)
	finish()


# --- buses and files ------------------------------------------------------------------------------

func _test_buses() -> void:
	check(AudioServer.bus_count == AudioCues.BUSES.size(), "there are %d buses" % AudioServer.bus_count)
	for bus in AudioCues.BUSES:
		var index := AudioServer.get_bus_index(bus)
		check(index >= 0, "there is no bus %s" % bus)
		if index > 0:
			check(AudioServer.get_bus_send(index) == AudioCues.MASTER, "%s goes to %s" % [bus, AudioServer.get_bus_send(index)])


func _test_volumes() -> void:
	var settings := AppSettings.new()
	for bus in AudioCues.VOLUME_SETTINGS:
		var index := AudioServer.get_bus_index(bus)
		var last := -1.0
		for percent in range(0, 101, 5):
			settings.change(AudioCues.VOLUME_SETTINGS[bus], percent / 100.0)
			AudioCues.apply_volumes(settings)
			var volume := AudioServer.get_bus_volume_linear(index)
			check(volume > last and absf(volume - percent / 100.0) < 0.001, "%s at %d%% is %.3f" % [bus, percent, volume])
			last = volume
	settings.mute = true
	AudioCues.apply_volumes(settings)
	check(AudioServer.is_bus_mute(0), "mute")
	AudioCues.apply_volumes(AppSettings.new())
	check(not AudioServer.is_bus_mute(0), "mute goes away again")


func _test_files() -> void:
	print("| Cue | Files | Bus | Gain | Seconds | Peak after gain |")
	for cue in AudioCues.TABLE:
		var row: Array = AudioCues.TABLE[cue]
		check(row[1] in AudioCues.BUSES, "%s is on a bus that does not exist" % cue)
		check(row[3] >= 1.0 and row[3] <= 1.1, "%s has a pitch spread of %.2f" % [cue, row[3]])
		var loudest := 0.0
		var seconds := 0.0
		for path in AudioCues.files_of(cue):
			var sound := load(path) as AudioStreamWAV
			check(sound != null, "%s does not load" % path)
			if sound == null:
				continue
			check(sound.format == AudioStreamWAV.FORMAT_16_BITS and sound.mix_rate == 44100, "%s is not 16-bit 44.1 kHz" % path)
			check((sound.loop_mode == AudioStreamWAV.LOOP_FORWARD) == (cue == AudioCues.ROOM_TONE), "%s loops, or does not, by mistake" % path)
			seconds = sound.get_length()
			check(seconds >= SHORTEST and seconds <= (LONGEST_LOOP if cue == AudioCues.ROOM_TONE else LONGEST), "%s lasts %.2f s" % [path, seconds])
			loudest = maxf(loudest, _peak(sound) * db_to_linear(row[2]))
			if cue == AudioCues.ROOM_TONE:
				_check_seam(sound)
		check(loudest > 0.01 and loudest <= LOUDEST, "%s peaks at %.3f" % [cue, loudest])
		print("| `%s` | %d | %s | %.0f dB | %.2f | %.1f dBFS |" % [cue, (row[0] as Array).size(), row[1], row[2], seconds, linear_to_db(loudest)])


static func _peak(sound: AudioStreamWAV) -> float:
	# Once: every look at `data` copies all of it.
	var data := sound.data
	var highest := 0
	for at in range(0, data.size(), 2):
		highest = maxi(highest, absi(data.decode_s16(at)))
	return highest / 32768.0


## Where the loop closes, the step must be no bigger than inside the sound.
func _check_seam(sound: AudioStreamWAV) -> void:
	var data := sound.data
	var biggest := 0
	for at in range(2, data.size(), 2):
		biggest = maxi(biggest, absi(data.decode_s16(at) - data.decode_s16(at - 2)))
	var seam := absi(data.decode_s16(0) - data.decode_s16(data.size() - 2))
	check(seam <= biggest, "the room tone jumps by %d where it loops, and by %d elsewhere" % [seam, biggest])


# --- the table ---------------------------------------------------------------------------------------

func _test_table() -> void:
	for event in AudioCues.EVENTS:
		var cue := AudioCues.EVENTS[event]
		check(cue == AudioCues.SILENT or AudioCues.TABLE.has(cue), "%s has a cue that is not in the table: %s" % [event, cue])
	for cue in AudioCues.TABLE:
		check(cue == AudioCues.ROOM_TONE or cue in AudioCues.EVENTS.values(), "nothing ever plays %s" % cue)
	for sentence in _sentences_in_rules() + _sentences_in_games():
		check(AudioCues.EVENTS.has(AudioCues.type_of(sentence)), "the rules can say '%s', and the table does not know it" % sentence)
	_check_event_names()


## Read from the source, so that a new sentence can't be forgotten.
func _sentences_in_rules() -> Array[String]:
	var found: Array[String] = []
	var pattern := RegEx.create_from_string("(?:_acted\\(\\w+, |events\\.append\\()\"([^\"]+)\"")
	for hit in pattern.search_all(FileAccess.get_file_as_string("res://rules/vault_turn.gd")):
		if "%s is now %s" in hit.get_string(1):
			for level: String in [VaultTypes.UNAWARE, VaultTypes.SUSPICIOUS, VaultTypes.ALERTED]:
				found.append("guard-a is now %s" % level)
		else:
			found.append(hit.get_string(1).replace("%s", "x").replace("%d", "1"))
	check(found.size() >= 10, "only %d sentences found in the rules" % found.size())
	return found


func _sentences_in_games() -> Array[String]:
	var found: Array[String] = []
	for level in range(1, 5):
		for game: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(GOLDEN % level))["games"]:
			for step: Dictionary in game["steps"]:
				if step["error"] == null:
					found.append_array(step["view"]["events"])
	return found


## Every event that the code announces is in the table, and the other way round.
func _check_event_names() -> void:
	var source := ""
	for path: String in ["res://scripts/vault_view.gd", "res://scripts/app/app.gd", "res://scripts/audio/sound_board.gd"]:
		source += FileAccess.get_file_as_string(path)
	var calls := RegEx.create_from_string("(?:_say|on_event|_ui_sound)\\(&\"(\\w+)\"").search_all(source)
	check(calls.size() >= 10, "only %d events found in the code" % calls.size())
	for call in calls:
		check(AudioCues.EVENTS.has(StringName(call.get_string(1))), "'%s' is announced, and the table does not know it" % call.get_string(1))
	for button_sound: StringName in App.BUTTON_SOUNDS.values():
		check(AudioCues.EVENTS.has(button_sound), "a button makes the sound '%s', and the table does not know it" % button_sound)
	var from_rules := AudioCues.SENTENCES.map(func(row: Array) -> StringName: return row[2])
	for event in AudioCues.EVENTS:
		check(event in from_rules or "&\"%s\"" % event in source, "nothing announces %s" % event)


# --- what is heard -----------------------------------------------------------------------------------------

func _test_games() -> void:
	SafeFile.remove(ScoreStore.path())
	app.scores.load_all()
	await _play(golden_moves(1, "suspicious guard calms down"))
	_check_heard(SUSPICION, "a suspicion that passes")
	# In the same game, which is still going on.
	app.sounds.played.clear()
	main.session.play(VaultMove.rotate("x", 9, true))
	await press(Main.TURN_CLOCKWISE)
	_check_heard([&"refused", &"refused"], "a refused move, and a turn without a layer")
	await _play(golden_moves(1, "loss: walked into a guard's room"))
	await reach(AppFlow.State.RESULT)
	_check_heard(CAUGHT, "an arrest")
	await _play(golden_moves(1, "full win, then a move after the end"))
	await reach(AppFlow.State.RESULT)
	_check_heard(WIN, "a first win")
	await _play(golden_moves(1, "full win, then a move after the end"))
	await reach(AppFlow.State.RESULT)
	_check_heard(WIN.slice(0, -1), "the same win again")
	# A run that is loaded goes through all its turns at once, in silence.
	app.saves.save("level-01", golden_moves(1, "suspicious guard calms down"), 4)
	app.sounds.played.clear()
	app.resume_level("level-01")
	await reach(AppFlow.State.PLAYING)
	_check_heard([], "loading a run")


func _play(moves: Array[VaultMove]) -> void:
	app.play_level("level-01")
	await reach(AppFlow.State.PLAYING)
	app.sounds.played.clear()
	for move in moves:
		main.session.play(move)
		await until_idle()


func _check_heard(wanted: Array[StringName], what: String) -> void:
	check(app.sounds.played == wanted, "%s sounds like %s" % [what, app.sounds.played])


func _test_interface() -> void:
	app.sounds.played.clear()
	await press(KEY_ESCAPE)
	await frames(2)
	_check_heard([&"pause_in"], "pausing")
	await press(KEY_ESCAPE)
	await frames(2)
	_check_heard([&"pause_in", &"pause_out"], "going on")
	await press(KEY_ESCAPE)
	await frames(2)
	app.sounds.played.clear()
	await press(KEY_DOWN)
	await frames(2)
	_check_heard([&"ui_hover"], "moving the highlight")
	app.sounds.played.clear()
	await click(button("Settings"))
	await frames(2)
	check(app.sounds.played[-1] == &"ui_click" and app.sounds.played.count(&"ui_click") == 1, "opening a screen sounds like %s" % [app.sounds.played])
	app.sounds.played.clear()
	await press(KEY_ESCAPE)
	await frames(2)
	_check_heard([&"ui_back"], "going back")
	app.sounds.played.clear()
	app._on_setting_changed("volume_sfx", 0.35)
	check(absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(AudioCues.SFX)) - 0.35) < 0.001, "the slider moves the bus")
	_check_heard([&"ui_click"], "changing a setting")


func _test_players() -> void:
	var nodes := app.sounds.get_child_count()
	for i in MANY_CUES:
		app.sounds.play(AudioCues.TABLE.keys()[i % AudioCues.TABLE.size()])
		check(app.sounds.voices_in_use() <= SoundBoard.VOICES, "%d sounds at once" % app.sounds.voices_in_use())
		if i % 20 == 0:
			await process_frame
	check(app.sounds.get_child_count() == nodes, "%d players are left behind" % (app.sounds.get_child_count() - nodes))
