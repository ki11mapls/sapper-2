extends Node

signal played(event: String, variant: int)
const ROOT := "res://station_sapper/audio/clips/"
const SURFACES := ["grass","dirt","concrete","gravel","mud","water"]
# Variant count, bus, trim. The detector has its own existing player and pitch curve.
const ACCENTS := {"laughter":[1,"Radio",-8.],"cough":[1,"Radio",-12.],"metal":[1,"Tools",-10.]}
const EVENTS := {
	"gear":[3,"Steps",-10.], "flag":[3,"Tools",-2.],
	"swing":[2,"Tools",-4.], "throw":[2,"Tools",-1.], "land":[2,"Tools",0.],
	"rope":[2,"Tools",-5.], "tug":[2,"Tools",-2.], "blast":[1,"Tools",3.],
	"hook_blast":[1,"Tools",8.],
	"click":[2,"Radio",-2.], "static":[2,"Radio",-5.], "bubble":[2,"Radio",-9.],
	"creak":[2,"Weather",1.]
}
@export_group("Mix (dB)")
@export_range(-80,0,.5) var steps_db := -7.0:
	set(value):
		steps_db = value
		set_level("Steps",value)
@export_range(-80,0,.5) var tools_db := -6.0:
	set(value):
		tools_db = value
		set_level("Tools",value)
@export_range(-80,0,.5) var signal_db := -1.0:
	set(value):
		signal_db = value
		set_level("Signal",value)
@export_range(-80,0,.5) var radio_db := -8.0:
	set(value):
		radio_db = value
		set_level("Radio",value)
@export_range(-80,0,.5) var weather_db := -14.0:
	set(value):
		weather_db = value
		set_level("Weather",value)
@export_range(-80,0,.5) var music_db := -19.0:
	set(value):
		music_db = value
		set_level("Music",value)

@onready var game = get_parent()
var ground
var listener := AudioListener3D.new()
var rng := RandomNumberGenerator.new()
var bank := {}
var last := {}
var last_time := {}
var beds := {}
var pool: Array[AudioStreamPlayer3D] = []
var ui_pool: Array[AudioStreamPlayer] = []
var previous: Vector3
var stride := 0.
var walking := false
var step_cooldown := 0.
var duck := 0.
var creak_in := 5.
var static_in := 0.
var radio_open := false

func bind_session():
	ground = preload("ground.gd").new(game.level)
	var levels := {"Steps":steps_db, "Tools":tools_db, "Signal":signal_db,
		"Radio":radio_db, "Weather":weather_db, "Music":music_db}
	for group in levels:
		var bus := "Kit " + str(group)
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
		set_level(group,levels[group])
	for key in SURFACES + EVENTS.keys():
		var count: int = 5 if key in SURFACES else EVENTS[key][0]
		bank[key] = []
		for i in count:
			var file := str(key) + (str(i) if count > 1 else "")
			bank[key].append(load(ROOT+file+".wav"))
	for key in ACCENTS:
		bank[key]=[load("res://station_sapper/audio/"+key+".res")]
	game.audio.stream = preload("clips/detector.wav")
	game.audio.volume_db = -3.
	game.audio.bus = "Kit Signal"
	game.dialogue.radio_bus = "Kit Radio"
	game.dialogue.line_started.connect(_line)
	game.cat.cue.connect(emit_at)
	game.cat.finds.cue.connect(emit_at)
	game.cat.finds.cleared.connect(_clear)
	add_child(listener)
	listener.make_current()
	previous = game.player.global_position
	for i in 12:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 5.
		voice.max_distance = 36.
		voice.attenuation_filter_cutoff_hz = 9000
		add_child(voice)
		pool.append(voice)
	for i in 4:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		ui_pool.append(voice)
	for key in ["wind","river","reeds","drone"]:
		var bed := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load(ROOT+key+".ogg")
		stream.loop = true
		bed.stream = stream
		bed.bus = "Kit Music" if key == "drone" else "Kit Weather"
		bed.volume_db = -70.
		add_child(bed)
		bed.play()
		beds[key] = bed

func set_level(group: String, db: float):
	var bus := AudioServer.get_bus_index("Kit "+group)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus,clampf(db,-80,0))

func _clear():
	for voice in pool:
		voice.stop()
	stride = 0.
	walking = false
	step_cooldown = 0.
	last_time.clear()

func _line(_who, _animation):
	if game.dialogue.current.get("mode") == "radio":
		if game.dialogue.opened:
			emit_at("static")
	else:
		emit_at("bubble")

func emit_at(event: String, point := Vector3.ZERO):
	var now := Time.get_ticks_msec()
	var impact := event in ["blast","hook_blast"]
	var gap := 250 if impact else 85
	if now - last_time.get(event,-1000) < gap:
		return
	var spec: Array = EVENTS.get(event,ACCENTS.get(event,[5,"Steps",0.]))
	var count: int = spec[0]
	var pick := rng.randi_range(0,count-1)
	if count > 1 and last.has(event):
		pick = (last[event]+rng.randi_range(1,count-1)) % count
	var ui: bool = spec[1] == "Radio"
	var voices = ui_pool if ui else pool
	var voice = null
	# Reserve the first world voice for impacts even during rapid input.
	if impact:
		voice = pool[0]
		voice.max_db = 9. if event == "hook_blast" else 3.
	else:
		for i in range(0 if ui else 1,voices.size()):
			if not voices[i].playing:
				voice = voices[i]
				break
	if not voice:
		return
	if not ui:
		voice.global_position = point
	voice.bus = "Kit "+spec[1]
	voice.stream = bank[event][pick]
	voice.pitch_scale = rng.randf_range(.966,1.034)
	voice.volume_db = spec[2]+rng.randf_range(-1.,1.)
	voice.play()
	last[event] = pick
	last_time[event] = now
	played.emit(event,pick)

func _physics_process(delta: float):
	if not ground:
		return
	var p: Vector3 = game.player.global_position
	listener.global_transform = Transform3D(game.camera.global_basis,p+Vector3.UP*1.35)
	var distance := Vector2(p.x-previous.x,p.z-previous.z).length()
	previous = p
	step_cooldown = maxf(0.,step_cooldown-delta)
	var speed := distance/delta
	if not game.active() or not game.player.is_on_floor() or speed < .12 or speed > 8:
		walking = false
		return
	# Half of each Mixamo cycle in metres. Only actual displacement counts.
	var step: float = (game.player.WALK_CYCLE if speed < 2.5 else game.player.RUN_CYCLE) * .5
	# First contact coincides with movement. Brief stops cannot retrigger it twice.
	if not walking:
		walking = true
		stride = 1. if step_cooldown <= 0. else 0.
	else:
		stride += distance/step
	if stride >= 1. and step_cooldown <= 0.:
		stride -= 1.
		var material: String = ground.classify(game.ground_at(p,.28))
		if material != "":
			step_cooldown = .18
			emit_at(material,p)
			if material not in ["dirt","mud"]:
				emit_at("gear",p+Vector3.UP)

func _process(delta):
	if not ground:
		return
	var d = game.dialogue
	if radio_open != d.opened:
		radio_open = d.opened
		emit_at("click")
		if radio_open:
			emit_at("static")
			static_in = 1.2
	if radio_open and d.interference:
		static_in -= delta
		if static_in <= 0:
			emit_at("static")
			static_in = rng.randf_range(.85,1.9)
	var p: Vector3 = game.player.global_position
	var bank_distance := absf(-p.z - (.59*(p.x-122.)-3.*sin(p.x*.12)))
	var river := (1.-smoothstep(3.,30.,bank_distance))*smoothstep(92.,113.,p.x)
	var yard := 1.-smoothstep(12.,37.,Vector2(p.x-153.,p.z+108.).length())
	var shelter := 1. if game.level.indoors else yard*.3
	creak_in -= delta
	if creak_in <= 0 and yard > .45:
		emit_at("creak",Vector3(152,32,-104))
		creak_in = rng.randf_range(14.,31.)
	var priority: bool = game.audio.playing or (game.signal_strength > .03 and game.scan_on) or d.opened or d.locked()
	duck = move_toward(duck,7. if priority else 0.,delta*(55. if priority else 6.))
	_fade("wind",-4.-shelter*14.,delta)
	_fade("river",-57.+river*56.,delta)
	_fade("reeds",-8.-yard*22.,delta)
	_fade("drone",-5.+yard*5.,delta)

func _fade(key: String, target: float, delta: float):
	var bed: AudioStreamPlayer = beds[key]
	var rate := 9.0 if duck > 0 and bed.volume_db > target-duck else 1.45
	bed.volume_db = lerpf(bed.volume_db,target-duck,1.-exp(-delta*rate))
