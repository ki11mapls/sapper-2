extends SceneTree
var game
var level
var folder := "res://level_pipeline/output/ascent_previews/"

func _initialize():
	run.call_deferred()

func shot(label:String):
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+label+".png")

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	level=load("res://old_pumping_station/game.tscn").instantiate()
	root.add_child(level)
	game=level.get_node("Gameplay/Ascent")
	while not game.ready_to_play:await physics_frame
	await shot("briefing")
	game.briefing=false
	await shot("start")
	game.set_physics_process(false)
	level.player.position=game.surface([34,24])
	level.follow(true)
	game.scan_on=true
	game.aim_at(game.targets[0].pos)
	for i in 41:game.update_detection(1.0/60)
	await shot("signal")
	var select:=InputEventKey.new()
	select.physical_keycode=KEY_3
	select.pressed=true
	Input.parse_input_event(select)
	await process_frame
	select.pressed=false
	Input.parse_input_event(select)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=level.camera.unproject_position(game.targets[0].pos)
	click.pressed=true
	root.push_input(click,true)
	await process_frame
	click.pressed=false
	root.push_input(click,true)
	print("MOUSE RED ",game.marker_count("danger")," ",game.markers[0].pos)
	game.place_marker_at(game.surface([33,23]),"route")
	game.place_marker_at(game.surface([35,24]),"route")
	game.tool=2
	game.scan_on=false
	level.player.position=game.surface([36,25])
	level.follow(true)
	game.update_report(.016)
	game.aim_at(game.surface([36,24]))
	await shot("flags")
	game.map_open=true
	await shot("map")
	game.map_open=false
	game.debug_input(KEY_F10)
	await shot("debug")
	game.debug_input(KEY_F2)
	await shot("collisions")
	game.debug_input(KEY_F10)
	level.player.position=game.targets[1].pos+Vector3.UP*.03
	level.follow(true)
	for i in range(60):await physics_frame
	await shot("retry")
	print("FAIL STATE ",game.failed," stage ",game.stage," links ",game.links.size())
	quit()




