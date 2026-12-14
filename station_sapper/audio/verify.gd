extends SceneTree

var game
var kit
var level
var counts := {}
var last := {}
var faults := 0
var step_count := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	print("OK " if ok else "FAIL ",label)
	if not ok:
		faults += 1

func event(key, variant):
	if key in kit.SURFACES:
		step_count += 1
		if last.get(key,-1) == variant:
			faults += 1
	last[key] = variant
	counts[key] = counts.get(key,0)+1

func wait(seconds: float):
	await create_timer(seconds).timeout

func click(down: bool, mouse: Vector2):
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = mouse
	game.cat.input_event(e)

func run():
	level = load("res://station_sapper/game.tscn").instantiate()
	root.add_child(level)
	game = level.get_node("Gameplay/Ascent")
	while not game.ready_to_play:
		await physics_frame
	if not preload("res://station_sapper/dialogue/test_steps.gd").start(game):
		push_error("Briefing failed")
		quit(1)
		return
	kit = game.kit
	kit.played.connect(event)
	var player = level.player
	var cat = game.cat
	var record := AudioEffectRecord.new()
	var idx := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,record)
	record.set_recording_active(true)
	print("DRIVER ",AudioServer.get_driver_name())
	await wait(2.5)
	check(step_count == 0,"idle")
	check(kit.beds.values().all(func(b):return b.playing and b.stream.loop),"four loops")
	for accent in kit.ACCENTS:
		kit.emit_at(accent,player.global_position)
		check(counts.has(accent) and kit.bank[accent][0].get_length()>0,accent)
		await wait(.75)
	var setting = kit.steps_db
	kit.steps_db = -26.
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Kit Steps")) == -26.,"volume")
	kit.steps_db = setting
	var mapped := {}
	for x in range(5,195,3):
		for z in range(2,139,3):
			# Query all elevations using the level collision mask.
			var top := Vector3(x,60,-z)
			var hit = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*75,1))
			var kind = kit.ground.classify(hit)
			mapped[kind] = mapped.get(kind,0)+1
	print("MAPPING ",mapped)
	for key in kit.SURFACES:
		check(mapped.has(key),key)
	game.set_physics_process(false)
	player.set_physics_process(false)
	for i in 115:
		await physics_frame
		player.velocity = Vector3(1.8,-.4,0)
		player.move_and_slide()
		player.animate_model(Vector3.RIGHT,1.8,1./60)
		if i == 1:
			check(step_count == 1 and player.animator.current_animation == "walk","step on first moving tick")
	check(step_count == 5,"steps by distance "+str(step_count))
	check(not counts.has("gear"),"no belt on dirt")
	var stopped := step_count
	await wait(.5)
	check(step_count == stopped,"stopped")
	var target = game.targets[0].pos
	player.position = target+Vector3.RIGHT
	level.follow(true)
	game.scan_on = true
	game.aim_at(target)
	game.beep_timer = 0
	for i in 8:
		game.update_detection(.12)
		await wait(.13)
	check(game.signal_strength > .5 and kit.duck > 3.,"detector priority")
	game.scan_on = false
	game.signal_strength = 0.
	game.probe_valid = true
	check(game.place_marker_at(target,"route"),"flag")
	check(not game.place_marker_at(target,"route") and counts.get("flag",0)==1,"no rejected flag audio")
	await wait(.4)
	game.dialogue.toggle()
	await wait(.42)
	game.dialogue.toggle()
	await wait(.3)
	game.tool = 4
	var items = cat.finds.passages[0].items
	var item = items[items.size()/2]
	player.position = game.surface([94,51])
	level.follow(true)
	var mouse = game.camera.unproject_position(item.pos)
	game.pointer_pos = game.cursor_ground(mouse)
	cat.tick(.016,mouse)
	click(true,mouse)
	await wait(.35)
	cat.tick(cat.sweep_seconds*inverse_lerp(.65,cat.reach,Vector2(item.pos.x-player.position.x,item.pos.z-player.position.z).length()),mouse)
	click(false,mouse)
	await wait(.55)
	cat.tick(cat.flight_seconds+.01,mouse)
	check(cat.phase==cat.Phase.PULL,"landing")
	for j in cat.pulses:
		await wait(.29)
		click(true,mouse)
		click(false,mouse)
	cat.tick(.016,mouse)
	await wait(.52)
	cat.tick(cat.return_seconds,mouse)
	await wait(2.45)
	player.position = game.surface([147,96])
	kit.creak_in = 0
	await wait(1.5)
	for key in kit.SURFACES:
		for i in 5:
			kit.emit_at(key,player.global_position)
			await wait(.19)
	cat.cancel()
	await wait(.5)
	for i in 100:
		kit.emit_at("tug",player.global_position)
	check(kit.pool.size()==12 and counts.get("tug",0)<=cat.pulses+1,"bounded burst")
	game.trigger_danger()
	await wait(2.4)
	check(counts.get("blast",0)==1 and counts.get("hook_blast",0)==1,"distinct impacts")
	print("EVENTS ",counts)
	for key in kit.EVENTS:
		check(counts.has(key),key)
	record.set_recording_active(false)
	var recording := record.get_recording()
	AudioServer.remove_bus_effect(0,idx)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/audio"))
	check(recording.save_to_wav("res://build/audio/session.wav")==OK,"record")
	# Cross the end of each stream in the engine, outside the reference recording.
	for bed in kit.beds.values():
		bed.seek(bed.stream.get_length()-.35)
	await wait(.85)
	for key in kit.beds:
		var bed = kit.beds[key]
		check(bed.playing and bed.get_playback_position() < 1.5,"loop "+key)
	print("AUDIO_FAULTS ",faults)
	quit(faults)
