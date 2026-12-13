extends SceneTree
func _initialize():
	run.call_deferred()

func key(k: Key):
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func run():
	var final := OS.get_cmdline_user_args().has("final")
	if final:
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
		root.borderless=true
		root.size=Vector2i(1920,1080)
	var level=load("res://station_sapper/game.tscn").instantiate()
	root.add_child(level)
	var g=level.get_node("Gameplay/Ascent")
	while not g.ready_to_play:await physics_frame
	var rig=level.evening
	key(KEY_L)
	assert(rig.torch.visible)
	key(KEY_L)
	assert(not rig.torch.visible)
	g.set_physics_process(false)
	level.player.set_physics_process(false)
	level.set_process(false)
	g.hud.hide()
	g.cat.reset()
	var modes={"04_environment_integration":"Day","05_lighting_A":"A","06_lighting_B":"B","07_lighting_C":"C"}
	if final:modes={"08_material_fixes":"A","09_final":level.lighting_preset}
	for label in modes:
		rig.apply(modes[label])
		var folder:="res://level_pipeline/dusk/"+str(label)+"/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		for point in [["start",27,19],["ruins",21,58],["gate",143,85],["yard",147,96],["hall",156,109],["water",112,3],["gear",27,19],["brick",17,61],["overview",147,96]]:
			var pos:Vector3=g.surface([point[1],point[2]])
			level.player.position=pos+Vector3.UP*.03
			level.follow(true)
			var dir:=Vector3(.66,0,-.75)
			if point[0]=="gear":dir=Vector3(.85,0,.52)
			if point[0]=="brick":dir=Vector3(0,0,-1)
			level.player.model.rotation.y=atan2(-dir.x,-dir.z)
			g.pointer_pos=pos+dir*2
			level.player.set_probe(g.pointer_pos,point[0]=="gear")
			if point[0]=="gear":level.camera.size=5
			if point[0]=="brick":level.camera.size=7
			if point[0]=="overview":level.camera.size=29
			rig.torch.visible=point[0] not in ["start","overview","water"]
			for f in 6:rig._process(.1)
			for f in 6:await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder+point[0]+".png")
			if point[0]=="yard":
				for active in [false,true]:
					rig.torch.visible=active
					for i in 12:await process_frame
					var t:=Time.get_ticks_usec()
					for i in 100:await process_frame
					print(label," beam ",active," fps ",100000000./(Time.get_ticks_usec()-t)," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
