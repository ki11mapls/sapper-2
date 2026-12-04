extends "res://field/main.gd"
func _ready() -> void:
	WorldState.SAVE_PATH="user://modular03_progress.json"
	super._ready()
	if "--capture-modular" in OS.get_cmdline_user_args():capture_all.call_deferred()
func change_level(inside: bool, resume: bool=false) -> void:
	if is_instance_valid(world):remove_child(world);world.queue_free()
	ui.close();gear.expanded=false;paused=false
	world=load("res://tests/modular_03/world.tscn").instantiate()
	add_child(world);world.setup(state,inside,detector)
	if resume and state.data.position.size()==2:
		var saved_position=WorldState.point(state.data.position)
		if world.traversable(saved_position):world.player.position=saved_position
	state.data.location="dugout" if inside else "swamp"
	state.data.position=[];ambient.inside=inside;hazard_latched=false;state.save()
func snap(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/production/modular_03/screenshots"))
	var image=get_viewport().get_texture().get_image()
	image.save_png("res://art/production/modular_03/screenshots/"+name+"_native.png")
	image.resize(1280,720,Image.INTERPOLATE_NEAREST)
	image.save_png("res://art/production/modular_03/screenshots/"+name+".png")
func capture_all() -> void:
	preload("res://tests/modular_03/art.gd").export_cells()
	change_level(true)
	await get_tree().create_timer(0.1).timeout
	await snap("dugout")
	change_level(false)
	state.data.prepared=true
	state.data.detector_power=true
	gear.selected=0
	world.player.position=Vector2(1045,285)
	await get_tree().create_timer(0.1).timeout
	await snap("pump_station")
	world.player.position=Vector2(420,1000)
	await get_tree().create_timer(0.1).timeout
	await snap("swamp")
	change_level(true)
	state.data.prepared=false
	state.data.detector_power=false
	state.save()
	print("MODULAR_03_CAPTURED")
	get_tree().quit()
