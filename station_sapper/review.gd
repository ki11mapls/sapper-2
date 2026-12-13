extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var label := args[0] if not args.is_empty() else "current"
	var play := label == "game"
	if label in ["presentation","game"]:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.borderless = true
		root.size = Vector2i(1920,1080)
		await process_frame
	var scene = load("res://station_sapper/game.tscn" if play else "res://station_sapper/level.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	var original: Basis = scene.camera.basis
	var folder := "res://level_pipeline/review/"+label+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if play:
		while not scene.get_node("Gameplay/Ascent").ready_to_play: await physics_frame
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.physical_keycode = KEY_ENTER
		enter.pressed = true
		Input.parse_input_event(enter)
		for f in 20: await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"start.png")
		quit()
		return
	if label=="bench":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for item in [["ridge",Vector3(105,12,-63)],["cellar",Vector3(89,11,-56)],["van",Vector3(28,1,-19)],["windows",Vector3(17,7,-61)],["west",Vector3(21,7,-58)],["bend",Vector3(79,16,-79)],["01_spawn","PLAYER_SPAWN"],["02_lower","TUTORIAL"],["03_ascent","MAIN_DANGER_ASCENT"],["04_terrace","INTERACTION_B"],["05_gate","STATION_APPROACH"],["06_yard","NPC_OPERATOR"],["07_hall","PUMP_HALL"],["08_river",Vector3(112,0.17,-3)],["09_service","LEVEL_END"],["10_forest",Vector3(76,27,-138)],["11_bank",Vector3(197,4,-59)]]:
		if label=="bench": break
		scene.set_process(true)
		scene.camera.basis=original
		if label=="trial" and item[0] not in ["ridge","cellar","west","04_terrace","01_spawn","08_river","06_yard","07_hall","bend","10_forest","van","windows"]: continue
		var pos: Vector3 = item[1] if item[1] is Vector3 else scene.markers.get_node(("" if item[1]=="MAIN_DANGER_ASCENT" else "MARKER_")+item[1]).position
		if item[0] in ["10_forest","11_bank","bend","cellar","ridge"]:
			var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*30,pos-Vector3.UP*30,1)
			pos = scene.get_world_3d().direct_space_state.intersect_ray(ray).position
		scene.player.position = pos + Vector3.UP*0.08
		scene.player.velocity = Vector3.ZERO
		scene.follow(true)
		for t in range(10):await physics_frame
		if item[0] in ["van","windows"]:
			scene.set_process(false)
			scene.camera.size=5
			if item[0]=="van":
				scene.camera.position = Vector3(23,2,-17) + Vector3(.74,.58,.61).normalized()*50
				scene.camera.look_at(Vector3(23,2,-17))
			await process_frame
		await RenderingServer.frame_post_draw
		print("VRAM ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		var image := root.get_texture().get_image()
		if image.save_png(folder+item[0]+".png")!=OK:
			quit(1)
			return
		print(item[0]," pos=",scene.player.position," floor=",scene.player.is_on_floor()," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," fps=",Engine.get_frames_per_second())
	if label=="trial":
		quit()
		return
	# Exclude screenshot readback and pipeline warm-up from the timing sample.
	for key in ["PLAYER_SPAWN","NPC_OPERATOR","PUMP_HALL"]:
		scene.player.position=scene.markers.get_node("MARKER_"+key).position + Vector3.UP*0.04
		scene.follow(true)
		for f in range(12):await process_frame
		var start := Time.get_ticks_usec()
		for f in range(60):await process_frame
		print("BENCH ",key," FPS ",60000000.0/(Time.get_ticks_usec()-start)," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
