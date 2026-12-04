extends SceneTree

func _initialize() -> void:
	WorldState.SAVE_PATH="user://field_visual_v02.json"
	call_deferred("run")

func capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/v02_"+name+".png")

func run() -> void:
	var state=WorldState.new()
	state.reset()
	var app=load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await capture("dugout")
	app.radio.powered=true
	app.radio.channel=1
	app.ui.radio_view(app.radio)
	app.radio.listen()
	app.radio._process(100)
	await capture("radio")
	app.ui.close()
	app.state.data.prepared=true
	app.state.data.detector_tested=true
	app.state.data.map_seen=true
	app.depart()
	app.state.data.detector_power=true
	app.gear.expanded=true
	await capture("swamp")
	app.world.player.position=Vector2(720,1000)
	app.world.flags.toggle(Vector2(738,1010))
	app.state.data.route=[[288,1190],[310,1170],[330,1150],[350,1130]]
	app.world.route.restore()
	await create_timer(0.3).timeout
	await capture("detector")
	app.show_map()
	await capture("map")
	app.ui.close()
	app.world.player.position=Vector2(1130,270)
	await capture("station")
	app.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	quit()
