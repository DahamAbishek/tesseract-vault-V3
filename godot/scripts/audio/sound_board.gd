class_name SoundBoard
extends Node
## Plays cues. A fixed set of players, made once, so that sounds can neither
## pile up nor leave anything behind.

## More at once than the game ever needs.
const VOICES := 12
## Enough to look back on a whole test game.
const LOG_LENGTH := 400

## The last cues, oldest first. For tests.
var played: Array[StringName] = []

var _streams: Dictionary[StringName, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for cue in AudioCues.TABLE:
		_streams[cue] = _stream_for(cue)
	for _i in VOICES:
		var player := AudioStreamPlayer.new()
		_players.append(player)
		add_child(player)
	_start_room_tone()


static func _stream_for(cue: StringName) -> AudioStream:
	var choice := AudioStreamRandomizer.new()
	choice.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	choice.random_pitch = AudioCues.TABLE[cue][3]
	for path in AudioCues.files_of(cue):
		choice.add_stream(-1, load(path))
	return choice


## A sound that is still playing when the game closes would never be freed.
func _exit_tree() -> void:
	for player: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null


## It loops: that is set in its import settings.
func _start_room_tone() -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load(AudioCues.files_of(AudioCues.ROOM_TONE)[0])
	player.bus = AudioCues.AMBIENCE
	player.volume_db = AudioCues.TABLE[AudioCues.ROOM_TONE][2]
	add_child(player)
	player.play()


func follow(game: Main) -> void:
	game.vault_view.told.connect(_on_told)
	game.vault_view.moment.connect(on_event)
	game.session.move_rejected.connect(func(_message: String) -> void: on_event(&"move_refused"))


## Two guards who notice at the same moment are one sound.
func _on_told(sentences: Array[String]) -> void:
	var cues: Array[StringName] = []
	for sentence in sentences:
		var cue := AudioCues.EVENTS[AudioCues.type_of(sentence)]
		if cue != AudioCues.SILENT and cue not in cues:
			cues.append(cue)
	for cue in cues:
		play(cue)


func on_event(event: StringName) -> void:
	var cue := AudioCues.EVENTS[event]
	if cue != AudioCues.SILENT:
		play(cue)


func play(cue: StringName) -> void:
	played.append(cue)
	if played.size() > LOG_LENGTH:
		played.pop_front()
	var player := _free_player()
	player.stream = _streams[cue]
	player.bus = AudioCues.TABLE[cue][1]
	player.volume_db = AudioCues.TABLE[cue][2]
	player.play()


## One that is quiet, or else the one that started first.
func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	_next = (_next + 1) % VOICES
	return _players[_next]


func voices_in_use() -> int:
	return _players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).size()
