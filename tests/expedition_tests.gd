extends SceneTree
var checks=0
var failures=0
func verify(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures+=1; printerr("FAIL: "+label)
func _initialize() -> void:
	WorldState.SAVE_PATH="user://test_expedition_v03.json"
	call_deferred("run")
func run() -> void:
	var state=WorldState.new()
	state.reset()
	var app=load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.state.data.prepared=true
	app.state.data.mission="active"
	app.state.data.map_seen=true
	app.state.data.detector_tested=true
	app.state.data.detector_power=true
	app._process(0.01)
	verify(app.world.player.speed==90,"no detector slowdown")
	verify(app.world.player.get_script().resource_path=="res://field/visual_player.gd","production uses fresh character")
	verify(app.world.y_sort_enabled,"world depth sorting enabled")
	verify(GameArt.manifest.size()==8,"complete modular kit loaded")
	app.world.player.position=Vector2(310,220)
	var key=InputEventKey.new()
	key.physical_keycode=KEY_D
	key.pressed=true
	Input.parse_input_event(key)
	for i in range(24): await physics_frame
	key.pressed=false
	Input.parse_input_event(key)
	verify(app.world.player.position.x>340,"actual movement with active detector")
	app.world.player.position=Vector2(112,200)
	key=key.duplicate()
	key.physical_keycode=KEY_A
	key.pressed=true
	Input.parse_input_event(key)
	for i in range(24): await physics_frame
	key.pressed=false
	Input.parse_input_event(key)
	verify(app.world.player.position.x>=97 and app.world.player.position.x<110,"wall physics and sliding body")
	app.paused=true
	app._process(0.01)
	var hunger=app.state.data.hunger
	var battery=app.state.data.battery
	await create_timer(0.1).timeout
	verify(app.state.data.hunger==hunger and app.state.data.battery==battery,"pause freezes resources")
	app.paused=false
	app.change_level(false)
	var world=app.world
	var flags=world.flags
	verify(world.light.shader.resource_path=="res://assets/game_light.gdshader","fresh production lighting")
	verify(world.route.z_index>0 and world.route.z_index<world.player.z_index,"cord above ground and below actors")
	flags.selected="white"
	flags.toggle(Vector2(288,1190))
	flags.toggle(Vector2(360,1190))
	verify(world.route.edges.size()==1,"automatic white connection")
	verify(app.state.data.stock_white==46,"white resource consumed")
	flags.selected="red"
	flags.toggle(Vector2(320,1160))
	verify(world.route.edges.size()==1 and app.state.data.stock_red==23,"red excluded")
	flags.toggle(Vector2(320,1160))
	verify(app.state.data.stock_red==24,"red pickup")
	flags.selected="white"
	flags.toggle(Vector2(360,1190))
	verify(world.route.edges.is_empty() and app.state.data.stock_white==47,"delete rebuild")
	world.obstacles.append(Rect2(320,1170,12,40))
	flags.toggle(Vector2(360,1190))
	verify(world.route.edges.is_empty(),"no cord through obstacle")
	world.obstacles.pop_back()
	verify(not flags.toggle(Vector2(-20,-20)),"invalid placement")
	var branch=[]
	for p in [Vector2(500,500),Vector2(580,500),Vector2(500,580),Vector2(420,500)]: branch.append({"type":"white","position":WorldState.pack(p)})
	var saved_obstacles=world.obstacles.duplicate()
	world.obstacles.clear()
	var branches=RouteMarkerSystem.build_edges(branch,world,130)
	verify(branches.size()==3,"branch support without web cycles")
	verify(RouteMarkerSystem.build_edges(branch,world,60).is_empty(),"maximum distance")
	world.obstacles.assign(saved_obstacles)
	app.state.data.flags=[]
	flags.restore()
	var knots=[MissionManager.START,Vector2(420,1190),Vector2(420,270),Vector2(1120,270),MissionManager.STATION]
	for i in range(1,knots.size()):
		var count=ceili(knots[i-1].distance_to(knots[i])/90)
		for j in range(count): flags.toggle(knots[i-1].lerp(knots[i],float(j)/count))
	flags.toggle(MissionManager.STATION)
	app.state.data.document=true
	verify(app.report(),"full network mission valid")
	var old_objects=HazardGeneration.encode(world.objects)
	app.return_home()
	app.ui.close()
	app.state.data.components=1
	app.world.player.position=FieldWorld.DUGOUT_OBJECTS.bench+Vector2(0,20)
	app.interact()
	verify(app.state.data.battery==1 and "visual" in app.state.data.equipment_modules,"recharge and module")
	ExpeditionSystem.tick(app.state,100)
	verify(app.state.data.hunger<100 and app.state.data.energy<100,"needs decrease")
	verify(ExpeditionSystem.eat(app.state) and app.state.data.hunger==100,"food")
	ExpeditionSystem.sleep(app.state)
	var loaded=WorldState.new()
	verify(loaded.data.completed==1 and loaded.data.flags.size()>15,"sleep persists")
	verify(loaded.data.energy==100,"sleep energy")
	app.change_level(false)
	verify(HazardGeneration.encode(app.world.objects)==old_objects,"revisit stable")
	var locked=app.state.data.locked.duplicate()
	var food=app.state.data.food
	app.state.data.food=0
	app.state.data.flags=[]
	app.state.data.document=false
	await app.nightmare()
	verify(app.world.dugout and app.world.player.position==Vector2(170,225),"death bed")
	verify(app.state.data.food==food and app.state.data.document and app.state.data.flags.size()>15,"rollback resources")
	verify(app.state.data.hazards!=old_objects,"unlocked reshuffle")
	var preserved=true
	for object in old_objects:
		if HazardGeneration.region(WorldState.point(object.position)) in locked and not object in app.state.data.hazards: preserved=false
	verify(preserved,"locked hazards fixed")
	loaded=WorldState.new()
	var restored=loaded.data.hazards.size()==app.state.data.hazards.size()
	for i in range(loaded.data.hazards.size()):
		restored=restored and WorldState.point(loaded.data.hazards[i].position).is_equal_approx(WorldState.point(app.state.data.hazards[i].position))
	verify(loaded.data.location=="dugout" and restored,"death layout reload")
	app.state.data.regen_enabled=false
	app.state.commit()
	var fixed=app.state.data.hazards.duplicate(true)
	await app.nightmare()
	verify(app.state.data.hazards==fixed,"regen disabled")
	app.change_level(false)
	for seed_value in range(20):
		app.state.data.hazard_seed=seed_value
		app.state.data.locked=[]
		app.state.data.hazards=[]
		var generated=HazardGeneration.generate(app.state,app.world)
		verify(generated.size()>80,"dense threat field")
		verify(not FieldAnomalies.hazard_at(generated,MissionManager.START),"safe start")
		verify(MissionManager.validate(app.state,app.world,generated).ok,"bypass reachable")
	app.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("EXPEDITION: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
