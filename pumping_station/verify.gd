extends SceneTree

const Layout = preload("res://pumping_station/layout.gd")
const Corridor = preload("res://pumping_station/corridor_profile.gd")
const SAVE := "res://build/pump-test-progress.json"

var app: Node3D
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checks += 1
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

func wheel(direction: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = direction
	event.pressed = true
	event.factor = 1.0
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func hazard_positions(scene: Node3D) -> Array:
	return scene.targets.filter(func(t: Dictionary) -> bool: return t.has("area")).map(
		func(t: Dictionary) -> Vector3: return t.pos)

func profile_check(profile: int, expected_positions: Array) -> void:
	var scene: Node3D = load("res://pumping_station/main.tscn").instantiate()
	scene.density_profile = profile
	scene.save_path = SAVE+".profile"
	root.add_child(scene)
	for tick in 5: await physics_frame
	var count: int = expected_positions.size()
	check(scene.hazard_counts() == Vector4i(count,count,0,0) and hazard_positions(scene) == expected_positions,
		"Profile %s reproduces %d positions" % [scene.PROFILE_NAMES[profile],count])
	scene.queue_free()
	await process_frame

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
	app.density_profile = 2
	app.save_path = SAVE
	root.add_child(app)
	for tick in 20: await physics_frame
	app.set_physics_process(false)
	app.player.set_physics_process(false)
	check(app.active() and app.player.is_on_floor(),"Playable south spawn on collision")
	check(app.camera.current and is_equal_approx(app.camera.rotation_degrees.x,-35.26439),
		"Existing 3/4 orthographic camera")
	check(is_equal_approx(app.camera.size,34.0/1.75) and is_equal_approx(app.camera.rotation_degrees.y,45.0),
		"Initial camera is 1.75x closer at the same azimuth")
	for i in 30: wheel(MOUSE_BUTTON_WHEEL_UP)
	var previous_size: float = app.camera.size
	app.update_camera(1.0/60)
	check(app.target_zoom == app.min_camera_size and app.camera.size > app.min_camera_size
		and app.camera.size < previous_size,"Wheel reaches the lower limit with smooth interpolation")
	app.update_camera(2.0)
	check(app.camera.size == app.min_camera_size,"Camera settles at the lower zoom limit")
	for i in 35: wheel(MOUSE_BUTTON_WHEEL_DOWN)
	app.update_camera(2.0)
	check(app.target_zoom == app.max_camera_size and app.camera.size == app.max_camera_size,
		"Wheel reaches the upper zoom limit")
	var from: Vector3 = app.focus
	app.player.position.x += 3.0
	app.update_camera(1.0/60)
	check(app.focus.x > from.x and app.focus.x < app.player.position.x,"Camera follows player smoothly")
	app.player.position = app.spawn_position
	app.target_zoom = app.default_camera_size
	app.update_camera(0.0,true)
	var initial_positions := hazard_positions(app)
	check(app.hazard_counts() == Vector4i(20,20,0,0),"Stress Test starts with 20 active hazards")
	check(initial_positions.all(func(p: Vector3) -> bool:
		return p.is_equal_approx(app.hazard_ground(Vector2(p.x,p.z)))),"All hazards sit on clear, physical terrain")
	check(not app.mines_visible and not app.debug_banner.visible and not app.debug_stats.visible,
		"Debug overlays start disabled")
	key(KEY_F6,true)
	key(KEY_F6,false)
	key(KEY_F10,true)
	key(KEY_F10,false)
	app.refresh_debug()
	check(app.debug_banner.visible and "Stress Test" in app.debug_stats.text and
		app.targets.filter(func(t: Dictionary) -> bool: return t.has("area")).all(
			func(t: Dictionary) -> bool: return t.area.indicator.visible),"F6 reveals all hazards and F10 enables stats")
	key(KEY_F6,true)
	key(KEY_F6,false)
	check(not app.debug_banner.visible and not app.targets.back().area.indicator.visible,"F6 hides debug indicators")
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
	var target: Dictionary = app.targets.filter(func(t: Dictionary) -> bool: return t.has("area"))[0]
	var source: Vector3 = target.pos
	app.player.position = plan.at(Vector2(source.x,source.z+1.6),0.05)
	app.scan_on = true
	app.aim_at(source)
	app.update_detection(0.8)
	check(app.signal_strength>0.85 and target.found and app.hazard_counts().z==1,
		"Detector localizes a hazard and counts it once")
	app.scan_on = false
	app.update_detection(0.1)
	app.scan_on = true
	app.update_detection(0.8)
	check(target.node == null and not target.area.indicator.visible and app.hazard_counts().z==1,
		"Rescanning leaves no gameplay square or extra discovery")
	check(app.place_marker_at(source,"route") and app.place_marker_at(source+Vector3(0.95,0,0),"danger"),
		"Both marker types place on uneven terrain")
	check(app.save_checkpoint(false),"Save checkpoint with marker state")
	key(KEY_F6,true)
	key(KEY_F6,false)
	app.player.position = source
	for tick in 8: await physics_frame
	check(app.failed and app.flash>0.0 and not app.player.enabled and app.impact_audio.stream != null,
		"Physics overlap reaches failure, flash and existing impact playback")
	check(app.hazard_counts() == Vector4i(20,19,1,1) and not target.area.monitoring
		and not target.area.indicator.visible,"Triggered hazard disables its collision monitoring and indicator")
	var old_flash: float = app.flash
	app.on_hazard_entered(app.player,target)
	check(app.flash == old_flash,"A spent hazard cannot trigger twice")
	for tick in 60: await physics_frame
	app.wake_delay = 0.0
	key(KEY_R,true)
	key(KEY_R,false)
	for tick in 3: await physics_frame
	check(not app.failed and app.player.position.is_equal_approx(app.spawn_position) and app.markers.size()==2,
		"Restart restores spawn and checkpoint")
	check(app.hazard_counts() == Vector4i(20,20,1,0) and target.area.monitoring
		and target.node == null and target.area.indicator.visible,"Restart rearms hazards without restoring gameplay squares")
	var removed: Dictionary = app.targets.back()
	removed.area.queue_free()
	await process_frame
	await process_frame
	check(app.hazard_counts().x==19 and removed.area == null and removed.spent,"Removed hazard leaves debug and detector")
	app.add_hazard(removed.pos)
	check(app.hazard_counts().x==20 and app.targets.back().area.indicator.visible,"New active hazard inherits debug visibility")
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
	await profile_check(0,initial_positions.slice(0,5))
	await profile_check(1,initial_positions.slice(0,10))
	await profile_check(2,initial_positions)
	await check_corridor()
	print("PUMPING_STATION_VERIFY checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)

func check_corridor() -> void:
	app = load("res://pumping_station/main.tscn").instantiate()
	app.save_path = SAVE+".corridor"
	root.add_child(app)
	for tick in 12: await physics_frame
	var positions := hazard_positions(app)
	check(app.density_profile==3 and app.hazard_counts()==Vector4i(150,150,0,0),
		"Narrow Passages is the default with 150 hazards")
	check(positions.all(func(p: Vector3) -> bool:
		return (p.is_equal_approx(app.hazard_ground(Vector2(p.x,p.z))) and
			Corridor.distance_to_path(Vector2(p.x,p.z))>=Corridor.CLEARANCE)),
		"All 150 hazards occupy valid ground and leave corridor clearance")
	app.player.set_physics_process(false)
	var route := Corridor.ENTRY+Corridor.APPROACH.slice(1)
	await walk(route,"Full narrow route from spawn to the objective with live hazards")
	check(app.at_radio() and not app.failed,"Player survives the route to the objective")
	var edge := Vector3.INF
	for p: Vector3 in positions:
		if p.z > 36.0 and p.z < 45.0 and Corridor.distance_to_path(Vector2(p.x,p.z))<1.46:
			edge = p
			break
	check(edge.is_finite(),"Tight turn has a hazard on its flank")
	if edge.is_finite():
		var approach: Vector2
		var closest := INF
		for i in range(1,Corridor.APPROACH.size()):
			var q := Geometry2D.get_closest_point_to_segment(Vector2(edge.x,edge.z),Corridor.APPROACH[i-1],Corridor.APPROACH[i])
			if q.distance_to(Vector2(edge.x,edge.z)) < closest:
				closest = q.distance_to(Vector2(edge.x,edge.z))
				approach = q
		await walk([approach,Vector2(edge.x,edge.z)],"Cut from the safe line to its flank")
		for tick in 4: await physics_frame
		check(app.failed and app.hazard_counts().w==1,"Stepping off the narrow route triggers a mine")
	app.queue_free()
	await process_frame
	for count in [100,150,200]:
		app = load("res://pumping_station/main.tscn").instantiate()
		app.corridor_hazard_count = count
		app.save_path = SAVE+".corridor"
		root.add_child(app)
		for tick in 5: await physics_frame
		check(app.hazard_counts().x==count and (count!=150 or hazard_positions(app)==positions),
			"Corridor fills requested %d hazards reproducibly" % count)
		app.queue_free()
		await process_frame
