extends SceneTree

var checks := 0
var failures := 0
var app: Node3D
const TEST_SAVE := "res://build/gdd-test-progress.json"

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func scan_at(pos: Vector3, duration := 0.8) -> void:
	app.player.position = pos + Vector3(0, 0.04, 1.8)
	app.scan_on = true
	app.aim_at(pos)
	app.update_detection(duration)

func point_at(pos: Vector3) -> void:
	app.update_camera(1, true)
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * app.camera.unproject_position(pos)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func scan_line(a: Vector3, b: Vector3) -> void:
	var steps := maxi(1, int(ceil(a.distance_to(b) / 0.35)))
	for i in range(steps + 1): scan_at(a.lerp(b, float(i) / steps), 0.3)

func clear_state() -> void:
	app.restore({})
	app.failed = false
	app.completed = false
	app.paused = false
	app.briefing = false
	app.map_open = false
	app.player.position = app.SPAWN
	app.player.velocity = Vector3.ZERO

func run() -> void:
	if FileAccess.file_exists(TEST_SAVE): DirAccess.remove_absolute(TEST_SAVE)
	app = load("res://blockout3d/main.tscn").instantiate()
	app.save_path = TEST_SAVE
	root.add_child(app)
	await physics_frame
	await physics_frame
	app.set_physics_process(false)
	app.player.set_physics_process(false)
	check(app.briefing and not app.active(), "Briefing pauses field work until task accepted")
	check(app.get_node("Level").get_child_count() == 237, "Existing 180 x 164 m graybox preserved")
	check(app.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "Camera remains orthographic")
	var axes: Array[Vector2] = []
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var local: Vector3 = app.camera.global_basis.inverse() * axis
		axes.append(Vector2(local.x, local.y).normalized())
	for i in range(3):
		var angle := rad_to_deg(acos(clampf(axes[i].dot(axes[(i + 1) % 3]), -1, 1)))
		check(absf(angle - 120) < 0.01, "Isometric projected angle %d remains 120 degrees" % (i + 1))
	key(KEY_ENTER, true)
	key(KEY_ENTER, false)
	check(app.active(), "Enter accepts assignment")
	check(not app.has_method("clear_mine"), "First assignment has no universal disarm action")
	check(app.markers.is_empty() and app.surveyed.is_empty(), "No automatic route or survey")
	check(app.segment_surveyed(app.walkable_points(app.SPAWN, Vector3(0, 0, 65))), "Staffed starting area does not require surveying under the player's feet")
	check(app.targets.all(func(t: Dictionary) -> bool: return not t.found), "Camera does not reveal hidden targets")
	app.player.position = Vector3(0, 0.05, 61)
	point_at(Vector3(0, 0, 59))
	check(app.cursor_ground().distance_to(Vector3(0, 0, 59)) < 0.05, "Real mouse screen coordinates project onto the intended ground point")
	app._physics_process(0.1)
	check(app.signal_strength > 0.95 and app.probe_pos.distance_to(Vector3(0, 0, 59)) < 0.05, "Mouse input drives the detector head during normal game update")
	clear_state()
	# A nearby mine behind the head produces no signal until the mouse-directed head turns.
	app.player.position = Vector3(0, 0.05, 61)
	app.scan_on = true
	app.aim_at(Vector3(0, 0, 63.5))
	app.update_detection(1)
	check(app.signal_strength == 0 and not app.targets[0].found, "Detector samples the head, not a circle around the hero")
	app.aim_at(Vector3(0, 0, 59))
	app.update_detection(0.25)
	check(app.signal_strength > 0.95 and not app.targets[0].found, "Turning head toward signal changes readout; localization takes time")
	app.update_detection(0.5)
	check(app.targets[0].found, "Sustained sweep localizes unknown signal")
	check(app.message.contains("неизвестен"), "Localized signal does not identify a mine")
	var mine_signal: float = app.signal_strength
	scan_at(Vector3(-3, 0, 63))
	check(is_equal_approx(app.signal_strength, mine_signal), "Metal scrap and mine have indistinguishable proximity signals")
	app.player.position = Vector3(-3, 0.05, 63)
	app.check_danger()
	check(not app.failed, "Metal scrap is harmless to walk over")
	scan_at(Vector3(8, 0, -18))
	check(app.signal_strength == 0, "Low-metal threat has a visual clue instead of a detector signal")
	app.player.position = Vector3(8, 0.05, -18)
	app.check_danger()
	check(app.failed and app.flash > 0, "Silence does not guarantee safety; contact triggers flash and failure")
	clear_state()
	app.player.position = Vector3(-57, 0.05, 39.5)
	app.scan_on = true
	app.aim_at(Vector3(-57, 0, 42))
	check(not app.probe_valid, "Head cannot pass through a building wall")
	app.update_detection(1)
	check(app.signal_strength == 0, "Blocked head cannot detect through wall")
	app.player.position = app.SPAWN
	app.aim_at(Vector3(0, 0, -70))
	check(app.probe_pos.distance_to(app.player.position) <= app.PROBE_REACH + 0.1, "Mouse reach is limited to the physical detector shaft")
	# Both marker types can be placed freely, including before finding a signal.
	app.player.position = app.SPAWN
	key(KEY_2, true)
	key(KEY_2, false)
	point_at(Vector3(-1, 0, 68))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	var click_pos: Vector2 = root.get_final_transform() * app.camera.unproject_position(Vector3(-1, 0, 68))
	click.position = click_pos
	click.global_position = click_pos
	click.pressed = true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = click_pos
	release.global_position = click_pos
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	check(app.marker_count("route") == 1, "Selecting tool and clicking ground places a white marker through real input")
	check(app.markers.size() == 1 and app.markers[0].pos.distance_to(Vector3(-1, 0, 68)) < 0.1, "Click places the marker at the mouse target")
	clear_state()
	check(app.place_marker_at(Vector3(1, 0, 68), "danger"), "Danger flag can mark suspicion before detection")
	check(app.place_marker_at(Vector3(-1, 0, 68), "route"), "White flag can propose a route before survey")
	check(app.links.is_empty(), "Danger flag does not join route ropes")
	check(not app.place_marker_at(Vector3(40, 0, 0), "route"), "Cannot place remote flags")
	check(not app.place_marker_at(Vector3(-1, 0, 68), "route"), "Duplicate marker placement is rejected")
	check(app.remove_marker_at(Vector3(1, 0, 68)), "Player can remove a nearby marker")
	clear_state()
	app.place_marker_at(Vector3(-57, 0, 39), "route", false)
	app.place_marker_at(Vector3(-57, 0, 43), "route", false)
	check(app.links.is_empty(), "Ropes cannot connect through solid walls")
	clear_state()
	app.place_marker_at(Vector3(0, 0, 59), "danger", false)
	app.player.position = Vector3(0, 0.05, 59)
	app.check_danger()
	check(app.failed, "Danger flag does not neutralize threat")
	clear_state()
	# A connected but unexamined route is rejected by the group.
	var route: Array[Vector3] = [Vector3(-3, 0, 66), Vector3(-6, 0, 63)]
	for z in range(57, -70, -6): route.append(Vector3(-6, 0, z))
	route.append(Vector3(-3, 0, -72))
	for pos in route: app.place_marker_at(pos, "route", false, false)
	app.rebuild_links()
	check(not app.route_path().is_empty(), "White flags form a physical chain from base to destination")
	check(app.route_path(true).is_empty(), "Flags alone cannot certify unexamined ground")
	app.player.position = app.DESTINATION
	check(not app.submit_report() and not app.completed, "Radio rejects unexamined route")
	# Sweep the complete intended line with the actual detector, then request verification.
	var previous: Vector3 = app.SPAWN
	for pos in route:
		scan_line(previous, pos)
		previous = pos
	scan_line(previous, app.DESTINATION)
	check(not app.route_path(true).is_empty(), "Continuous manual survey validates a safe bypass")
	app.player.position = app.DESTINATION
	key(KEY_E, true)
	app.update_report(0.5)
	check(app.report_progress > 0 and not app.completed, "Radio report requires holding interaction")
	key(KEY_E, false)
	app.update_report(0.1)
	check(app.report_progress == 0, "Releasing radio action cancels report")
	key(KEY_E, true)
	app.update_report(2.1)
	key(KEY_E, false)
	check(app.completed, "Full radio hold confirms route while all mines remain live")
	check(app.targets.filter(func(t: Dictionary) -> bool: return t.kind != "metal").size() == 31, "Completion requires no mine removal")
	# Coverage must include start/end connectors, hazards remain dangerous to the group.
	app.surveyed.erase(Vector2i(-6, 33))
	check(app.route_path(true).is_empty(), "Gap in examination invalidates the proposed route")
	scan_at(Vector3(-6, 0, 33))
	check(not app.route_path(true).is_empty(), "Examining missing ground repairs the route")
	app.place_marker_at(Vector3(-11, 0, 33), "route", false)
	check(not app.route_path(true).is_empty(), "Unexamined optional branch does not invalidate a verified main route")
	var unsafe_line: Array[Vector3] = app.walkable_points(Vector3(0, 0, 57), Vector3(0, 0, 61))
	check(not unsafe_line.is_empty() and not app.segment_safe(unsafe_line), "Group rejects a physical rope crossing a live mine")
	var visual_line: Array[Vector3] = app.walkable_points(Vector3(8, 0, -20), Vector3(8, 0, -16))
	check(not app.segment_safe(visual_line), "Verification includes threats the detector cannot hear")
	# Save, change field work, die, wake in the hub, and reload from disk.
	clear_state()
	app.place_marker_at(Vector3(-1, 0, 68), "route")
	scan_at(Vector3(0, 0, 67))
	app.player.position = app.SPAWN
	check(app.save_checkpoint(), "Rest at base writes a checkpoint")
	check(app.save_checkpoint(), "Checkpoint can atomically replace an existing save")
	var saved_cells: int = app.surveyed.size()
	app.place_marker_at(Vector3(1, 0, 67), "danger")
	scan_at(Vector3(0, 0, 59))
	app.player.position = Vector3(0, 0.05, 59)
	app.check_danger()
	app.wake_from_nightmare()
	check(app.player.position == app.SPAWN and not app.failed, "Nightmare returns player to the hub")
	check(app.marker_count("route") == 1 and app.marker_count("danger") == 0, "Nightmare preserves saved flags and rolls back later flags")
	check(app.surveyed.size() == saved_cells and not app.targets[0].found, "Nightmare restores saved survey and target knowledge")
	clear_state()
	app.load_checkpoint()
	check(app.marker_count("route") == 1 and app.surveyed.size() == saved_cells, "Disk reload restores checkpoint")
	var loaded := load("res://blockout3d/main.tscn").instantiate() as Node3D
	loaded.save_path = TEST_SAVE
	root.add_child(loaded)
	await physics_frame
	await physics_frame
	loaded.set_physics_process(false)
	check(loaded.marker_count("route") == 1 and loaded.surveyed.size() == saved_cells, "Fresh game startup loads saved geometry after physics world is ready")
	loaded.queue_free()
	app.player.position = Vector3(20, 0, 20)
	check(not app.save_checkpoint(), "Field saving is restricted to the hub")
	# Real input: map and pause halt survey time; the controller still traverses the ramp.
	clear_state()
	key(KEY_M, true)
	key(KEY_M, false)
	var time_before: float = app.elapsed
	app._physics_process(1)
	check(app.map_open and app.elapsed == time_before and not app.player.enabled, "Map pauses movement and examination")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	check(not app.map_open and not app.paused, "Escape closes map without opening pause")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	app._physics_process(1)
	check(app.paused and app.elapsed == time_before, "Pause stops mission time")
	app.paused = false
	app.player.position = Vector3(-59, 0.05, -38)
	app.player.velocity = Vector3.ZERO
	app.player.scanning = false
	app.player.enabled = true
	key(KEY_W, true)
	key(KEY_D, true)
	for frame in range(250):
		app.player._physics_process(1.0 / 60)
		await physics_frame
	key(KEY_W, false)
	key(KEY_D, false)
	check(app.player.position.y > 1.6 and app.player.position.z < -55, "Original platform ramp remains traversable")
	for i in range(app.targets.size()):
		var target: Dictionary = app.targets[i]
		var hit: Dictionary = app.ground_at(target.pos, 0.2)
		check(not hit.is_empty() and absf(hit.position.y - target.pos.y) < 0.15, "Target %02d rests on physical ground" % (i + 1))
	app.new_mission()
	check(app.briefing and app.markers.is_empty() and app.surveyed.is_empty(), "New assignment resets work and opens briefing")
	print("GDD_TESTS: %d checks, %d failures" % [checks, failures])
	app.queue_free()
	await process_frame
	if FileAccess.file_exists(TEST_SAVE): DirAccess.remove_absolute(TEST_SAVE)
	quit(0 if failures == 0 else 1)
