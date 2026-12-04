extends SceneTree

func _initialize() -> void:
	SaveManager.PATH="user://visual_test_progress.json"
	call_deferred("run")

func capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/"+name+".png")

func run() -> void:
	var app=load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await capture("menu")
	app.state.new_game()
	app.load_world(true)
	await capture("base")
	app.contract_selected=true
	app.state.contract_id="clearance"
	app.deploy(1701)
	app.world.player.position=Vector2(18*32,21*32)
	app.world.analytical=true
	for y in range(18,24):
		app.scans.measure(app.world.grid,Vector2i(19,y),"pulse")
	app.ui.notify("М-01 / ИМПУЛЬС / сумма активных в области 3×3")
	await capture("operation")
	app.toggle_map()
	await capture("map")
	app.toggle_map()
	app.store()
	await capture("store")
	app.help_screen()
	await capture("help")
	app.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	quit()
