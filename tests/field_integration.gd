extends SceneTree

var checks=0
var failures=0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: "+label)

func _initialize() -> void:
	WorldState.SAVE_PATH="user://field_integration_v02.json"
	call_deferred("run")

func run() -> void:
	var state=WorldState.new()
	state.reset()
	var app=load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(app.world.dugout,"starts inside dugout")
	app.world.player.position=Vector2(112,200)
	var key=InputEventKey.new()
	key.physical_keycode=KEY_A
	key.pressed=true
	Input.parse_input_event(key)
	for i in range(24): await physics_frame
	key.pressed=false
	Input.parse_input_event(key)
	check(app.world.player.position.x<112 and app.world.player.position.x>=97,"physical movement and dugout collision")
	app.world.player.position=FieldWorld.DUGOUT_OBJECTS.radio+Vector2(0,20)
	app.interact()
	check(app.ui.modal is RadioFace,"physical radio face")
	app.ui.radio_power.pressed.emit()
	var channel=app.ui.modal.get_child(1)
	channel.select(1)
	channel.item_selected.emit(1)
	app.ui.modal.get_child(5).pressed.emit()
	app.radio._process(100)
	check(app.state.data.mission=="assigned","mission from radio")
	app.ui.close()
	app.world.player.position=FieldWorld.DUGOUT_OBJECTS.cabinet+Vector2(0,25)
	app.interact()
	check(app.state.data.prepared,"physical equipment pickup")
	app.state.data.detector_power=true
	app.detector.coil=FieldWorld.DUGOUT_OBJECTS.test
	app.detector._process(1)
	app._process(0.01)
	check(app.state.data.detector_tested,"safe calibration")
	app.show_map()
	check(app.ui.modal is PaperMap,"physical map")
	app.ui.close()
	app.depart()
	await process_frame
	check(not app.world.dugout and app.state.data.mission=="active","transition to swamp")
	app.state.data.detector_power=false
	app.world.player.position=MissionManager.START
	app.gear.selected=2
	app.use_item()
	check(app.world.route.laying and app.state.data.route.size()==1,"route starts physically")
	app.world.route.laying=false
	var knots=[MissionManager.START,Vector2(420,1190),Vector2(420,270),Vector2(1120,270),MissionManager.STATION]
	for i in range(1,knots.size()):
		var distance: float=knots[i-1].distance_to(knots[i])
		var steps=int(ceil(distance/20))
		for j in range(1,steps+1):
			app.world.player.position=knots[i-1].lerp(knots[i],float(j)/steps)
			app.world.route.append(app.world.player.position)
	app.world.player.position=MissionManager.STATION
	app.interact()
	check(app.state.data.document,"story document pickup")
	check(app.report() and app.state.data.mission=="reported","route + document report")
	app.world.flags.toggle(Vector2(450,330))
	app.world.player.position=MissionManager.START
	app.return_home()
	check(app.world.dugout and app.state.data.completed==1,"return and complete")
	check(app.radio.receiving and app.radio.message_id=="ending","debrief radio message")
	app.radio._process(100)
	app.ui.close()
	app.depart()
	check(app.world.flags.flags.size()==1 and app.world.route.line.points.size()>20,"revisit keeps physical work")
	app.report()
	check(app.state.data.mission=="completed" and app.state.data.completed==1,"revisit cannot double-count completion")
	app.persist()
	var loaded=WorldState.new()
	check(loaded.data.location=="swamp" and loaded.data.document and loaded.data.completed==1,"reload progress")
	var hazard=Vector2(710,1010)
	app.world.player.position=hazard
	var previous=int(app.state.data.condition)
	app.process_hazard(0.1)
	check(int(app.state.data.condition)<previous,"soft damage")
	app.process_hazard(3)
	check(int(app.state.data.condition)==previous-28,"standing on hazard not repeated farming")
	check(FieldAnomalies.hazard_at(app.world.objects,hazard),"hazard not removed or revealed")
	check(app.detector_audio.starts==1 and app.ambient.starts==1,"streams survive scene changes")
	app.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("FIELD INTEGRATION: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
