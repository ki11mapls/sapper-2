extends SceneTree

var failures := 0
var actor
var game
const STEP := 1.0/60

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)

func move(direction: Vector3, speed: float):
	actor.velocity = direction*speed + Vector3.DOWN*.1
	actor.move_and_slide()
	actor.animate_model(direction,speed,STEP)

func run():
	var level = load("res://station_sapper/game.tscn").instantiate()
	root.add_child(level)
	game = level.get_node("Gameplay/Ascent")
	while not game.ready_to_play: await physics_frame
	actor = game.player
	actor.set_physics_process(false)
	game.set_physics_process(false)
	game.cat.reset()
	game.tool = 2
	actor.enabled = true
	var gestures := {}
	for i in 2400:
		actor.animate_model(Vector3.ZERO,0.,STEP)
		if actor.pose.gesture > 0: gestures[actor.pose.variation] = true
	check(gestures.size() >= 2, "idle variation")
	for speed in [actor.WALK,actor.RUN,actor.TOP_SPEED,actor.WALK,0.]:
		for i in 18:
			await physics_frame
			move(Vector3.RIGHT if speed > 0. else Vector3.ZERO,speed)
		check(actor.animator.current_animation == ("idle" if speed==0 else ("walk" if speed<2.5 else "run")), "clip at "+str(speed))
	check(actor.pose.gesture == 0., "interrupt")
	game.tool = 1
	game.scan_on = true
	actor.scanning = true
	var gap := 0.
	for i in 100:
		await physics_frame
		game.aim_at(actor.position+Vector3.FORWARD.rotated(Vector3.UP,.23*sin(.07*i))*2)
		move(Vector3.FORWARD,actor.WALK if i>45 else 0.)
		if i<20: continue
		check(actor.instrument.visible and absf(actor.shaft.scale.z-actor.STEM)<.001,"rigid shaft")
		check(actor.instrument.get_child(2).global_position.distance_to(actor.hand_position(true))<.001,"grip")
		gap = maxf(gap,actor.head.global_position.distance_to(game.probe_pos+Vector3.UP*.17))
	print("Max coil error ",gap)
	check(gap < .05,"coil tracking")
	for kind in ["route","danger"]:
		var pos: Vector3 = actor.position+Vector3.FORWARD+Vector3.RIGHT*(.6 if kind=="route" else -.6)
		check(game.place_marker_at(pos,kind),"accept "+kind)
		var count: int = game.markers.size()
		if count==0: continue
		var mesh = game.markers.back().node.get_child(0)
		for j in 60:
			actor.animate_model(Vector3.ZERO,0.,STEP)
			if j==13: check(mesh.visible and mesh.position.length()>.1,"held")
		check(mesh.visible and mesh.position.is_zero_approx() and actor.instrument.visible,"restored")
		check(game.markers.size()==count,"single event")
	for i in 30:
		actor.set_probe(game.probe_pos,i%2==0)
		actor.animate_model(Vector3.ZERO,0.,STEP)
	for i in 20: actor.animate_model(Vector3.ZERO,0.,STEP)
	check(not actor.instrument.visible,"stowed")
	level.queue_free()
	OS.delay_msec(100)
	await process_frame
	print("MOTION_TEST failures=",failures)
	quit(1 if failures else 0)
