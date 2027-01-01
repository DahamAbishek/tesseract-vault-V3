extends AppStage
## Every screen at six window sizes, and the way through them with real input:
##
##   godot --path godot -s res://tests/run_ui.gd --fixed-fps 60 -- --deterministic --data-dir=<folder>
##
## Needs a screen, so no --headless. `--part=screens` and `--part=flow` run one
## half each, which can be done at the same time.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080),
		Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FULL_HD := Vector2i(1920, 1080)
const SAFE_SHARE := 0.02
const SMALLEST_TEXT := 14.0
const SMALLEST_TEXT_FULL_HD := 16.0
const TEXT_CONTRAST := 4.5
const OUTLINE_CONTRAST := 3.0
const CYCLES := 30
const MEMORY_GROWTH := 1.05
## Metres around a marker's middle.
const ICON_REACH := 0.6
const THING_REACH := 0.7
const VIEW_PITCHES: Array[float] = [-60.0, -30.0, 0.0, DEFAULT_PITCH, 60.0, 80.0]
## Written out again on purpose, by name.
const WAYS: Dictionary[String, String] = {
	"BOOT": "LOADING", "MENU": "LEVELS SETTINGS CONTROLS CREDITS LOADING", "LEVELS": "MENU LOADING",
	"SETTINGS": "MENU PAUSED", "CONTROLS": "MENU PAUSED", "CREDITS": "MENU", "LOADING": "MENU PLAYING",
	"PLAYING": "PAUSED RESULT LOADING", "PAUSED": "PLAYING SETTINGS CONTROLS LOADING", "RESULT": "LOADING",
}

var _log := LogWatch.new()


func label() -> String:
	return "UI"


func run() -> void:
	OS.add_logger(_log)
	var part := LaunchOptions.value_of("--part=", OS.get_cmdline_user_args())
	if part != "flow":
		await _test_screens()
	if part != "screens":
		await _test_flow()
	OS.remove_logger(_log)
	finish()


func _test_screens() -> void:
	for size in SIZES:
		await open_app(size)
		await _tour(size)
		await close_app()
		_check_log("at %s" % size)
	for size: Vector2i in [SIZES[0], SIZES[2]]:
		ui_scale = AppSettings.choices("ui_scale")[-1]
		await open_app(size)
		await _tour(size)
		await close_app()
		_check_log("at %s with a large interface" % size)
	ui_scale = 1.0


func _test_flow() -> void:
	_test_every_way()
	await open_app(SIZES[0], 0.05)
	await _test_play_through()
	await _test_escape()
	await _test_mouse()
	await _test_continue()
	_check_log("playing")
	await _test_cycles()
	await close_app()
	_check_log("leaving and coming back")


func _check_log(during: String) -> void:
	var problems := _log.take()
	check(problems.is_empty(), "%s: %d problems in the log, first: %s" % [during, problems.size(), problems.slice(0, 1)])


# --- the state machine ---------------------------------------------------------------------------

func _test_every_way() -> void:
	for from: String in AppFlow.State:
		for to: String in AppFlow.State:
			for opener: AppFlow.State in [AppFlow.State.MENU, AppFlow.State.PAUSED]:
				var flow := AppFlow.new()
				flow.state = AppFlow.State[from]
				flow.opener = opener
				var wanted := to in WAYS[from].split(" ")
				if from in ["SETTINGS", "CONTROLS"]:
					wanted = wanted and AppFlow.State[to] == opener
				var went := flow.go(AppFlow.State[to])
				check(went == wanted, "%s to %s is %s" % [from, to, "allowed" if went else "refused"])
				check(flow.state == AppFlow.State[to if wanted else from], "%s to %s ends somewhere else" % [from, to])


# --- every screen ------------------------------------------------------------------------------------

func _tour(size: Vector2i) -> void:
	await _check_screen(size, "menu")
	await _check_levels(size)
	for entry: String in ["Settings", "Controls", "Credits"]:
		await click(button(entry))
		await _check_screen(size, entry)
		await press(KEY_ESCAPE)
		check(app.flow.state == AppFlow.State.MENU and button(entry).has_focus(), "Escape leads from %s back to the menu" % entry)
	for level in 4:
		app.play_level("level-%02d" % (level + 1))
		await reach(AppFlow.State.PLAYING)
		_check_nothing_covered(size, level + 1)
	await _check_screen(size, "level 4")
	await _play("level-01", "suspicious guard calms down")
	await _check_screen(size, "playing")
	await press(KEY_ESCAPE)
	await _check_screen(size, "pause")
	await click(button("Restart"))
	await _check_screen(size, "question")
	await press(KEY_ESCAPE)
	for entry: String in ["Controls", "Settings"]:
		await click(button(entry))
		await _check_screen(size, entry + " in a game")
		await press(KEY_ESCAPE)
	
	for game: String in ["full win, then a move after the end", "loss: seen by a guard"]:
		await _play("level-01", game)
		await reach(AppFlow.State.RESULT)
		await _check_screen(size, "result")


func _card(level_id: String) -> LevelCard:
	return (app.screen(AppFlow.State.LEVELS) as LevelsScreen)._cards[level_id]


## With a run in progress, a won level, and a damaged save.
func _check_levels(size: Vector2i) -> void:
	# Runs from the last size would be found as backups.
	for level_id in GameSession.level_ids():
		app.saves.discard(level_id)
	app.scores.offer("level-01", golden_moves(1, "full win, then a move after the end"), 5)
	app.saves.save("level-02", [VaultMove.wait(), VaultMove.wait()] as Array[VaultMove], 2)
	SafeFile.write(SaveStore.path_of("level-03"), "oops", func(_text: String) -> String: return "")
	await click(button("Play"))
	await _check_screen(size, "levels")
	check("Completed" in _card("level-01")._state.text and _card("level-01")._best.text == "5", "level 1 is marked as won")
	check("At turn 2" in _card("level-02")._state.text and _card("level-04")._best.text == "-", "level 2 is marked as begun")
	await click(_card("level-02"))
	await _check_screen(size, "resume or restart")
	await press(KEY_ESCAPE)
	check(app.flow.state == AppFlow.State.LEVELS and _card("level-02").has_focus(), "Escape closes the question only")
	await click(_card("level-03"))
	await _check_screen(size, "a refused save")
	check(button("Discard it and start over").is_visible_in_tree(), "a damaged save can be discarded")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	for level_id in GameSession.level_ids():
		app.saves.discard(level_id)


func _play(level_id: String, game: String) -> void:
	app.play_level(level_id)
	await reach(AppFlow.State.PLAYING)
	# Only the last state matters here. The play-through below watches the beats.
	main.vault_view.instant = true
	for move in golden_moves(1, game):
		main.session.play(move)
		await until_idle()
	main.vault_view.instant = false
	await frames(2)


func _check_screen(size: Vector2i, what: String) -> void:
	await frames(3)
	var where := "%s at %dx%d" % [what, size.x, size.y]
	var surfaces: Array[Node] = []
	if main._hud.visible:
		surfaces.append(main._hud._root)
	var screen := app.screen(app.flow.state)
	if screen != null:
		surfaces.append(screen)
	for surface in surfaces:
		_check_layout(surface, size, where)
	if screen != null:
		await _check_focus(screen, where)


## Everything that shows something: text, buttons, drawings.
func _pieces(surface: Node) -> Array[Control]:
	var pieces: Array[Control] = []
	for node: Control in surface.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree():
			continue
		if node is Label and (node as Label).text != "" or node is BaseButton or node is Range or node is AxisGizmo or node is CoverIcon:
			pieces.append(node)
	return pieces


func _check_layout(surface: Node, size: Vector2i, where: String) -> void:
	var canvas := Rect2(Vector2.ZERO, view.size_2d_override)
	var safe := canvas.grow_individual(-canvas.size.x * SAFE_SHARE, -canvas.size.y * SAFE_SHARE, -canvas.size.x * SAFE_SHARE, -canvas.size.y * SAFE_SHARE)
	var pieces := _pieces(surface)
	check(pieces.size() > 1, "%s: nothing to see" % where)
	for i in pieces.size():
		var rect := pieces[i].get_global_rect()
		check(safe.encloses(rect) or _scrolled(pieces[i]), "%s: %s is too near the edge: %s" % [where, _name_of(pieces[i]), rect])
		for j in range(i + 1, pieces.size()):
			check(not rect.grow(-0.5).intersects(pieces[j].get_global_rect().grow(-0.5)) or _nested(pieces[i], pieces[j])
					or _scrolled(pieces[i]), "%s: %s and %s overlap" % [where, _name_of(pieces[i]), _name_of(pieces[j])])
		_check_text(pieces[i], size, where)
		if pieces[i].focus_mode == Control.FOCUS_ALL:
			var spoken := pieces[i].accessibility_name != "" or (pieces[i] is Button and (pieces[i] as Button).text != "")
			check(spoken, "%s: %s has no name for a screen reader" % [where, pieces[i].get_class()])


static func _nested(a: Control, b: Control) -> bool:
	return a.is_ancestor_of(b) or b.is_ancestor_of(a)


## Lists that scroll may run past their own edge.
static func _scrolled(piece: Control) -> bool:
	var above := piece.get_parent()
	while above != null:
		if above is ScrollContainer:
			return true
		above = above.get_parent()
	return false


static func _name_of(piece: Control) -> String:
	return "'%s'" % piece.get("text") if piece.get("text") else str(piece.get_class())


func _check_text(piece: Control, size: Vector2i, where: String) -> void:
	if not (piece is Label or piece is Button):
		return
	var pixels := piece.get_theme_font_size("font_size") * ui_scale_of(size)
	var least := SMALLEST_TEXT_FULL_HD if size == FULL_HD else SMALLEST_TEXT
	check(pixels >= least, "%s: %s is %.1f pixels tall" % [where, _name_of(piece), pixels])
	if piece is Label:
		var label_piece := piece as Label
		check(label_piece.get_visible_line_count() >= label_piece.get_line_count(), "%s: %s is cut off" % [where, _name_of(piece)])
	if piece is BaseButton and (piece as BaseButton).disabled:
		return
	var behind := _behind(piece)
	check(contrast(piece.get_theme_color("font_color"), behind) >= TEXT_CONTRAST,
			"%s: %s has a contrast of %.1f" % [where, _name_of(piece), contrast(piece.get_theme_color("font_color"), behind)])
	if piece is Button:
		var outline := piece.get_theme_stylebox("focus") as StyleBoxFlat
		check(contrast(outline.border_color, behind) >= OUTLINE_CONTRAST, "%s: the focus outline of %s is too weak" % [where, _name_of(piece)])


## The colour behind a piece in the worst case: pure white showing through.
func _behind(piece: Control) -> Color:
	var layers: Array[Color] = []
	var at: Node = piece
	while at is Control:
		if at is PanelContainer:
			layers.push_front(((at as Control).get_theme_stylebox("panel") as StyleBoxFlat).bg_color)
		elif at is Button:
			layers.push_front((at.get_theme_stylebox("normal") as StyleBoxFlat).bg_color)
		at = at.get_parent()
	var behind := Color.WHITE
	for layer in layers:
		behind = behind.blend(layer)
	return behind


static func contrast(a: Color, b: Color) -> float:
	var one := b.blend(a).srgb_to_linear()
	var other := b.srgb_to_linear()
	var bright := 0.2126 * one.r + 0.7152 * one.g + 0.0722 * one.b
	var dark := 0.2126 * other.r + 0.7152 * other.g + 0.0722 * other.b
	return (maxf(bright, dark) + 0.05) / (minf(bright, dark) + 0.05)


## Tab must visit every control that can be used, and come round again.
func _check_focus(screen: Screen, where: String) -> void:
	var wanted := _pieces(screen).filter(func(piece: Control) -> bool: return Screen._usable(piece))
	check(screen.is_ancestor_of(view.gui_get_focus_owner()) if view.gui_get_focus_owner() != null else false, "%s: nothing has the focus" % where)
	var visited: Dictionary[Control, bool] = {}
	for _i in wanted.size() + 1:
		var here := view.gui_get_focus_owner()
		if here != null:
			visited[here] = true
		await press(KEY_TAB)
	for piece: Control in wanted:
		check(visited.has(piece), "%s: the keyboard can't reach %s" % [where, _name_of(piece)])


# --- the picture stays free -----------------------------------------------------------------------------

func _check_nothing_covered(size: Vector2i, level: int) -> void:
	var covers := _pieces(main._hud._root) + (main._hud._rails as Array)
	for yaw in range(-175, 181, 10):
		for pitch in (VIEW_PITCHES if yaw % 30 == 5 else [DEFAULT_PITCH] as Array[float]):
			look(yaw, pitch)
			_check_markers(covers, "level %d at %s from %d, %d" % [level, size, yaw, pitch])
	look_default()
	_check_markers(covers, "level %d at %s, default view" % [level, size])


func _check_markers(covers: Array, where: String) -> void:
	var markers := _markers()
	for what in markers:
		var hidden := covers.any(func(cover: Control) -> bool: return cover.get_global_rect().intersects(markers[what]))
		check(not hidden, "%s: the HUD covers the %s" % [where, what])


func _markers() -> Dictionary[String, Rect2]:
	var found: Dictionary[String, Rect2] = {}
	var vault := main.vault_view
	for i in vault.people().size():
		var feet := vault.people()[i].global_position
		found["person %d" % i] = _around(feet + Vector3.UP * Layout.FIGURE_HEIGHT / 2.0, Layout.FIGURE_HEIGHT / 2.0)
		found["icon %d" % i] = _around(feet + Vector3.UP * Layout.ICON_HEIGHT, ICON_REACH)
	for item: Node3D in [vault._gold, vault._key]:
		if item.visible:
			found["gold" if item == vault._gold else "key"] = _around(item.global_position, THING_REACH)
	for child: Node3D in vault._exit.get_children():
		found["exit " + child.get_class()] = _around(child.global_position, ICON_REACH)
	return found


func _around(point: Vector3, reach: float) -> Rect2:
	var middle := main.camera.unproject_position(point)
	var side := main.camera.unproject_position(point + main.camera.global_basis.x * reach)
	return Rect2(middle, Vector2.ZERO).grow(middle.distance_to(side))


# --- playing ------------------------------------------------------------------------------------------

## Start, menu, play, win, next level, lose, retry, pause, and back to the menu.
func _test_play_through() -> void:
	main.vault_view.beat_ended.connect(_on_beat_ended)
	check(app.flow.state == AppFlow.State.MENU, "the app starts at the menu")
	check(not main._hud.visible, "the menu has no HUD")
	var turn := main.session.view.state.turn_count
	await press(KEY_E)
	await press(KEY_SPACE if view.gui_get_focus_owner() == null else KEY_G)
	check(main.session.view.state.turn_count == turn, "the menu plays no turns")
	await _start_first_level()
	await _play_keys(1, "full win, then a move after the end")
	check(app.flow.state == AppFlow.State.PLAYING, "no result before the last beat is over")
	await reach(AppFlow.State.RESULT)
	check(main.session.view.state.status == VaultTypes.WON, "the run is won")
	await press(KEY_ENTER)
	await reach(AppFlow.State.PLAYING)
	check(main.session.level_id() == "level-02", "Next level leads to %s" % main.session.level_id())
	await _play_keys(2, "loss: seen by a guard")
	check(main.vault_view.arrest_progress == 1.0, "the arrest plays out before the result")
	await reach(AppFlow.State.RESULT)
	check(main.session.view.state.status == VaultTypes.LOST, "the run is lost")
	await press(KEY_ENTER)
	await reach(AppFlow.State.PLAYING)
	check(main.session.level_id() == "level-02" and main.session.view.state.turn_count == 0, "Try again starts the same level over")


func _start_first_level() -> void:
	await click(button("Play"))
	check(app.flow.state == AppFlow.State.LEVELS, "Play opens the level select")
	await click(_card("level-01"))
	if app.flow.state == AppFlow.State.LEVELS:
		await click(button("Start over"))
	await reach(AppFlow.State.PLAYING)
	check(main.session.level_id() == "level-01", "the first card starts %s" % main.session.level_id())


func _play_keys(level: int, game: String) -> void:
	var moves := golden_moves(level, game)
	for i in moves.size():
		await press_move(moves[i])
		if i < moves.size() - 1:
			await until_idle()
	while main.busy:
		check(app.flow.state == AppFlow.State.PLAYING, "a result during a beat")
		await process_frame


func _on_beat_ended(target: VaultState) -> void:
	var mismatch := main.vault_view.pose_mismatch(target)
	check(mismatch == "", "end of a beat: %s" % mismatch)


func _test_escape() -> void:
	await press(Main.WAIT)
	# In the middle of the beat.
	await press(KEY_ESCAPE)
	check(app.flow.state == AppFlow.State.PAUSED, "Escape pauses, also during a beat")
	await until_idle()
	var turn := main.session.view.state.turn_count
	await press(Main.GRAB)
	await press(Main.STEP_KEYS.keys()[0])
	check(main.session.view.state.turn_count == turn, "the game ignores its keys while paused")
	await press(KEY_ESCAPE)
	check(app.flow.state == AppFlow.State.PLAYING, "Escape resumes")
	await press(Main.RESTART)
	check(app.flow.state == AppFlow.State.PAUSED and button("Keep playing").has_focus(), "T asks before it restarts")
	await press(KEY_ESCAPE)
	check(app.flow.state == AppFlow.State.PAUSED and button("Resume").has_focus(), "Escape closes the question only")
	await click(button("Controls"))
	check(app.flow.state == AppFlow.State.CONTROLS, "the controls open")
	await press(KEY_ESCAPE)
	check(app.flow.state == AppFlow.State.PAUSED and button("Controls").has_focus(), "Escape goes back to where it was")
	await click(button("Quit to menu"))
	# Too late: these must change nothing.
	await press(KEY_ESCAPE)
	await press(KEY_ENTER)
	await reach(AppFlow.State.MENU)
	await press(KEY_ESCAPE)
	check(app.flow.state == AppFlow.State.MENU, "Escape does nothing at the menu")


## Dragging and the wheel turn the camera in play, and only there.
func _test_mouse() -> void:
	await _drag()
	check(main.orbit.target_yaw == Layout.ORBIT_YAW, "dragging at the menu turns nothing")
	await _start_first_level()
	await _drag()
	check(main.orbit.target_yaw != Layout.ORBIT_YAW, "dragging turns the view")
	await press(KEY_ESCAPE)
	await click(button("Quit to menu"))
	await reach(AppFlow.State.MENU)
	check(main.orbit.yaw == Layout.ORBIT_YAW, "the menu has its own view again")


## Quit to the menu in the middle, come back, and find everything as it was.
func _test_continue() -> void:
	await _start_first_level()
	for move in golden_moves(1, "suspicious guard calms down").slice(0, 3):
		await press_move(move)
		await until_idle()
	var state := main.session.view.to_dict()
	var poses := poses_of(main.vault_view)
	await press(KEY_ESCAPE)
	await click(button("Quit to menu"))
	await reach(AppFlow.State.MENU)
	check(button("Continue").has_focus(), "the menu offers to continue")
	# As if the game had been closed in between.
	await close_app()
	await open_app(SIZES[0], 0.05)
	await press(KEY_ENTER)
	await reach(AppFlow.State.PLAYING)
	check(first_difference(state, main.session.view.to_dict()) in ["", ".events"] or _same_state(state), "Continue finds the same position")
	check(poses_of(main.vault_view) == poses, "Continue finds every room, door and person where they were")
	# And it can be played on, to a best score.
	await press(Main.RESTART)
	await click(button("Restart"))
	await reach(AppFlow.State.PLAYING)
	main.vault_view.beat_ended.connect(_on_beat_ended)
	await _play_keys(1, "full win, then a move after the end")
	await reach(AppFlow.State.RESULT)
	var result := app.screen(AppFlow.State.RESULT) as ResultScreen
	check(result._best.text == "5", "the result shows the best, %s" % result._best.text)
	check(not app.saves.has("level-01"), "a finished run is not kept")
	await click(button("Quit to menu"))
	await reach(AppFlow.State.MENU)


func _same_state(state: Dictionary) -> bool:
	return first_difference(state["state"], main.session.view.to_dict()["state"]) == ""


func _drag() -> void:
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = Vector2(view.size) * Vector2(0.6, 0.5)
	motion.relative = Vector2(60, 0)
	view.push_input(motion)
	await process_frame


## Menu, level, menu: nothing may pile up.
func _test_cycles() -> void:
	app.fade_seconds = 0.0
	var before := {}
	# The first rounds fill caches.
	for cycle in CYCLES + 2:
		if cycle == 2:
			before = _usage()
		app.play_level("level-%02d" % (cycle % 4 + 1))
		await reach(AppFlow.State.PLAYING)
		app.show_menu()
		await reach(AppFlow.State.MENU)
	var after := _usage()
	check(after["nodes"] == before["nodes"], "%d nodes became %d" % [before["nodes"], after["nodes"]])
	check(after["orphans"] == before["orphans"], "%d orphans became %d" % [before["orphans"], after["orphans"]])
	check(after["memory"] <= before["memory"] * MEMORY_GROWTH, "video memory grew from %d to %d" % [before["memory"], after["memory"]])


static func _usage() -> Dictionary:
	return {
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"memory": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
	}
