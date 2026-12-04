extends SceneTree
func _initialize() -> void:
	WorldState.SAVE_PATH="user://test_expedition_visual.json"
	call_deferred("run")
func capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/expedition_"+name+".png")
func run() -> void:
	var state=WorldState.new()
	state.reset()
	var app=load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await capture("dugout")
	app.state.data.prepared=true
	app.state.data.mission="active"
	app.change_level(false)
	app.world.player.position=Vector2(350,1190)
	for x in [288,370,450]: app.world.flags.toggle(Vector2(x,1190))
	app.world.flags.selected="red"
	app.world.flags.toggle(Vector2(400,1135))
	app.state.data.detector_power=true
	app.gear.expanded=true
	await capture("network")
	app.show_map()
	await capture("map")
	app.ui.close()
	app.world.player.position=Vector2(1045,285)
	await capture("pump_fresh")
	app.world.player.position=Vector2(420,1000)
	await capture("swamp_fresh")
	app.change_level(true)
	app.ui.radio_view(app.radio)
	await capture("radio_fresh")
	app.ui.close()
	app.settings()
	await capture("settings")
	app.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	quit()
