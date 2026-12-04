class_name AmbientAudioController
extends Node

var state: WorldState
var radio: RadioController
var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var inside=true
var paused=false
var clock=0.0
var filtered=0.0
var radio_filtered=0.0
var gain=0.0
var step_timer=0.0
var effects: AudioManager
var starts=0
var radio_gain=0.0
var voice_mix=0.0

func _ready() -> void:
	player=AudioStreamPlayer.new()
	var stream=AudioStreamGenerator.new()
	stream.mix_rate=22050
	stream.buffer_length=0.1
	player.stream=stream
	add_child(player)
	player.play()
	playback=player.get_stream_playback()
	effects=AudioManager.new()
	add_child(effects)
	starts+=1

func _process(_delta: float) -> void:
	if playback==null or state==null: return
	for i in range(playback.get_frames_available()):
		clock+=1.0/22050
		var noise=randf_range(-1,1)
		filtered=lerpf(filtered,noise,0.015)
		var rain=noise*(0.012 if inside else 0.025)
		var wind=filtered*(0.18+0.07*sin(clock*0.17))
		var ripple=sin(clock*460+sin(clock*1.3)*4)*0.003*(0.5+0.5*sin(clock*0.7))
		var distant=sin(clock*43)*pow(maxf(0,sin(clock*0.047)),32)*0.018
		var creak=sin(clock*173+sin(clock*1.7)*2)*pow(maxf(0,sin(clock*0.23)),28)*0.005 if inside else 0.0
		var bird=sin(clock*(1650+sin(clock*14)*90))*pow(maxf(0,sin(clock*0.11)),50)*0.009 if not inside else 0.0
		var target=float(state.data.ambient_volume) if not paused else 0.0
		gain=lerpf(gain,target,0.001)
		var environment=(rain+wind+ripple+distant+creak+bird)*gain
		var transmission=0.0
		var radio_target=radio.volume if radio!=null and radio.powered and inside and not paused else 0.0
		radio_gain=lerpf(radio_gain,radio_target,0.0007)
		voice_mix=lerpf(voice_mix,1.0 if radio!=null and radio.receiving and radio.channel==1 else 0.0,0.0002)
		if radio!=null and radio.powered and inside and not paused:
			var voice=sin(clock*142+sin(clock*39)*0.5)*sin(clock*13)*0.025*voice_mix
			var static_amount=lerpf(0.012,0.004,voice_mix)
			transmission=(noise*static_amount+voice)*radio_gain
		var sample=clampf(environment+transmission,-0.5,0.5)
		playback.push_frame(Vector2(sample,sample))

func footstep(delta: float, walking: bool, surface: String) -> void:
	step_timer-=delta
	if walking and not paused and step_timer<=0:
		var pitches={"wood":105,"mud":62,"water":190,"grass":80}
		effects.tone(pitches[surface],0.07 if surface!="water" else 0.12,0.04*float(state.data.ambient_volume),true)
		step_timer=0.43

func _exit_tree() -> void:
	if player!=null:
		player.stop()
		player.stream=null
