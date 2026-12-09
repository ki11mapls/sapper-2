extends SceneTree

var app: Node3D

func _initialize() -> void:
	call_deferred("run")

func capture(filename: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/gdd-" + filename + ".png")

func scan_line(a: Vector3, b: Vector3) -> void:
	var steps := maxi(1, int(ceil(a.distance_to(b) / 0.35)))
	for i in range(steps + 1):
		var point := a.lerp(b, float(i) / steps)
		app.player.position = point + Vector3(0, 0.05, 1.8)
		app.scan_on = true
		app.aim_at(point)
		app.update_detection(0.3)

func run() -> void:
	root.size = Vector2i(1440, 900)
	app = load("res://blockout3d/main.tscn").instantiate()
	app.save_path = "res://build/gdd-capture-save.json"
	root.add_child(app)
	await physics_frame
	await physics_frame
	app.new_mission()
	app.set_physics_process(false)
	app.player.set_physics_process(false)
	await capture("briefing")
	app.briefing = false
	app.player.position = Vector3(0, 0.05, 61)
	app.scan_on = true
	app.player.scanning = true
	app.aim_at(Vector3(0, 0, 59))
	app.update_detection(0.8)
	app.place_marker_at(Vector3(1, 0, 60), "danger", false)
	for pos in [Vector3(-3, 0, 66), Vector3(-6, 0, 63), Vector3(-6, 0, 57)]: app.place_marker_at(pos, "route", false)
	app.update_camera(1, true)
	await capture("manual-search")
	var route: Array[Vector3] = [Vector3(-6, 0, 51)]
	for z in range(45, -70, -6): route.append(Vector3(-6, 0, z))
	route.append(Vector3(-3, 0, -72))
	for pos in route: app.place_marker_at(pos, "route", false, false)
	app.rebuild_links()
	var previous: Vector3 = app.SPAWN
	for marker in app.markers:
		if marker.kind != "route": continue
		scan_line(previous, marker.pos)
		previous = marker.pos
	scan_line(previous, app.DESTINATION)
	app.map_open = true
	await capture("map")
	app.map_open = false
	app.scan_on = false
	app.message_time = 0
	app.player.position = app.DESTINATION + Vector3(1.7, 0.05, 1)
	app.player.set_probe(app.player.position, false)
	app.probe_outline.visible = false
	app.update_camera(1, true)
	app.submit_report()
	await capture("report")
	app.completed = false
	app.failed = true
	app.flash = 0
	await capture("nightmare")
	app.hud.visible = false
	app.camera.global_position = Vector3(130, 130, 130)
	app.camera.look_at(Vector3.ZERO)
	app.camera.size = 165
	await capture("overview")
	print("GDD_CAPTURES_READY")
	app.queue_free()
	await process_frame
	if FileAccess.file_exists("res://build/gdd-capture-save.json"): DirAccess.remove_absolute("res://build/gdd-capture-save.json")
	quit()
