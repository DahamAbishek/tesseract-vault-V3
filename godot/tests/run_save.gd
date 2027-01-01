extends AppStage
## Saves and scores: what goes in comes out, and nothing bad gets in:
##
##   godot --headless --path godot -s res://tests/run_save.gd --fixed-fps 60 -- --deterministic --data-dir=<folder>

const WIN := "full win, then a move after the end"
const FUZZ_ROUNDS := 500
const FUZZ_LIMIT_MS := 10000
## Every so many damaged saves also go through a real file. Not all: opening a
## file that was just written takes 10 ms here, and twice that on a busy disk.
const FUZZ_FILE_EVERY := 10
const FUZZ_SEED := 20270101
## What a save may take from the frame it happens in. High may use 10 ms a frame
## on average, and needs 4.
const SAVE_LIMIT_MS := 5.0
const LONG_RUN := 300

var _log := LogWatch.new()
var _saves := SaveStore.new()


func label() -> String:
	return "SAVE"


func run() -> void:
	if LaunchOptions.data_dir() == "":
		fail("run this with -- --data-dir=<a folder for tests>")
		finish()
		return
	OS.add_logger(_log)
	_test_round_trips()
	_test_wrong_saver()
	_test_refusals()
	_test_files()
	_test_fuzz()
	_test_scores()
	_test_speed()
	await _test_vault()
	await _test_app()
	var problems := _log.take()
	check(problems.is_empty(), "problems in the log: %s" % [problems.slice(0, 3)])
	OS.remove_logger(_log)
	finish()


static func _games(level: int) -> Array[Array]:
	var found: Array[Array] = []
	for game: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(GOLDEN % level))["games"]:
		var moves: Array[VaultMove] = []
		for step: Dictionary in game["steps"]:
			if step["error"] == null:
				moves.append(VaultMove.from_dict(step["move"]))
		found.append(moves)
	return found


static func _turns(moves: Array[VaultMove], level_id: String) -> int:
	return GameSession.replay(level_id, moves)[-1].state.turn_count


func _write(path: String, content: Variant) -> void:
	DataFolder.prepare(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(content if content is PackedByteArray else (content as String).to_utf8_buffer())


# --- saving and loading ------------------------------------------------------------------------------

## Every golden game, at every point along the way.
func _test_round_trips() -> void:
	for level in range(1, 5):
		var level_id := "level-%02d" % level
		for moves: Array[VaultMove] in _games(level):
			var live := GameSession.new()
			live.start_level_id(level_id)
			for i in moves.size() + 1:
				if live.view.state.status != VaultTypes.IN_PROGRESS:
					break
				check(_saves.save(level_id, live.moves, live.view.state.turn_count) == "", "%s: saved after %d moves" % [level_id, i])
				_check_loads(level_id, live)
				if i < moves.size():
					live.play(moves[i])
	_saves.discard("level-01")
	check(not _saves.has("level-01"), "a discarded run is gone, backup and all")


func _check_loads(level_id: String, live: GameSession) -> void:
	var run := SaveStore.new().load_run(level_id)
	check(run.problem == "", "%s is refused: %s" % [level_id, run.problem])
	var back := GameSession.new()
	check(back.resume(level_id, run.moves), "%s does not resume" % level_id)
	var difference := first_difference(live.view.state.to_dict(), back.view.state.to_dict())
	check(difference == "" and back.level_id() == level_id and back.moves.size() == live.moves.size(), "%s differs: %s" % [level_id, difference])


## A control: a saver that keeps the turn count but not the moves must be caught.
func _test_wrong_saver() -> void:
	var moves: Array[VaultMove] = golden_moves(1, WIN).slice(0, 3)
	var wrong := RunRecord.of("level-01", [] as Array[VaultMove], _turns(moves, "level-01"))
	wrong.replay()
	check(wrong.problem != "", "a save without its moves is accepted")
	# The same through the store, which must refuse to put it in place.
	_saves.save("level-01", moves, 3)
	check(_saves.save("level-01", [] as Array[VaultMove], 3) != "", "the store writes a save without its moves")
	check(SaveStore.new().load_run("level-01").moves.size() == 3, "the good save is still there")


func _test_refusals() -> void:
	var moves: Array[VaultMove] = golden_moves(1, WIN).slice(0, 3)
	var good := RunRecord.of("level-01", moves, 3).to_dict()
	var win := RunRecord.of("level-01", golden_moves(1, WIN), 5).to_dict()
	var step := {"action": "step", "direction": "+x"}
	var many: Array = []
	many.resize(RunRecord.MOST_MOVES + 1)
	many.fill({"action": "wait"})
	# What the file says, and a word its reason must have.
	var cases: Dictionary[String, Array] = {
		"empty": ["", "empty"], "not JSON": ["hello", "damaged"], "a list": ["[1, 2]", "damaged"], "nested too deep": ["[".repeat(5000), "damaged"],
		"cut short": [JSON.stringify(good).left(150), "damaged"], "binary": [PackedByteArray([1, 0, 255, 7]), "not text"],
		"not ascii": [JSON.stringify(good.merged({"note": "\u00e9"})), "not text"],
		"too big": [JSON.stringify(good) + " ".repeat(RunRecord.BIGGEST_FILE), "too big"],
		"a missing key": [_without(good, "moves"), "missing"], "no format": [_without(good, "format"), "format"],
		"format as text": [_with(good, "format", "1"), "format"], "format 0": [_with(good, "format", 0), "format"],
		"a newer format": [_with(good, "format", 2), "newer"], "moves as text": [_with(good, "moves", "step"), "type"],
		"turns as text": [_with(good, "turn_count", "3"), "type"], "half a turn": [_with(good, "turn_count", 2.5), "type"],
		"a move that is a number": [_with(good, "moves", [1]), "move 1"], "an unknown action": [_with(good, "moves", [{"action": "fly"}]), "move 1"],
		"a move with an extra key": [_with(good, "moves", [step.merged({"far": true})]), "move 1"],
		"a move without its direction": [_with(good, "moves", [{"action": "step"}]), "move 1"],
		"a layer that is not there": [_with(good, "moves", [{"action": "rotate", "axis": "x", "layer_index": 7, "clockwise": true}]), "move 1"],
		"a layer and a half": [_with(good, "moves", [{"action": "rotate", "axis": "x", "layer_index": 0.5, "clockwise": true}]), "move 1"],
		"a huge list": [_with(good, "moves", many), "too long"], "an unknown level": [_with(good, "level_id", "level-99"), "level"],
		"another level's save": [_with(good, "level_id", "level-02"), "another level"],
		"a changed level": [_with(good, "fingerprint", "0".repeat(64)), "changed"],
		"an illegal move at 3": [_with(good, "moves", good["moves"].slice(0, 2) + [{"action": "interact"}] + good["moves"].slice(2)), "Move"],
		"a wrong turn count": [_with(good, "turn_count", 4), "turn count"], "a finished run": [JSON.stringify(win), "over"],
		"a move after the end": [_with(win, "moves", win["moves"] + [{"action": "wait"}]), "Move 6"],
	}
	for what in cases:
		_saves.discard("level-01")
		_write(SaveStore.path_of("level-01"), cases[what][0])
		var run := _saves.load_run("level-01")
		check(run.problem != "" and (cases[what][1] as String).to_lower() in run.problem.to_lower(), "%s: '%s'" % [what, run.problem])
	_saves.discard("level-01")
	_write(SaveStore.path_of("level-01"), _with(good, "note", "hello"))
	check(_saves.load_run("level-01").problem == "", "an extra key does no harm")
	for odd: Array in [["", true], ["abc", true], ["abcd\n", true], ["abc\u00e9", false], ["abcde\u00e9f", false]]:
		check(SafeFile.is_plain((odd[0] as String).to_utf8_buffer()) == odd[1], "is_plain is wrong about '%s'" % odd[0])
	# The session itself is just as strict, and stays as it was.
	var session := GameSession.new()
	session.start_level_id("level-02")
	var before := session.view
	check(not session.resume("level-01", golden_moves(1, WIN) + ([VaultMove.wait()] as Array[VaultMove])), "the session resumes past the end")
	check(not session.resume("level-99", [] as Array[VaultMove]), "the session resumes an unknown level")
	check(session.view == before and session.level_id() == "level-02", "a refused run changes the session")


static func _with(good: Dictionary, key: String, value: Variant) -> String:
	return JSON.stringify(good.merged({key: value}, true))


static func _without(good: Dictionary, key: String) -> String:
	var less := good.duplicate()
	less.erase(key)
	return JSON.stringify(less)


## Crashes at every step of writing, and the backup.
func _test_files() -> void:
	var path := SaveStore.path_of("level-01")
	var older := JSON.stringify(RunRecord.of("level-01", golden_moves(1, WIN).slice(0, 1), 1).to_dict())
	var newer := JSON.stringify(RunRecord.of("level-01", golden_moves(1, WIN).slice(0, 2), 2).to_dict())
	# What a crash can leave: [the file, its backup, the temporary file], and the moves that must load. -1 is a refusal.
	var cases: Dictionary[String, Array] = {
		"a leftover temporary file": [older, null, "{\"form", 1], "the backup was just made": [null, older, newer, 1],
		"the file is damaged": ["{", older, null, 1], "both are good": [newer, older, null, 2],
		"both are damaged": ["{", "", null, -1], "only a temporary file": [null, null, newer, -1],
	}
	for what in cases:
		_saves.discard("level-01")
		for i in 3:
			if cases[what][i] != null:
				_write(path + ["", SafeFile.BACKUP, SafeFile.FRESH][i], cases[what][i])
		var run := _saves.load_run("level-01")
		check((run.moves.size() if run.problem == "" else -1) == cases[what][3], "%s: %d moves, '%s'" % [what, run.moves.size(), run.problem])
		# And saving works again afterwards.
		check(_saves.save("level-01", golden_moves(1, WIN).slice(0, 3), 3) == "", "%s: can't save afterwards" % what)
		check(_saves.load_run("level-01").moves.size() == 3 and not FileAccess.file_exists(path + SafeFile.FRESH), "%s: wrong afterwards" % what)
	# A write that fails its check must not touch what is there.
	var refuse := func(_text: String) -> String: return "no"
	check(SafeFile.write(path, older, refuse) != "" and _saves.load_run("level-01").moves.size() == 3, "a bad write replaces a good file")
	_write(DataFolder.path_of("blocked"), "a file, not a folder")
	check(SafeFile.write(DataFolder.path_of("blocked/x.json"), "{}", refuse) != "", "writing where it can't be done says so")


## Any damage at all gives a good run or a reason, quickly, and no crash.
func _test_fuzz() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = FUZZ_SEED
	var good := JSON.stringify(RunRecord.of("level-04", golden_moves(4, WIN).slice(0, 12), 12).to_dict()).to_ascii_buffer()
	var path := SaveStore.path_of("level-04")
	var loaded := 0
	var began := Time.get_ticks_msec()
	for i in FUZZ_ROUNDS:
		var bytes := good.duplicate()
		for _change in random.randi_range(1, 4):
			var at := random.randi_range(0, bytes.size() - 1)
			match random.randi_range(0, 2):
				0:
					bytes[at] = random.randi_range(0, 255)
				1:
					bytes.remove_at(at)
				2:
					bytes.insert(at, bytes[at])
		var run := SaveStore.judged("level-04", SafeFile.text_of(bytes))
		if i % FUZZ_FILE_EVERY == 0:
			_saves.discard("level-04")
			_write(path, bytes)
			check(_saves.load_run("level-04").problem == run.problem, "the file is judged differently from its text")
		if run.problem != "":
			continue
		loaded += 1
		check(GameSession.new().resume("level-04", run.moves), "an accepted save does not resume")
	var took := Time.get_ticks_msec() - began
	check(took < FUZZ_LIMIT_MS, "%d damaged saves took %d ms" % [FUZZ_ROUNDS, took])
	check(loaded < FUZZ_ROUNDS / 2, "%d of %d damaged saves were accepted" % [loaded, FUZZ_ROUNDS])
	print("SAVE fuzz: %d damaged files in %d ms, %d still good, %d refused" % [FUZZ_ROUNDS, took, loaded, FUZZ_ROUNDS - loaded])
	_saves.discard("level-04")


# --- scores --------------------------------------------------------------------------------------------

func _scores_from(text: String) -> ScoreStore:
	SafeFile.remove(ScoreStore.path())
	_write(ScoreStore.path(), text)
	var scores := ScoreStore.new()
	scores.load_all()
	return scores


func _test_scores() -> void:
	SafeFile.remove(ScoreStore.path())
	var quick := golden_moves(1, WIN)
	var slow: Array[VaultMove] = [VaultMove.rotate("y", 2, true), VaultMove.rotate("y", 2, false)]
	slow.append_array(quick)
	var slow_wins := GameSession.replay("level-01", slow)[-1].state.status == VaultTypes.WON
	check(slow_wins, "the slower way still wins")
	var scores := ScoreStore.new()
	scores.load_all()
	check(scores.best("level-01") == 0, "no best yet")
	check(scores.offer("level-01", slow, slow.size()) and scores.best("level-01") == slow.size(), "a first win is a best")
	check(scores.offer("level-01", quick, quick.size()) and scores.best("level-01") == quick.size(), "a better one replaces it")
	check(not scores.offer("level-01", quick, quick.size()), "a tie does not")
	check(not scores.offer("level-01", slow, slow.size()), "a worse one does not")
	check(not scores.offer("level-02", golden_moves(2, "loss: seen by a guard"), 5), "a loss is no score")
	check(not scores.offer("level-02", golden_moves(2, WIN), 1), "a lie about the turns is no score")
	scores.flush()
	var again := ScoreStore.new()
	again.load_all()
	check(again.best("level-01") == quick.size() and again.best("level-02") == 0, "the best is there the next time")

	var record := RunRecord.of("level-01", quick, quick.size()).to_dict()
	var other := RunRecord.of("level-02", golden_moves(2, WIN), golden_moves(2, WIN).size()).to_dict()
	var file := func(first: Variant) -> String:
		return JSON.stringify({"format": 1, "records": {"level-01": first, "level-02": other}})
	check(_scores_from(file.call(record)).best("level-01") == quick.size(), "a good file")
	var tampered: Dictionary[String, Variant] = {
		"fewer turns": record.merged({"turn_count": 1}, true), "other moves": record.merged({"moves": other["moves"]}, true),
		"a changed level": record.merged({"fingerprint": "x"}, true), "a number": 3, "another level": other,
		"a run that is not over": record.merged({"moves": record["moves"].slice(0, 2), "turn_count": 2}, true),
	}
	for what in tampered:
		var found := _scores_from(file.call(tampered[what]))
		check(found.best("level-01") == 0 and found.best("level-02") > 0, "%s: only that record goes" % what)
	for bad: String in ["", "{", "[]", "{\"format\": 1}", "{\"format\": 1, \"records\": 5}"]:
		check(_scores_from(bad)._best.is_empty(), "a bad score file '%s' gives no scores" % bad)
	var newer := "{\"format\": 9, \"records\": {}}"
	var locked := _scores_from(newer)
	locked.offer("level-01", quick, quick.size())
	locked.flush()
	check(SafeFile.read(ScoreStore.path(), 1000) == newer, "a newer game's scores are left alone")
	SafeFile.remove(ScoreStore.path())


# --- speed ----------------------------------------------------------------------------------------------

func _test_speed() -> void:
	var session := GameSession.new()
	session.start_level_id("level-01")
	var times := PackedFloat64Array()
	for i in LONG_RUN:
		# Back and forth in a corner of the vault, so that nobody is ever found.
		if not session.play(VaultMove.rotate("y", 2, i % 2 == 0)).ok or session.view.state.status != VaultTypes.IN_PROGRESS:
			break
		var began := Time.get_ticks_usec()
		_saves.save_later("level-01", session.moves, session.view.state.turn_count)
		times.append((Time.get_ticks_usec() - began) / 1000.0)
		# Sometimes the next move comes before the disk is done.
		if i % 3 == 0:
			_saves.flush()
	times.sort()
	@warning_ignore("integer_division")
	print("SAVE speed: %d saves, median %.1f ms, worst %.1f ms" % [times.size(), times[times.size() / 2], times[-1]])
	check(_saves.load_run("level-01").moves.size() == session.moves.size(), "the last of many quick saves is the one on the disk")
	check(times[-1] < SAVE_LIMIT_MS, "a save took %.1f ms" % times[-1])
	_saves.discard("level-01")


# --- on screen --------------------------------------------------------------------------------------------

## A loaded run must look like the same run played live, down to which lamp
## hangs in which room.
func _test_vault() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(2)
	for level in range(1, 5):
		var level_id := "level-%02d" % level
		for moves: Array[VaultMove] in [golden_moves(level, WIN).slice(0, -1), golden_moves(level, "suspicious guard calms down")]:
			main.session.start_level_id(level_id)
			for move in moves:
				main.session.play(move)
				await until_idle()
			var live := poses_of(main.vault_view)
			var state := main.session.view.state
			main.session.start_level_id("level-01")
			check(main.session.resume(level_id, moves), "%s resumes" % level_id)
			check(main.vault_view.pose_mismatch(state) == "", "%s: %s" % [level_id, main.vault_view.pose_mismatch(state)])
			var loaded := poses_of(main.vault_view)
			for thing: String in live:
				check(loaded.get(thing) == live[thing], "%s: %s is %s, not %s" % [level_id, thing, loaded.get(thing), live[thing]])
			# And it goes on from there.
			check(main.session.play(VaultMove.wait()).ok, "%s can be played on" % level_id)
			await until_idle()
			check(main.vault_view.pose_mismatch(main.session.view.state) == "", "%s: a snap after loading" % level_id)
	main.queue_free()
	await frames(2)


## When the app saves, and when it forgets.
func _test_app() -> void:
	for level_id in GameSession.level_ids():
		_saves.discard(level_id)
	await open_app(Vector2i(640, 360))
	check(app.saves.latest() == "", "the menu's scenery is not saved as a run")
	app.play_level("level-02")
	await reach(AppFlow.State.PLAYING)
	check(app.saves.load_run("level-02").problem == "", "saved at the start")
	main.session.play(VaultMove.wait())
	check(app.saves.load_run("level-02").turn_count == 1, "saved as soon as a move is accepted, not after its beat")
	main.session.play(VaultMove.rotate("x", 9, true))
	check(app.saves.load_run("level-02").turn_count == 1, "a refused move saves nothing new")
	await until_idle()
	app._play_next(-1)
	await reach(AppFlow.State.PLAYING)
	await create_timer(1.1).timeout
	main.session.play(VaultMove.wait())
	await until_idle()
	check(app.saves.latest() == "level-01", "Continue means the last one played, %s" % app.saves.latest())
	app._play_next(1)
	await reach(AppFlow.State.PLAYING)
	check(main.session.view.state.turn_count == 1, "going to a level with a saved run goes on with it")
	app._restart()
	await reach(AppFlow.State.PLAYING)
	check(app.saves.load_run("level-02").turn_count == 0 and not FileAccess.file_exists(SaveStore.path_of("level-02") + SafeFile.BACKUP), "a restart forgets the run")
	await _play_to_the_end(2, "loss: seen by a guard")
	check(not app.saves.has("level-02") and app.scores.best("level-02") == 0, "a loss ends the run")
	await _play_to_the_end(2, WIN)
	var result := app.screen(AppFlow.State.RESULT) as ResultScreen
	check(not app.saves.has("level-02") and app.scores.best("level-02") == golden_moves(2, WIN).size(), "a win ends the run and counts")
	check(result._new_best.visible, "the result says it is a new best")
	await _play_to_the_end(2, WIN)
	check(not result._new_best.visible, "the same again is no new best")
	_write(SaveStore.path_of("level-03"), "{")
	app.show_menu()
	await reach(AppFlow.State.MENU)
	app.resume_level("level-03")
	await frames(2)
	check(app.flow.state == AppFlow.State.LEVELS and button("Discard it and start over").is_visible_in_tree(), "a damaged run is explained")
	await close_app()


func _play_to_the_end(level: int, game: String) -> void:
	app.play_level("level-%02d" % level)
	await reach(AppFlow.State.PLAYING)
	main.vault_view.instant = true
	for move in golden_moves(level, game):
		main.session.play(move)
	main.vault_view.instant = false
	await reach(AppFlow.State.RESULT)
