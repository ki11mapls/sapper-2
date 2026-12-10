extends SceneTree

var app: Node3D

func _initialize() -> void:
	call_deferred("run")

func shot(label: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var result := frame.save_png("res://pumping_station/review/"+label+".png")
	if result != OK:
		push_error("Capture failed: "+label)
		quit(result)

func run() -> void:
	root.size = Vector2i(1440,900)
	app = load("res://pumping_station/main.tscn").instantiate()
	app.save_path = "user://pumping_station_capture_unused.json"
	root.add_child(app)
	await physics_frame
	await physics_frame
	app.set_physics_process(false)
	app.player.set_physics_process(false)
	app.player.set_probe(app.player.position,false)
	app.probe_outline.hide()
	for label in ["Plan","Overview","Station","Ruins","Marsh"]:
		app.show_review(app.get_node("Level/ReviewCameras/"+label))
		await shot(label.to_snake_case())
	app.show_review(null)
	app.briefing = false
	app.message_time = 0
	for data in [["game-south",Vector2(-63.5,72.0),45.0],
		["game-gate",Vector2(17,21.5),12.0],
		["game-interior",Vector2(21.3,-15.0),34.0],
		["game-ruins",Vector2(-52.5,11),34.0],
		["game-intake",Vector2(75.8,8.0),54.0]]:
		var point := Vector3(data[1].x,0.8,data[1].y)
		var ground: Dictionary = app.ground_at(point,1.0)
		if not ground.is_empty(): point.y = ground.position.y
		app.player.position = point
		app.target_angle = data[2]
		app.probe_valid = false
		app.scan_on = false
		app.tool = 2
		if data[0] == "game-south":
			app.tool = 1
			app.scan_on = true
			var source: Vector3 = app.targets[0].pos
			app.aim_at(source)
			app.update_detection(0.8)
			app.message_time = 0
			app.place_marker_at(point+Vector3(1.2,0,0.5),"route",false)
			app.place_marker_at(point+Vector3(0,0,-3.3),"danger",false)
		else:
			app.player.set_probe(point,false)
			app.probe_outline.hide()
		app.update_camera(1,true)
		await shot(data[0])
	print("PUMPING_STATION_CAPTURES_READY")
	quit()
