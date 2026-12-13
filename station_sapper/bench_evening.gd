extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.borderless=true
	root.size=Vector2i(1920,1080)
	var level=load("res://station_sapper/level.tscn").instantiate()
	root.add_child(level)
	await physics_frame
	level.player.position=Vector3(147,30.09,-96)
	level.follow(true)
	var rig=level.evening
	for preset in ["Day","A","B","C"]:
		rig.apply(preset)
		for on in [false,true]:
			rig.torch.visible=on
			for i in 100:await process_frame
			var samples: Array[float]=[]
			for trial in 5:
				var start:=Time.get_ticks_usec()
				for i in 150:await process_frame
				samples.append(150000000./(Time.get_ticks_usec()-start))
			samples.sort()
			print("BENCH ",preset," lamp ",on," median ",snappedf(samples[2],.1)," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," VRAM ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	quit()
