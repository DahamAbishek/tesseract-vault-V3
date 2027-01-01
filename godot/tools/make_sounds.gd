extends SceneTree
## Makes every sound of the game, as 16-bit 44.1 kHz WAV files:
##
##   godot --headless --path godot -s res://tools/make_sounds.gd
##
## Everything is computed here from sines and noise. No recording from anywhere
## went into it. The same script always writes the same files.

const FOLDER := "res://assets/audio/vault_sounds/"
const RATE := 44100
## Every file peaks here (-6 dBFS). How loud a cue is, is the cue table's business.
const PEAK := 0.5
const VARIANTS := 4
const TONE_SECONDS := 12.0
## Samples of fade at both ends, so that nothing clicks.
const EDGE := 64

var _random := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	for i in VARIANTS:
		_save("step_player_%d" % (i + 1), _step(i, 1.0))
		_save("step_guard_%d" % (i + 1), _step(i + 10, 0.72))
	_save("turn_start", _turn_start())
	_save("turn_settle", _hit([92.0, 143.0, 231.0, 389.0, 612.0], 0.5, 9.0, 0.5))
	_save("doors_shut", _joined([_hit([310.0, 702.0, 1180.0], 0.12, 38.0, 0.6), _hit([270.0, 640.0, 1010.0], 0.14, 34.0, 0.6)], 0.05))
	_save("doors_open", _joined([_hit([420.0, 980.0], 0.08, 50.0, 0.4), _air(0.22)], 0.03))
	_save("pick_key", _joined([_bell(1568.0, 0.25), _bell(2093.0, 0.35)], 0.07))
	_save("pick_gold", _joined([_bell(523.3, 0.6), _bell(784.0, 0.6), _bell(1046.5, 0.7)], 0.06))
	# What guards think: one voice, and a shape for each. Rising is danger.
	_save("suspicious", _joined([_voice(659.3, 0.13), _voice(698.5, 0.28)], 0.14))
	_save("alerted", _joined([_voice(932.3, 0.09), _voice(1318.5, 0.09), _voice(932.3, 0.09), _voice(1318.5, 0.3)], 0.1))
	_save("calm", _joined([_voice(523.3, 0.16), _voice(392.0, 0.34)], 0.16))
	_save("arrest", _joined([_hit([180.0, 417.0, 905.0], 0.2, 18.0, 0.7), _voice(220.0, 0.25), _voice(155.6, 0.6)], 0.12))
	_save("refused", _joined([_voice(196.0, 0.06), _voice(185.0, 0.09)], 0.08))
	_save("win", _joined([_bell(392.0, 0.5), _bell(493.9, 0.5), _bell(587.3, 0.5), _bell(784.0, 1.0)], 0.13))
	_save("new_best", _joined([_bell(1174.7, 0.4), _bell(1568.0, 0.8)], 0.12))
	_save("ui_hover", _tick(1900.0, 0.03))
	_save("ui_click", _tick(1150.0, 0.06))
	_save("ui_back", _tick(720.0, 0.08))
	_save("ui_confirm", _joined([_tick(1150.0, 0.06), _tick(1540.0, 0.1)], 0.06))
	_save("pause_in", _joined([_tick(900.0, 0.08), _tick(600.0, 0.12)], 0.07))
	_save("pause_out", _joined([_tick(600.0, 0.08), _tick(900.0, 0.12)], 0.07))
	_save("room_tone", _room_tone(), false)
	quit()


# --- the sounds -----------------------------------------------------------------------------

## A hard sole: a short crack, and the floor giving a little.
func _step(number: int, pitch: float) -> PackedFloat32Array:
	_random.seed = number + 1
	var wave := _silence(0.16)
	var body := pitch * _random.randf_range(0.94, 1.06)
	var low := 0.0
	for i in wave.size():
		var t := float(i) / RATE
		var noise := _random.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.25 * body
		wave[i] = (noise - low) * 0.5 * exp(-t * 420.0) + low * 0.8 * exp(-t * 75.0) \
				+ 0.9 * sin(TAU * 105.0 * body * t) * exp(-t * 48.0)
	return wave


## Steel struck once: a few tones that don't belong together, and a little grit.
func _hit(tones: Array[float], seconds: float, decay: float, grit: float) -> PackedFloat32Array:
	_random.seed = int(tones[0])
	var wave := _silence(seconds)
	for i in wave.size():
		var t := float(i) / RATE
		for n in tones.size():
			wave[i] += sin(TAU * tones[n] * t) * exp(-t * decay * (1.0 + n * 0.45)) / (1.0 + n * 0.5)
		wave[i] += _random.randf_range(-grit, grit) * exp(-t * 160.0)
	return wave


## A heavy thing starts to move: a knock, then a low growl that swells and dies.
func _turn_start() -> PackedFloat32Array:
	_random.seed = 7
	var wave := _silence(0.6)
	var low := 0.0
	var phase := 0.0
	for i in wave.size():
		var t := float(i) / RATE
		var share := t / 0.6
		phase += lerpf(46.0, 64.0, share) / RATE
		low += (_random.randf_range(-1.0, 1.0) - low) * 0.035
		var growl := sin(TAU * phase) + 0.5 * sin(TAU * phase * 2.01) + 0.3 * sin(TAU * phase * 3.02) + low * 5.0
		wave[i] = growl * sin(PI * share) + 0.9 * sin(TAU * 120.0 * t) * exp(-t * 40.0)
	return wave


func _air(seconds: float) -> PackedFloat32Array:
	_random.seed = 11
	var wave := _silence(seconds)
	var low := 0.0
	for i in wave.size():
		low += (_random.randf_range(-1.0, 1.0) - low) * 0.12
		wave[i] = low * sin(PI * i / wave.size()) * 1.5
	return wave


func _bell(tone: float, seconds: float) -> PackedFloat32Array:
	var wave := _silence(seconds)
	for i in wave.size():
		var t := float(i) / RATE
		wave[i] = sin(TAU * tone * t) * exp(-t * 6.0) + 0.35 * sin(TAU * tone * 2.76 * t) * exp(-t * 16.0) \
				+ 0.15 * sin(TAU * tone * 5.4 * t) * exp(-t * 30.0)
	return wave


## The guards' voice: round, with a slow start.
func _voice(tone: float, seconds: float) -> PackedFloat32Array:
	var wave := _silence(seconds)
	for i in wave.size():
		var t := float(i) / RATE
		var loud := minf(1.0, t / 0.008) * minf(1.0, (seconds - t) / 0.05)
		wave[i] = loud * (sin(TAU * tone * t) + 0.3 * sin(TAU * tone * 2.0 * t) + 0.18 * sin(TAU * tone * 3.0 * t))
	return wave


func _tick(tone: float, seconds: float) -> PackedFloat32Array:
	var wave := _silence(seconds)
	for i in wave.size():
		var t := float(i) / RATE
		wave[i] = sin(TAU * tone * t) * exp(-t * 5.0 / seconds)
	return wave


## Air and distant machines. Every tone fits the loop a whole number of times,
## and the noise is faded into its own beginning, so the seam can't be heard.
func _room_tone() -> PackedFloat32Array:
	_random.seed = 3
	var wave := _silence(TONE_SECONDS)
	var fade := RATE
	var noise := PackedFloat32Array()
	noise.resize(wave.size() + fade)
	var low := 0.0
	for i in noise.size():
		low += (_random.randf_range(-1.0, 1.0) - low) * 0.02
		noise[i] = low * 4.0
	for i in wave.size():
		var t := float(i) / RATE
		var air := noise[i] if i >= fade else lerpf(noise[wave.size() + i], noise[i], float(i) / fade)
		var swell := 0.75 + 0.25 * sin(TAU * t * 2.0 / TONE_SECONDS)
		wave[i] = air * swell + 0.16 * sin(TAU * 50.0 * t) + 0.08 * sin(TAU * 100.0 * t) + 0.05 * sin(TAU * 74.25 * t)
	return wave


# --- helpers -----------------------------------------------------------------------------------

static func _silence(seconds: float) -> PackedFloat32Array:
	var wave := PackedFloat32Array()
	wave.resize(int(seconds * RATE))
	return wave


## Each part starts `apart` seconds after the one before, and may ring on.
static func _joined(parts: Array[PackedFloat32Array], apart: float) -> PackedFloat32Array:
	var length := 0
	for i in parts.size():
		length = maxi(length, int(i * apart * RATE) + parts[i].size())
	var wave := PackedFloat32Array()
	wave.resize(length)
	for i in parts.size():
		for n in parts[i].size():
			wave[int(i * apart * RATE) + n] += parts[i][n]
	return wave


func _save(file: String, wave: PackedFloat32Array, soft_ends: bool = true) -> void:
	var loudest := 0.0
	for value in wave:
		loudest = maxf(loudest, absf(value))
	var data := PackedByteArray()
	data.resize(wave.size() * 2)
	for i in wave.size():
		var edge := clampf(minf(i, wave.size() - 1 - i) / float(EDGE), 0.0, 1.0) if soft_ends else 1.0
		data.encode_s16(i * 2, roundi(wave[i] / loudest * PEAK * edge * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if stream.save_to_wav(FOLDER + file + ".wav") != OK:
		printerr("Can't write ", file)
