extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene = load("res://old_pumping_station/level.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	var folder := "res://level_pipeline/output/godot_previews/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for item in [["01_spawn","PLAYER_SPAWN"],["02_lower","TUTORIAL"],["03_ascent","MAIN_DANGER_ASCENT"],["04_terrace","INTERACTION_B"],["05_gate","STATION_APPROACH"],["06_yard","NPC_OPERATOR"],["07_hall","PUMP_HALL"],["08_river",Vector3(112,0.17,-3)],["09_service","LEVEL_END"],["10_forest",Vector3(76,27,-138)],["11_bank",Vector3(197,4,-59)]]:
		var pos: Vector3 = item[1] if item[1] is Vector3 else scene.markers.get_node(("" if item[1]=="MAIN_DANGER_ASCENT" else "MARKER_")+item[1]).position
		if item[0] in ["10_forest","11_bank"]:
			var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*30,pos-Vector3.UP*30,1)
			pos = scene.get_world_3d().direct_space_state.intersect_ray(ray).position
		scene.player.position = pos + Vector3.UP*0.08
		scene.player.velocity = Vector3.ZERO
		scene.follow(true)
		for t in range(10):await physics_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(folder+item[0]+".png")!=OK:
			quit(1)
			return
		print(item[0]," pos=",scene.player.position," floor=",scene.player.is_on_floor()," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," fps=",Engine.get_frames_per_second())
	# Exclude screenshot readback and pipeline warm-up from the timing sample.
	for key in ["PLAYER_SPAWN","NPC_OPERATOR","PUMP_HALL"]:
		scene.player.position=scene.markers.get_node("MARKER_"+key).position + Vector3.UP*0.04
		scene.follow(true)
		for f in range(12):await process_frame
		var start := Time.get_ticks_usec()
		for f in range(60):await process_frame
		print("BENCH ",key," FPS ",60000000.0/(Time.get_ticks_usec()-start)," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()



