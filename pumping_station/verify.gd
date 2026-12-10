extends SceneTree

const Layout = preload("res://pumping_station/layout.gd")
const SAVE := "res://build/pump-test-progress.json"

var app: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if condition: print("OK  ",label)
	else:
		failures += 1
		push_error(label)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func ground(p: Vector2) -> Vector3:
	var hit: Dictionary = app.ground_at(Vector3(p.x,0.7,p.y),1.2)
	if hit.is_empty(): return Vector3.INF
	return hit.position

func walk(points: Array, label: String) -> void:
	app.player.position = ground(points[0])+Vector3.UP*0.06
	app.player.velocity = Vector3.ZERO
	await physics_frame
	for goal in points.slice(1):
		var start := Vector2(app.player.position.x,app.player.position.z)
		var max_steps := ceili(start.distance_to(goal) * 28) + 35
		for i in max_steps:
			var body: CharacterBody3D = app.player
			var point := Vector2(body.position.x,body.position.z)
			var offset: Vector2 = goal-point
			if offset.length() <= 0.13: break
			var step := offset.normalized()*4.6
			body.velocity = Vector3(step.x,-0.1 if body.is_on_floor() else body.velocity.y-0.4,step.y)
			body.move_and_slide()
			await physics_frame
		if Vector2(app.player.position.x,app.player.position.z).distance_to(goal)>0.20:
			check(false,"%s / stalled toward %s from %s" % [label,goal,app.player.position])
			return
	check(true,label)

func run() -> void:
	if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(SAVE)
	app = load("res://pumping_station/main.tscn").instantiate()
	app.save_path = SAVE
	root.add_child(app)
	for tick in 20: await physics_frame
	app.set_physics_process(false)
	app.player.set_physics_process(false)
	check(app.active() and app.player.is_on_floor(),"Playable south spawn on collision")
	check(app.camera.current and is_equal_approx(app.camera.rotation_degrees.x,-35.26439),
		"Existing 3/4 orthographic camera")
	key(KEY_F7,true)
	key(KEY_F7,false)
	check(not app.active() and is_equal_approx(app.review_camera.rotation_degrees.x,-90.0),"Vertical review camera pauses play")
	key(KEY_F9,true)
	key(KEY_F9,false)
	check(app.active() and app.camera.current,"Resume gameplay camera")
	var plan := Layout.new()
	await walk([Vector2(-64.5,73),Vector2(-64,69),Vector2(-58,54),Vector2(-47,48),Vector2(-32,46),
		Vector2(-19,38),Vector2(-9,34),Vector2(6,31),Vector2(14,27),Vector2(17,21),
		Vector2(17,16),Vector2(24,12),Vector2(26,9)],"South road, junction, main gate and control point")
	check(app.at_radio(),"Objective reachable from entrance")
	await walk([Vector2(-64,70),Vector2(-58,54),Vector2(-53,39),Vector2(-56,29),Vector2(-67,17),
		Vector2(-77,5),Vector2(-83,-10),Vector2(-84,-23),Vector2(-78,-36),Vector2(-67,-47),
		Vector2(-52,-53),Vector2(-33,-54),Vector2(-20,-58),Vector2(-14,-67),Vector2(-13,-78)],
		"West road through northern exit approach")
	await walk([Vector2(20,1),Vector2(20,-8.7),Vector2(20,-14),Vector2(19,-17)],
		"Main building doors and interior")
	app.update_roof_visibility()
	check(not app.roof.visible,"Roof cutaway exposes the interior during play")
	app.show_review(app.get_node("Level/ReviewCameras/Overview"))
	app.update_roof_visibility()
	check(app.roof.visible,"Overview retains roof from inside the building")
	app.show_review(null)
	await walk([Vector2(-52.5,12),Vector2(-52.5,8),Vector2(-52.5,4),Vector2(-50.5,4),
		Vector2(-50.5,0),Vector2(-54,-3.6),Vector2(-60,-3.6),Vector2(-62,-1)],
		"Ruin entrance and internal passages")
	await walk([Vector2(59,7.5),Vector2(64,7.5),Vector2(69,7.9),Vector2(74.4,7.9),
		Vector2(76.5,8.5),Vector2(82.5,7.6)],"Intake walkway and platform")
	await walk([Vector2(44,40),Vector2(45,46),Vector2(46,50),Vector2(45,54)],
		"Mud bank and submerged ground")
	check(ground(Vector2(45,54)).y<Layout.WATER,"Water is above submerged collision")
	check(is_finite(ground(Vector2(35.5,62)).y) and ground(Vector2(35.5,62)).y > Layout.WATER,
		"Island has raised terrain collision")
	check(not app.visible_between(Vector3(-6,1.55,-25),Vector3(-1,1.55,-25)),
		"Fence blocks a ray outside the gate")
	check(not app.visible_between(Vector3(29,1.55,-4),Vector3(29,1.55,-8)),
		"Station masonry blocks a ray")
	var source: Vector3 = app.targets[0].pos
	app.player.position = plan.at(Vector2(source.x,source.z+1.6),0.05)
	app.scan_on = true
	app.aim_at(source)
	app.update_detection(0.8)
	check(app.signal_strength>0.85 and app.targets[0].found,"Detector finds a source within physical probe reach")
	check(app.place_marker_at(source,"route") and app.place_marker_at(source+Vector3(0.95,0,0),"danger"),
		"Both marker types place on uneven terrain")
	check(app.save_checkpoint(false),"Save checkpoint with marker state")
	var hazard: Vector3 = app.targets.back().pos
	app.player.position = hazard
	app.check_danger()
	check(app.failed,"Abstract hazard uses existing failure state")
	app.wake_from_nightmare()
	check(not app.failed and app.player.position.is_equal_approx(app.spawn_position) and app.markers.size()==2,
		"Restart restores spawn and checkpoint")
	app.player.position = app.objective_position+Vector3(0,0.05,0.6)
	key(KEY_E,true)
	app.update_report(0.5)
	key(KEY_E,false)
	app.update_report(0.1)
	check(not app.completed and is_zero_approx(app.report_progress),"Releasing E cancels objective interaction")
	key(KEY_E,true)
	app.update_report(2.1)
	key(KEY_E,false)
	check(app.completed,"Holding E at control point completes the level")
	DirAccess.remove_absolute(SAVE)
	app.queue_free()
	await process_frame
	await process_frame
	print("PUMPING_STATION_VERIFY failures=",failures)
	quit(1 if failures>0 else 0)
