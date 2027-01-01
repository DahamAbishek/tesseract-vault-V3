class_name App
extends Node
## The program around the game: owns the one state machine (AppFlow), the
## screens, and the only instance of the game scene, which is also what the
## menu shows behind it. Nothing else changes screens.

const GAME := preload("res://scenes/main.tscn")
const SCREEN_LAYER := 10
const FADE_LAYER := 20
## Frames drawn while the picture is black. A new level's first frames are its slowest.
const BLACK_FRAMES := 3
## The level behind the menu.
const BACKDROP := "level-04"
## Moves the vault into the part of the window the menu leaves free, in metres.
const BACKDROP_SHIFT := -6.0
## Radians per second that the vault behind the menu turns.
const BACKDROP_SPEED := 0.06
## In a player's build. With the debug keys on, F11 changes the quality.
const FULLSCREEN := KEY_F11
const LOG_FOLDER := "user://logs"
## The sound of each button. Those not named here just click.
const BUTTON_SOUNDS: Dictionary[StringName, StringName] = {
	MenuScreen.CONTINUE: &"confirmed", LevelsScreen.PICKED: &"confirmed", LevelsScreen.RESUME: &"confirmed",
	LevelsScreen.START_OVER: &"confirmed", PauseScreen.RESTART: &"confirmed", ResultScreen.AGAIN: &"confirmed",
	ResultScreen.NEXT: &"confirmed", SettingsScreen.KEEP: &"confirmed",
	ControlsScreen.BACK: &"went_back", PauseScreen.KEEP: &"went_back", LevelsScreen.LEAVE: &"went_back",
	SettingsScreen.REVERT: &"went_back", PauseScreen.QUIT_TO_MENU: &"went_back",
}

var flow := AppFlow.new()
var settings: AppSettings
var saves := SaveStore.new()
var scores := ScoreStore.new()
var game: Main = GAME.instantiate()
var sounds := SoundBoard.new()
## Tests shorten these.
var fade_seconds := 0.25
## Between the end of the last beat and the result.
var result_delay := 0.7

var _screens: Dictionary[AppFlow.State, Screen] = {}
var _fade := ColorRect.new()
## Null when the app is not the window's own, as in most tests: then the window
## is not ours to change.
var _display: DisplayControl
## The window settings to go back to if nobody says "keep".
var _before: Dictionary[String, Variant] = {}
var _unsaved := false
## A level is being played, not shown behind the menu.
var _is_run := false
var _is_new_best := false
## The highlight moved, and nothing else has made a sound since.
var _hover_waits := false
var _tier_is_fixed := QualityManager.is_asked_for()


func _ready() -> void:
	if SelfTest.is_asked():
		DataFolder.use_scratch()
	game.in_app = true
	game.listening = false
	game.dev_keys = DevGate.is_open()
	settings = AppSettings.load_from(DataFolder.path_of(AppSettings.FILE))
	scores.load_all()
	if get_viewport() == get_window():
		_display = DisplayControl.new(get_window())
	add_child(game)
	add_child(sounds)
	sounds.follow(game)
	_add_screens()
	_add_fade()
	_apply_settings()
	flow.changed.connect(_on_flow_changed)
	game.turn_finished.connect(_on_turn_finished)
	game.session.game_started.connect(func(_view: GameView) -> void: _save_run())
	game.session.turn_played.connect(_on_turn_played)
	game.level_wanted.connect(_on_level_wanted)
	get_viewport().gui_focus_changed.connect(func(_control: Control) -> void: _hover_waits = true)
	_start()
	if SelfTest.is_asked():
		add_child(SelfTest.new(self))


func _start() -> void:
	game.show_hud(false)
	var asked := LaunchOptions.level()
	if asked != "" and not GameSession.knows(asked):
		push_warning("There is no level '%s'." % asked)
		asked = ""
	if asked != "":
		play_level(asked)
	else:
		show_menu()


func _add_screens() -> void:
	var layer := CanvasLayer.new()
	layer.layer = SCREEN_LAYER
	add_child(layer)
	_screens = {
		AppFlow.State.MENU: MenuScreen.new(),
		AppFlow.State.LEVELS: LevelsScreen.new(),
		AppFlow.State.SETTINGS: SettingsScreen.new(),
		AppFlow.State.CONTROLS: ControlsScreen.new(),
		AppFlow.State.CREDITS: CreditsScreen.new(),
		AppFlow.State.PAUSED: PauseScreen.new(),
		AppFlow.State.RESULT: ResultScreen.new(),
	}
	for state in _screens:
		layer.add_child(_screens[state])
		_screens[state].chosen.connect(_on_chosen)
	(_screens[AppFlow.State.SETTINGS] as SettingsScreen).changed.connect(_on_setting_changed)
	(_screens[AppFlow.State.LEVELS] as LevelsScreen).level_picked.connect(_on_level_picked)


func _add_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = FADE_LAYER
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	add_child(layer)


func screen(state: AppFlow.State) -> Screen:
	return _screens.get(state)


# --- settings ---------------------------------------------------------------------------------

func _apply_settings() -> void:
	game.orbit_speed = settings.orbit_speed
	game.zoom_speed = settings.zoom_speed
	game.vault_view.pace = AppSettings.PACES[settings.pace]
	if Determinism.reduce_motion != settings.reduce_motion:
		Determinism.reduce_motion = settings.reduce_motion
		game.quality.refresh()
	# A tier asked for on the command line holds until another one is picked.
	if game.quality.tier != settings.quality and not _tier_is_fixed:
		game.quality.set_tier(settings.quality)
	AudioCues.apply_volumes(settings)
	if _display != null:
		_display.apply(settings)


func _on_setting_changed(setting: String, value: Variant) -> void:
	var window_before := _window_settings()
	settings.change(setting, value)
	_ui_sound(&"clicked")
	if setting == "quality":
		_tier_is_fixed = false
	_after_change(window_before)


## A window that came out wrong may leave no way to change it back. So it goes
## back by itself unless somebody can say that it is fine.
func _after_change(window_before: Dictionary[String, Variant]) -> void:
	_unsaved = true
	_apply_settings()
	if _window_settings() != window_before:
		_before = window_before
		_settings_screen().ask_keep()


func _window_settings() -> Dictionary[String, Variant]:
	return {"window_mode": settings.window_mode, "window_size": settings.window_size}


func _go_back_to_old_window() -> void:
	for setting in _before:
		settings.change(setting, _before[setting])
	_apply_settings()
	_settings_screen().open(true)


func _reset_settings() -> void:
	var window_before := _window_settings()
	settings.reset()
	_tier_is_fixed = false
	_settings_screen().open()
	_after_change(window_before)


func _settings_screen() -> SettingsScreen:
	return _screens[AppFlow.State.SETTINGS]


func _save_settings() -> void:
	if _unsaved and settings.save_to(DataFolder.path_of(AppSettings.FILE)) == OK:
		_unsaved = false


func _exit_tree() -> void:
	saves.flush()
	scores.flush()
	_save_settings()


## The real window, whatever viewport the app is in. For a player's F11.
func _toggle_fullscreen() -> void:
	settings.window_mode = AppSettings.BORDERLESS if settings.window_mode == AppSettings.WINDOWED else AppSettings.WINDOWED
	_unsaved = true
	_apply_settings()
	_save_settings()


# --- levels ------------------------------------------------------------------------------------

func play_level(level_id: String) -> void:
	_load(game.session.start_level_id.bind(level_id), AppFlow.State.PLAYING)


## Goes on with a level's saved run, or says why that can't be done.
func resume_level(level_id: String) -> void:
	var run := saves.load_run(level_id)
	if run.problem == "":
		_load(game.session.resume.bind(level_id, run.moves), AppFlow.State.PLAYING)
	elif flow.state == AppFlow.State.LEVELS or flow.go(AppFlow.State.LEVELS):
		print("A saved run is refused. %s: %s" % [level_id, run.problem])
		_levels_screen().ask(level_id)


func show_menu() -> void:
	_load(game.session.start_level_id.bind(BACKDROP), AppFlow.State.MENU)


func _restart() -> void:
	# Also its backup: a run that was given up must not come back.
	saves.discard(game.session.level_id())
	_load(game.session.restart, AppFlow.State.PLAYING)


## Goes on with the other level's run if it has one: a single key must not
## throw it away.
func _play_next(steps: int) -> void:
	var ids := GameSession.level_ids()
	var level_id := ids[posmod(game.session.level_number + steps, ids.size())]
	if saves.load_run(level_id).problem == "":
		resume_level(level_id)
	else:
		play_level(level_id)


## Builds a level while the picture is black, because the frame that does it is slow.
func _load(build: Callable, next: AppFlow.State) -> void:
	if not flow.go(AppFlow.State.LOADING):
		return
	await _fade_to(1.0)
	await game.finish_turn()
	# The scenery behind the menu is not a run, and must not be saved as one.
	_is_run = next == AppFlow.State.PLAYING
	if _is_run:
		sounds.on_event(&"level_started")
	build.call()
	game.orbit.snap_home()
	game.orbit.finish()
	game.show_orbit()
	game.camera.h_offset = BACKDROP_SHIFT if next == AppFlow.State.MENU else 0.0
	flow.go(next)
	for _i in BLACK_FRAMES:
		await get_tree().process_frame
	await _fade_to(0.0)


# --- saving ------------------------------------------------------------------------------------

func _on_turn_played(_before: VaultState, _move: VaultMove, view: GameView) -> void:
	if not _is_run:
		return
	if view.state.status == VaultTypes.IN_PROGRESS:
		_save_run()
		return
	# Settled before the last beat plays, in case the game is closed during it.
	_is_new_best = view.state.status == VaultTypes.WON \
			and scores.offer(game.session.level_id(), game.session.moves, view.state.turn_count)
	saves.discard(game.session.level_id())


func _save_run() -> void:
	if not _is_run:
		return
	saves.save_later(game.session.level_id(), game.session.moves, game.session.view.state.turn_count)


## What the level select shows about each level.
func _progress() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for level_id in GameSession.level_ids():
		var run := saves.load_run(level_id)
		found[level_id] = {"best": scores.best(level_id), "turns": run.turn_count,
				"problem": run.problem if saves.has(level_id) else ""}
	return found


func _levels_screen() -> LevelsScreen:
	return _screens[AppFlow.State.LEVELS]


func _on_level_picked(level_id: String, resume: bool) -> void:
	if resume:
		resume_level(level_id)
	else:
		saves.discard(level_id)
		play_level(level_id)


func _fade_to(amount: float) -> void:
	# While it covers anything, it also catches the clicks.
	_fade.visible = true
	if fade_seconds > 0.0 and _fade.color.a != amount:
		var tween := create_tween()
		tween.tween_property(_fade, "color:a", amount, fade_seconds)
		await tween.finished
	_fade.color.a = amount
	_fade.visible = amount > 0.0


func _process(delta: float) -> void:
	saves.poll()
	# A screen that opens moves the highlight too. That is not a second sound.
	if _hover_waits:
		_hover_waits = false
		sounds.on_event(&"hovered")
	# Turning the camera, never a layer: that would be a move.
	if not flow.in_game() and flow.state != AppFlow.State.LOADING and not Determinism.holds_still():
		game.orbit.orbit(BACKDROP_SPEED * delta, 0.0)


func _ui_sound(event: StringName) -> void:
	_hover_waits = false
	sounds.on_event(event)


# --- screens -----------------------------------------------------------------------------------

func _on_flow_changed(from: AppFlow.State, to: AppFlow.State) -> void:
	game.listening = to == AppFlow.State.PLAYING
	_follow_flow.call_deferred(from, to)
	if to == AppFlow.State.LOADING:
		# The old screen stays until the picture is black, but can't be used.
		get_viewport().gui_release_focus()
		return
	for state in _screens:
		if state != to and _screens[state].visible:
			_screens[state].close()
	game.show_hud(flow.in_game())
	if from == AppFlow.State.SETTINGS:
		_save_settings()
	if to == AppFlow.State.SETTINGS:
		_settings_screen().settings = settings
		_settings_screen().window_sizes = DisplayControl.sizes_that_fit(DisplayControl.usable_area(get_window()).size)
	if to == AppFlow.State.LEVELS:
		_levels_screen().progress = _progress()
	if to == AppFlow.State.MENU:
		(_screens[to] as MenuScreen).can_continue = saves.latest() != ""
	if to == AppFlow.State.PAUSED:
		(_screens[to] as PauseScreen).turns = game.session.view.state.turn_count
	if _screens.has(to):
		_screens[to].open(from in AppFlow.SHARED or from in [AppFlow.State.CREDITS, AppFlow.State.LEVELS])
	if to == AppFlow.State.PLAYING:
		# The run may have ended behind the pause screen.
		_show_result_if_over()


## Once the screen is open, because opening it moves the highlight.
func _follow_flow(from: AppFlow.State, to: AppFlow.State) -> void:
	_hover_waits = false
	if from == AppFlow.State.PLAYING and to == AppFlow.State.PAUSED:
		sounds.on_event(&"paused")
	elif from == AppFlow.State.PAUSED and to == AppFlow.State.PLAYING:
		sounds.on_event(&"resumed")
	elif to == AppFlow.State.RESULT:
		sounds.on_event(&"new_best" if _is_new_best else &"result_shown")


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not game.dev_keys and key.pressed and not key.echo and key.physical_keycode == FULLSCREEN:
		get_viewport().set_input_as_handled()
		_toggle_fullscreen()
	if event.is_action_pressed(GameKeys.PAUSE, false, true):
		get_viewport().set_input_as_handled()
		# Pausing and going on have sounds of their own.
		if flow.state not in [AppFlow.State.PLAYING, AppFlow.State.PAUSED, AppFlow.State.LOADING, AppFlow.State.MENU]:
			_ui_sound(&"went_back")
		_go_back()


func _go_back() -> void:
	if _screens.has(flow.state) and _screens[flow.state].go_back():
		return
	if flow.state == AppFlow.State.RESULT:
		show_menu()
	else:
		flow.go(flow.way_back())


func _on_chosen(action: StringName) -> void:
	if action != PauseScreen.RESUME:
		_ui_sound(BUTTON_SOUNDS.get(action, &"clicked"))
	match action:
		MenuScreen.PLAY:
			flow.go(AppFlow.State.LEVELS)
		MenuScreen.CONTINUE:
			resume_level(saves.latest())
		MenuScreen.QUIT:
			get_tree().quit()
		PauseScreen.RESUME, ControlsScreen.BACK:
			_go_back()
		PauseScreen.SETTINGS:
			flow.go(AppFlow.State.SETTINGS)
		MenuScreen.CREDITS:
			flow.go(AppFlow.State.CREDITS)
		SettingsScreen.RESET:
			_reset_settings()
		SettingsScreen.REVERT:
			_go_back_to_old_window()
		SettingsScreen.OPEN_LOGS:
			OS.shell_open(ProjectSettings.globalize_path(LOG_FOLDER))
		PauseScreen.CONTROLS:
			flow.go(AppFlow.State.CONTROLS)
		PauseScreen.RESTART, ResultScreen.AGAIN:
			_restart()
		PauseScreen.QUIT_TO_MENU:
			show_menu()
		ResultScreen.NEXT:
			_play_next(1)


func _on_level_wanted(what: StringName) -> void:
	if flow.state != AppFlow.State.PLAYING:
		return
	match what:
		GameKeys.NEXT_LEVEL:
			_play_next(1)
		GameKeys.PREVIOUS_LEVEL:
			_play_next(-1)
		GameKeys.RESTART:
			if game.session.view.state.turn_count == 0:
				_restart()
			elif flow.go(AppFlow.State.PAUSED):
				(_screens[AppFlow.State.PAUSED] as PauseScreen).ask_restart()


func _on_turn_finished(_view: GameView) -> void:
	_show_result_if_over()


func _show_result_if_over() -> void:
	var ended := game.session.view.state
	if flow.state != AppFlow.State.PLAYING or game.busy or ended.status == VaultTypes.IN_PROGRESS:
		return
	await get_tree().create_timer(result_delay).timeout
	# Much can have happened meanwhile: a restart, or a look at the pause screen.
	if flow.state == AppFlow.State.PLAYING and game.session.view.state == ended:
		(_screens[AppFlow.State.RESULT] as ResultScreen).show_result(ended, scores.best(game.session.level_id()), _is_new_best)
		flow.go(AppFlow.State.RESULT)


func is_fading() -> bool:
	return _fade.visible
