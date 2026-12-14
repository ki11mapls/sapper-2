extends SceneTree

const DT := 1.0/60
var game
var actor
var cat
var mouse: Vector2
var max_drift := 0.0
var count := 0
var bad_casts := 0

func _initialize():
	run.call_deferred()

func click(pressed: bool):
	var e := InputEventMouseButton.new()
	e.position = mouse
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	cat.input_event(e)

func advance(frames: int):
	for i in frames:
		actor.animate_model(Vector3.ZERO,0.,DT)
		cat.tick(DT,mouse)
		count += 1
		for k in ["Spine","Spine2","RightArm","RightForeArm","LeftArm","LeftForeArm"]:
			var transform: Transform3D = actor.bones.get_bone_global_pose(actor.pose.indices[k])
			var drift := absf(transform.basis.determinant()-1.0)
			max_drift = maxf(max_drift,drift)
			if not transform.is_finite() or drift > .001:
				push_error("Bone drift at tick %d %s %s" % [count,k,transform])
				quit(1)
				return false
	return true

func run():
	var scene = load("res://station_sapper/game.tscn").instantiate()
	root.add_child(scene)
	game = scene.get_node("Gameplay/Ascent")
	while not game.ready_to_play: await physics_frame
	if not preload("res://station_sapper/dialogue/test_steps.gd").start(game):
		push_error("Briefing failed")
		quit(1)
		return
	actor = game.player
	cat = game.cat
	scene.set_process(false)
	game.set_physics_process(false)
	actor.set_physics_process(false)
	var completed := 0
	for j in 60:
		game.pointer_pos = actor.position+Vector3.FORWARD.rotated(Vector3.UP,sin(j*.61)*1.2)*3
		mouse = game.camera.unproject_position(game.pointer_pos)
		if not advance(24): return
		click(true)
		if not advance([2,35,110,180][j%4]): return
		if j%5==0:
			cat.cancel()
			continue
		var raised: Vector3 = actor.pose.point("RightHand")
		click(false)
		if cat.phase==cat.Phase.FLIGHT: completed+=1
		if not advance(3): return
		var early: Vector3 = actor.pose.point("RightHand")
		if not advance(9): return
		var forward: Vector3 = actor.pose.point("RightHand")
		if j%4 >= 2 and (raised.y < 1.5 or early.y < 1.5 or raised.z-forward.z < .7):
			bad_casts += 1
		if not advance(68): return
	print("THROW ticks=",count," launches=",completed," max drift=",max_drift," bad casts=",bad_casts)
	scene.queue_free()
	await process_frame
	OS.delay_msec(120)
	quit(0 if completed==48 and bad_casts==0 else 1)
