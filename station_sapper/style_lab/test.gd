extends RefCounted

const OUT = "res://visual_tests/ppmagic/"

func run(lab):
	var level = lab.level
	var tree = lab.get_tree()
	var game = level.get_node("Gameplay/Ascent")
	while not game.ready_to_play:
		await tree.physics_frame
	var mode = OS.get_cmdline_user_args()[0]
	if mode == "motion":
		await motion(lab,tree,level)
		tree.quit()
		return
	game.hud.hide()
	game.cat.reset()
	level.set_process(false)
	game.set_physics_process(false)
	level.player.set_physics_process(false)
	for shot in [["station",147,96,29],["road",27,19,9],["brick",21,58,12],["grass",110,4,8],["light",156,109,7],["water",112,3,14]]:
		if mode == "bench" and shot[0] != "station":
			continue
		var pos: Vector3 = game.surface([shot[1],shot[2]])
		level.player.position = pos + Vector3.UP*.03
		level.follow(true)
		level.evening.torch.visible = shot[0] == "light"
		print(shot)
		level.camera.size = shot[3]
		game.pointer_pos = pos + Vector3(1.7,0,1.04)
		level.player.set_probe(game.pointer_pos,true)
		for f in 12:
			await tree.process_frame
		tree.paused = true
		Engine.time_scale = 0
		if mode == "bench":
			await bench(lab,tree)
			break
		for i in 6:
			lab.select(i)
			for f in 4:
				await RenderingServer.frame_post_draw
			var path = OUT + shot[0] + "_0%d.png" % i
			print(path," ",tree.root.get_texture().get_image().save_png(path))
		Engine.time_scale = 1
		tree.paused = false
	tree.quit()


func bench(lab,tree):
	var vp = tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	var csv = FileAccess.open(OUT+"frames.csv",FileAccess.WRITE)
	csv.store_line("preset,radius,ms,gpu_ms")
	for i in [0,1,2,3,4,5,2,2,2]:
		lab.select(i)
		if i == 2:
			lab.fx.kuwahara_radius = [4,2,6,8][sweep]
			sweep += 1
		for f in 60:
			await RenderingServer.frame_post_draw
		var prev = Time.get_ticks_usec()
		for f in 180:
			await RenderingServer.frame_post_draw
			var now = Time.get_ticks_usec()
			csv.store_line("%d,%d,%.3f,%.4f" % [i,lab.fx.kuwahara_radius if i else 0,(now-prev)/1000.,RenderingServer.viewport_get_measured_render_time_gpu(vp)])
			prev = now
		csv.flush()
		print("bench ",i)
	csv.close()

var sweep := 0

func motion(lab,tree,level):
	for key in [KEY_F9,KEY_F6,KEY_F6,KEY_F7,KEY_F8,KEY_F11]:
		var e := InputEventKey.new()
		e.pressed = true
		e.keycode = key
		tree.root.push_input(e,true)
	assert(lab.panel.visible and lab.index == 2)
	level.evening.torch.visible = true
	for f in 150:
		await tree.process_frame
	tree.root.get_texture().get_image().save_png(OUT+"panel.png")
	lab.panel.hide()
	var game = level.get_node("Gameplay/Ascent")
	game.set_physics_process(false)
	level.player.set_physics_process(false)
	for i in [2,4]:
		lab.select(i)
		for f in 60:
			var dir := Vector3(cos(f*.06),0,sin(f*.06))
			level.player.position = game.surface([27+f*.045,19])+Vector3.UP*.03
			game.pointer_pos = level.player.position+dir*2
			level.player.set_probe(game.pointer_pos,true)
			level.player.animate_model(Vector3.RIGHT,2.7,1./60)
			level.follow(true)
			await RenderingServer.frame_post_draw
			if f in [20,21,22,23,35,55]:
				tree.root.get_texture().get_image().save_png(OUT+"motion_%d_%d.png" % [i,f])
