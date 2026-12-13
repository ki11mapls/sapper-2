extends SceneTree

var app
var game
var actor: CharacterBody3D
var faults := 0
var frames := 0
var visits := 0
var air := 0
const STEP := 1.0/60

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		faults+=1
		push_error(label)

func load_run():
	app=load("res://old_pumping_station/game.tscn").instantiate()
	root.add_child(app)
	game=app.get_node("Gameplay/Ascent")
	actor=app.player
	while not game.ready_to_play:await physics_frame
	app.set_process(false)
	game.set_physics_process(false)
	actor.set_physics_process(false)
	game.briefing=false
	app.follow(true)
	var training:Vector3=game.targets[0].pos
	check(game.cursor_ground(app.camera.unproject_position(training)).distance_to(training)<.05,"start cursor")
	game.scan_on=true
	for i in 8:await step(Vector3.ZERO)
	frames=0
	air=0

func step(direction: Vector3):
	await physics_frame
	actor.velocity=direction*2
	actor.velocity.y=-.1 if actor.is_on_floor() else actor.velocity.y-24*STEP
	actor.move_and_slide()
	frames+=1
	if not actor.is_on_floor():air+=1
	game.check_danger()
	if not game.failed:game.update_report(STEP)

func interact():
	if game.needs().x>0:
		for t in game.targets:
			if game.stage!=t.stage or game.marked(t):continue
			var d:=actor.position.distance_to(t.pos)
			if d>2.42 or d<1.15:continue
			game.aim_at(t.pos)
			if not game.probe_valid or game.probe_pos.distance_to(t.pos)>.15:continue
			for i in 41:
				await step(Vector3.ZERO)
				game.update_detection(STEP)
			if not t.found:continue
			check(game.signal_strength>.8,"signal response")
			if game.place_marker_at(game.probe_pos,"danger"):
				visits+=1
				break
	if game.needs().y>0 and actor.position.distance_to(game.objective_position)<6.5:
		if game.markers.any(func(m):return m.kind=='route' and actor.position.distance_to(m.pos)<1.9):return
		game.aim_at(actor.position+Vector3.BACK*0.8)
		if game.probe_valid:game.place_marker_at(game.probe_pos,"route")

func follow(points:Array,actions:bool) -> bool:
	for pt in points:
		var goal:=Vector3(pt[0],0,-pt[1])
		var stop:=0
		for i in 1600:
			var delta:=goal-actor.position
			delta.y=0
			if delta.length()<.09:break
			if actions and frames%10==0:await interact()
			var from:=actor.position
			await step(delta.normalized())
			if game.failed:
				check(false,"triggered at "+str(actor.position))
				return false
			stop=stop+1 if actor.position.distance_to(from)<.002 else 0
			if stop>16 or i==1599:
				check(false,"blocked "+str(actor.position)+" toward "+str(pt))
				return false
	return true

func complete(variant:int):
	await load_run()
	visits=0
	var prev=game.spawn_position
	for i in game.stages.size():
		var info=game.stages[i]
		for path in info.paths:
			check(Vector2(path[0][0],path[0][1]).distance_to(Vector2(prev.x,-prev.z))<.1,"graph start")
			check(Vector2(path[-1][0],path[-1][1]).distance_to(Vector2(info.goal.x,-info.goal.z))<.1,"graph end")
		prev=info.goal
		var route=info.paths[mini(variant,info.paths.size()-1)]
		if not await follow(route,true):break
		print("stage ",i," actual ",game.stage," markers ",game.markers.size()," remaining ",game.needs()," position ",actor.position)
		if game.stage==i and not game.completed:
			check(false,"no advance "+str(i))
			break
	check(game.completed and visits==6,"completion")
	print("RUN ",variant," seconds ",frames*STEP," air ",air," scans ",visits)
	app.queue_free()
	await process_frame

func checks():
	await load_run()
	check(game.targets.size()>1 and game.level.markers.get_child_count()==14,"scene")
	actor.position=game.anchor("MARKER_NPC_OPERATOR")
	game.update_report(4)
	check(game.stage==0 and not game.completed and actor.position.distance_to(game.spawn_position)<1,"shortcut")
	await follow(game.stages[0].paths[0],true)
	check(game.stage==1 and game.links.size()>=1,"tutorial and rope")
	var saved=game.markers.size()
	var temp:=actor.position+Vector3.RIGHT*1.35
	game.aim_at(temp)
	check(game.place_marker_at(game.probe_pos,"route"),"extra flag")
	check(game.remove_marker_at(game.probe_pos) and game.markers.size()==saved,"remove flag")
	var victim=game.targets[1]
	actor.position=victim.pos+Vector3.UP*.02
	for i in 5:await physics_frame
	check(game.failed and victim.spent and game.flash>0,"death")
	game.wake_from_nightmare()
	for i in 4:await physics_frame
	check(not game.failed and not victim.spent and game.markers.size()==saved and game.links.size()>0 and game.stage==1,"restore")
	game.debug_input(KEY_F10)
	game.debug_input(KEY_F1)
	game.debug_input(KEY_F2)
	check(game.mines_visible and game.immune and debug_collisions_hint,"developer controls")
	actor.position=victim.pos
	for i in 5:await physics_frame
	check(not game.failed,"immunity")
	actor.position=game.spawn_position
	game.debug_input(KEY_F10)
	check(not game.immune and not debug_collisions_hint and not game.mines_visible,"debug cleanup")
	for branch in game.config.branches:
		game.stage=int(branch.unlock)
		game.objective_position=game.stages[game.stage].goal
		actor.position=game.surface(branch.points[0])+Vector3.UP*.04
		var reached=await follow(branch.points,false)
		check(reached and actor.position.distance_to(game.anchor(branch.to))<.3,branch.to)
		print(branch.to," ",reached)
		for t in game.targets:check(t.pos.distance_to(game.anchor(branch.to))>5,"free pad")
	var terrain=app.get_node("Environment/Terrain").get_child(0)
	check(terrain.get_surface_override_material(0) is ShaderMaterial and terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR].size()==287809,"terrain colors")
	app.queue_free()
	await process_frame

func run():
	await checks()
	for variant in 2:await complete(variant)
	print("ASCENT_TEST failures=",faults)
	quit(1 if faults else 0)



