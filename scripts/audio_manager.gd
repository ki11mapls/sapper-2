class_name AudioManager
extends Node

var step_timer = 0.0
var ambience: AudioStreamPlayer

func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream=null

func tone(frequency: float = 600, duration: float = 0.1, volume: float = 0.1, noise: bool = false) -> void:
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples = int(duration*22050)
	var data = PackedByteArray()
	data.resize(samples*2)
	for i in range(samples):
		var wave = sin(TAU*frequency*i/22050.0) if not noise else randf_range(-1,1)
		var envelope = pow(1.0-float(i)/samples,2)
		data.encode_s16(i*2,int(wave*envelope*volume*32700))
	stream.data = data
	var player = AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func step(delta: float, walking: bool) -> void:
	step_timer -= delta
	if walking and step_timer<=0:
		tone(85,0.055,0.045,true)
		step_timer = 0.34
