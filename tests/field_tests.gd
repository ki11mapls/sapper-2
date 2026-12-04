extends SceneTree

var checks=0
var failures=0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: "+label)

func _initialize() -> void:
	WorldState.SAVE_PATH="user://field_test_v02.json"
	call_deferred("run")

func run() -> void:
	var state=WorldState.new()
	state.reset()
	var objects=FieldAnomalies.authored()
	check(objects==FieldAnomalies.authored(),"authored layout deterministic")
	check(not FieldAnomalies.hazard_at(objects,MissionManager.START),"safe start")
	var motifs={}
	for object in objects:
		if not motifs.has(object.SignalProfile): motifs[object.SignalProfile]=[]
		if not object.AnomalyCategory in motifs[object.SignalProfile]: motifs[object.SignalProfile].append(object.AnomalyCategory)
	for profile in motifs: check(motifs[profile].size()>1,"profile does not reveal category: "+profile)
	var detector=MetalDetector.new()
	detector.state=state
	detector.objects.assign(objects)
	root.add_child(detector)
	detector.set_process(false)
	state.data.detector_power=true
	detector.coil=objects[0].position
	for i in range(60): detector._process(1.0/60)
	check(detector.strength>0.7,"signal builds gradually")
	check(detector.needle>0 and detector.needle<=detector.strength,"needle uses audio envelope")
	var previous=detector.strength
	state.data.detector_power=false
	detector._process(1.0/60)
	check(detector.strength>0 and detector.strength<previous,"smooth power off")
	state.data.detector_power=true
	state.data.battery=0
	detector._process(0.1)
	check(not detector.powered,"empty battery disables device")
	var radio=RadioController.new()
	radio.state=state
	root.add_child(radio)
	radio.set_process(false)
	check(not radio.listen(),"radio off")
	radio.powered=true
	check(not radio.listen(),"wrong channel")
	radio.channel=1
	check(radio.listen(),"radio tuned")
	radio._process(0.2)
	check(radio.visible_text.length()>0 and radio.receiving,"synchronized text progressive")
	radio._process(100)
	check(state.data.mission=="assigned" and "first" in state.data.messages,"message activates mission")
	var world=FieldWorld.new()
	root.add_child(world)
	world.setup(state,false,detector)
	check(world.traversable(MissionManager.START),"start walkable")
	var knots=[MissionManager.START,Vector2(420,1190),Vector2(420,270),Vector2(1120,270),MissionManager.STATION]
	var points: Array=[]
	for i in range(1,knots.size()):
		var distance: float=knots[i-1].distance_to(knots[i])
		var steps=int(ceil(distance/25))
		for j in range(steps): points.append(WorldState.pack(knots[i-1].lerp(knots[i],float(j)/steps)))
	points.append(WorldState.pack(knots.back()))
	state.data.route=points
	state.data.document=true
	var valid=MissionManager.validate(state,world,objects)
	check(valid.ok,"authored western bypass completable")
	if not valid.ok: printerr(valid.text)
	state.data.document=false
	check(not MissionManager.validate(state,world,objects).ok,"document required")
	state.data.document=true
	var safe_route=state.data.route.duplicate(true)
	state.data.route=[[288,1190],[300,1190],[310,1190]]
	check(not MissionManager.validate(state,world,objects).ok,"station anchor required")
	state.data.route=safe_route
	var danger_objects: Array[Dictionary]=[{"position":Vector2(420,800),"AnomalyCategory":"danger"}]
	check(not MissionManager.validate(state,world,danger_objects).ok,"danger crossing rejected")
	world.obstacles.append(Rect2(400,790,40,40))
	check(not MissionManager.validate(state,world,objects).ok,"obstacle crossing rejected")
	world.obstacles.pop_back()
	var saved=state.data.route.duplicate(true)
	state.data.route=[[288,1190],[1140,240]]
	check(not MissionManager.validate(state,world,objects).ok,"route gap rejected")
	state.data.route=saved
	state.data.route[0]=[400,1100]
	check(not MissionManager.validate(state,world,objects).ok,"start anchor required")
	state.data.route=saved.duplicate(true)
	var marker=world.route
	marker.restore()
	var length=marker.length_used()
	check(length>1000 and length<3600,"limited cord budget sufficient")
	marker.undo()
	check(marker.length_used()<length,"route editing refunds cord")
	state.data.mission="reported"
	marker.undo()
	check(state.data.mission=="active","editing invalidates submitted report")
	state.data.route=[]
	marker.restore()
	check(marker.append(MissionManager.START),"first peg")
	check(not marker.append(MissionManager.START+Vector2(100,0)),"no remote cord placement")
	var flags=world.flags
	check(flags.toggle(Vector2(300,1100)),"physical flag placement")
	check(flags.flags.size()==1,"separate flag node")
	check(flags.flags[0] is PhysicalFlag and flags.flags[0].get_child_count()==1,"flag owns sprite")
	check(flags.toggle(Vector2(304,1100)) and state.data.flags.is_empty(),"flag removal")
	flags.toggle(Vector2(320,1100))
	state.data.mission="active"
	state.data.battery=0.73
	state.save()
	var loaded=WorldState.new()
	check(loaded.data.route.size()==1 and loaded.data.flags.size()==1 and loaded.data.document,"level state persisted")
	check(is_equal_approx(float(loaded.data.battery),0.73),"equipment state persisted")
	check(loaded.data.messages==["first"],"radio archive persisted")
	check(radio.archive().contains("Крот"),"recorded radio transcript")
	var audio=DetectorAudioController.new()
	audio.detector=detector
	root.add_child(audio)
	await create_timer(0.2).timeout
	check(audio.starts==1 and audio.player.playing,"continuous audio stream")
	detector.paused=true
	await create_timer(0.2).timeout
	check(audio.starts==1,"pause does not restart stream")
	world.queue_free()
	audio.queue_free()
	detector.queue_free()
	radio.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("FIELD LOGIC: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
