extends Node

const RATE := 22050
const PAN_STEPS := 16

var _wind := AudioStreamPlayer.new()
var _signal := AudioStreamPlayer.new()
var _tones: Array[AudioStreamWAV] = []


func _ready() -> void:
	add_child(_wind)
	add_child(_signal)
	_wind.stream = _make_wind()
	_wind.volume_db = -25.0
	for step in range(PAN_STEPS + 1):
		_tones.append(_make_tone(float(step) * 2.0 / PAN_STEPS - 1.0))


func start() -> void:
	if not _wind.playing:
		_wind.play()


func stop() -> void:
	_wind.stop()
	_signal.stop()


func mix(delta: float, listening: bool) -> void:
	_wind.volume_db = move_toward(_wind.volume_db, -34.0 if listening else -18.0, 45.0 * delta)
	if not listening and _signal.playing:
		_signal.stop()


func pulse(pan: float, strength: float, muted_hint: bool) -> void:
	if muted_hint:
		return
	var index := roundi((clampf(pan, -1.0, 1.0) + 1.0) * 0.5 * PAN_STEPS)
	_signal.stream = _tones[index]
	_signal.volume_db = lerpf(-23.0, -5.0, strength)
	_signal.play()


func _make_wind() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7293
	var samples := PackedByteArray()
	var frames := RATE * 3
	samples.resize(frames * 2)
	var gust := 0.0
	for i in frames:
		var t := float(i) / RATE
		gust = lerpf(gust, rng.randf_range(-1.0, 1.0), 0.09)
		var gain := minf(1.0, minf(t, 3.0 - t) * 16.0)
		var brush := sin(TAU * t * 38.0) * 0.11 * pow(0.5 + 0.5 * sin(TAU * t / 1.5), 4.0)
		samples.encode_s16(i * 2, int((gust * 1.1 + brush) * gain * 26000.0))
	return _stream(samples, false, frames)


func _make_tone(pan: float) -> AudioStreamWAV:
	var frames := roundi(RATE * 0.28)
	var samples := PackedByteArray()
	samples.resize(frames * 4)
	var angle := (pan + 1.0) * PI / 4.0
	for i in frames:
		var t := float(i) / RATE
		var beat := t if t < 0.14 else t - 0.14
		var env := clampf(minf(beat * 180.0, (0.105 - beat) * 46.0), 0.0, 1.0)
		var phase := TAU * (690.0 if t < 0.14 else 880.0) * beat
		var sample := (sin(phase) + 0.16 * sin(phase * 2.0)) * env * 11000.0
		samples.encode_s16(i * 4, roundi(sample * cos(angle)))
		samples.encode_s16(i * 4 + 2, roundi(sample * sin(angle)))
	return _stream(samples, true)


func _stream(samples: PackedByteArray, stereo: bool, loop_frames: int = 0) -> AudioStreamWAV:
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = RATE
	result.stereo = stereo
	result.data = samples
	if loop_frames > 0:
		result.loop_mode = AudioStreamWAV.LOOP_FORWARD
		result.loop_end = loop_frames
	return result
