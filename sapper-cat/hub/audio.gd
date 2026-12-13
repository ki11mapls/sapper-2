extends Node

const RATE := 16000
var air: AudioStreamPlayer
var interior: AudioStreamPlayer
var garage: AudioStreamPlayer
var footsteps: Array[AudioStreamWAV] = []
var foley: AudioStreamPlayer
var covered := false
var chatter: AudioStreamPlayer3D
var near_garage := false
var random := RandomNumberGenerator.new()


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	random.seed = 10982
	air = _play(_make_sound("air", 8.0, true), -26.0)
	interior = _play(_make_sound("interior", 4.0, true), -60.0)
	garage = _play(_make_sound("garage", 4.0, true), -60.0)
	footsteps = [_make_sound("gravel", 0.26), _make_sound("wood", 0.28)]
	foley = AudioStreamPlayer.new()
	add_child(foley)


func place_chatter(at: Vector3) -> void:
	if air == null:
		return
	chatter = AudioStreamPlayer3D.new()
	chatter.position = at + Vector3.UP * 1.3
	chatter.stream = _make_sound("murmur", 9.0, true)
	chatter.max_distance = 13.0
	chatter.unit_size = 2.5
	chatter.volume_db = -25.0
	add_child(chatter)
	chatter.play()


func set_cover(is_covered: bool, at_garage: bool) -> void:
	covered = is_covered
	near_garage = at_garage


func step(wood: bool) -> void:
	if foley == null:
		return
	foley.stream = footsteps[int(wood)]
	foley.pitch_scale = random.randf_range(0.88, 1.14)
	foley.volume_db = -23.0 if wood else -25.0
	foley.play()


func _process(delta: float) -> void:
	air.volume_db = move_toward(air.volume_db, -52.0 if covered else -26.0, 26.0 * delta)
	interior.volume_db = move_toward(interior.volume_db, -35.0 if covered else -62.0, 26.0 * delta)
	garage.volume_db = move_toward(garage.volume_db, -33.0 if near_garage else -62.0, 36.0 * delta)


func _play(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var source := AudioStreamPlayer.new()
	source.stream = stream
	source.volume_db = volume
	add_child(source)
	source.play()
	return source


func _make_sound(variant: String, seconds: float, loop := false) -> AudioStreamWAV:
	var samples := roundi(RATE * seconds)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var low := 0.0
	var waves := AudioStreamWAV.new()
	for i in range(samples):
		var t := float(i) / RATE
		var grain := random.randf_range(-1.0, 1.0)
		low = lerpf(low, grain, 0.052)
		var value := 0.0
		match variant:
			"air":
				var breeze := 0.65 + 0.2 * sin(t * TAU / 4.0)
				var chirp := maxf(0.0, sin(t * TAU * 2.75)) ** 6.0
				chirp *= 1.0 if (t > 1.3 and t < 2.3) or (t > 5.2 and t < 5.8) else 0.0
				value = low * breeze + grain * 0.035 + chirp * sin(TAU * (1750.0 * t + 38.0 * sin(t * 11))) * 0.17
			"interior":
				value = low * 0.25 + 0.085 * sin(TAU * t * 50) + 0.03 * sin(TAU * t * 100)
			"garage":
				value = 0.13 * sin(TAU * t * 56) * (0.65 + 0.35 * cos(TAU * t * 3)) + low * 0.22
			"murmur":
				var cadence := maxf(0.0, sin(t * TAU * 3.2 + sin(t * 3.1))) ** 0.65
				var voice := 122.0 if t < 3.5 else 154.0
				var phrase := maxf(0.0, sin(t * 1.39 - 0.22))
				var phase := TAU * (t * voice + sin(t * 7.5) * 0.32)
				value = phrase * cadence * (sin(phase) * 0.085 + sin(phase * 3.0) * 0.16 + low * 0.13)
			"wood":
				value = (0.28 * sin(t * TAU * 104.0) + low * 1.4 + grain * 0.15) * exp(-t * 21.0)
			"gravel":
				value = (grain * 0.43 + low * 1.8) * exp(-t * 16.0) * absf(sin(t * 47.0))
		var envelope := minf(1.0, minf(t, seconds - t) * (30.0 if loop else 95.0))
		pcm.encode_s16(i * 2, int(clampf(value * envelope, -1, 1) * 32767.0))
	waves.format = AudioStreamWAV.FORMAT_16_BITS
	waves.mix_rate = RATE
	waves.data = pcm
	if loop:
		waves.loop_mode = AudioStreamWAV.LOOP_FORWARD
		waves.loop_end = samples
	return waves



