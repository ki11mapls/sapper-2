class_name DetectorAudioController
extends Node

var detector: MetalDetector
var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var phase=0.0
var gain=0.0
var starts=0
var current_frequency=185.0

func _ready() -> void:
	player=AudioStreamPlayer.new()
	var stream=AudioStreamGenerator.new()
	stream.mix_rate=22050
	stream.buffer_length=0.08
	player.stream=stream
	add_child(player)
	player.play()
	playback=player.get_stream_playback()
	starts+=1

func _process(_delta: float) -> void:
	if playback==null or detector==null: return
	var frequency=float(detector.state.config.profiles[detector.profile].frequency)
	var target=detector.strength*detector.envelope*float(detector.state.data.detector_volume)*0.2
	if detector.paused or not detector.powered: target=0
	if detector.interference>0: target*=0.12
	for i in range(playback.get_frames_available()):
		gain=lerpf(gain,target,0.0025)
		current_frequency=lerpf(current_frequency,frequency,0.001)
		phase=fmod(phase+TAU*current_frequency/22050.0,TAU)
		var wave=sin(phase)
		if detector.profile=="mixed": wave=wave*0.65+sin(phase*1.501)*0.35
		var sample=wave*gain
		playback.push_frame(Vector2(sample,sample))

func _exit_tree() -> void:
	if player!=null:
		player.stop()
		player.stream=null
