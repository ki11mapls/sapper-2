extends SceneTree

var app
var actor: CharacterBody3D
var failures := 0
var contacts := 0
var ticks := 0

func _initialize() -> void:
	run.call_deferred()

func walk(label: String, path: Array) -> void:
	for dest in path:
		var goal := Vector3(dest[0],0,-dest[1])
		var stalled := 0
		for i in range(750):
			var diff := goal-actor.position
			diff.y = 0
			if diff.length()<0.11:break
			await physics_frame
			var old := actor.position
			var motion := diff.normalized()*4.6
			actor.velocity = Vector3(motion.x,-0.1 if actor.is_on_floor() else actor.velocity.y-0.4,motion.z)
			actor.move_and_slide()
			ticks+=1
			if actor.is_on_floor():contacts+=1
			stalled = stalled+1 if (actor.position-old).dot(diff.normalized())<0.003 else 0
			if stalled>20 or i==749 or actor.position.y < -3:
				print("BLOCK ",label," at ",actor.position," to ",goal)
				failures+=1
				return
	print("PASS ",label," ",actor.position)

func place(pos: Vector3) -> void:
	actor.position=pos+Vector3.UP*.1
	actor.velocity=Vector3.ZERO
	for i in range(12):
		await physics_frame
		actor.velocity.y=-2
		actor.move_and_slide()

func run() -> void:
	app=load("res://old_pumping_station/level.tscn").instantiate()
	root.add_child(app)
	actor=app.player
	var start: Vector3 = actor.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	for f in range(48):await physics_frame
	key.pressed = false
	Input.parse_input_event(key)
	await physics_frame
	if actor.position.distance_to(start)<1.0 or not actor.is_on_floor():
		push_error("Player controller movement failed")
		quit(1)
		return
	print("Controller W: ",actor.position.distance_to(start)," m")
	app.set_process(false)
	actor.set_physics_process(false)
	await physics_frame
	assert(app.markers.get_child_count()==14 and app.cutaway.size()==6)
	var land=app.get_node("Environment/Terrain").get_child(0)
	var colors=land.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	print("Terrain ",colors.size()," ",colors[0]," ",colors[50000])
	await place(app.markers.get_node("MARKER_PLAYER_SPAWN").position)
	await walk("lower",[[37,26],[28,40],[34,47],[48,51]])
	var west:=actor.position
	await walk("ascent",[[55,52],[76,51],[91,50],[94,54]])
	var east:=actor.position
	await walk("ridge",[[85,62],[58,63],[53,68],[61,76],[79,79],[88,82],[83,87],[67,90],[66,95],[78,101],[94,102],[111,106],[119,102],[127,90],[136,85],[143.5,85],[143.5,91],[147,96]])
	await place(app.markers.get_node("MARKER_NPC_OPERATOR").position)
	await walk("entry",[[152.77,100],[152.77,105.45]])
	var inside:=actor.position
	await walk("pump hall",[[155.55,105.45],[156,109]])
	await place(inside)
	await walk("operator",[[151.6,105.45],[151.6,106.15],[149,106.15]])
	await place(inside)
	await walk("electrical",[[151.6,105.45],[151.6,109.86],[149,109.86]])
	await place(west)
	await walk("west",[[38,54],[30,55],[27,58],[21,58]])
	await place(east)
	await walk("B",[[108,57],[113,67],[118,71],[126,73]])
	await place(app.markers.get_node("MARKER_TUTORIAL").position)
	await walk("A",[[28,40],[34,47],[45,42],[52,37],[60,36]])
	await place(Vector3(141,30.05,-118))
	await walk("service",[[141,130],[111,130]])
	print("physics frames ",ticks," grounded ",contacts," failures ",failures)
	quit(1 if failures else 0)



