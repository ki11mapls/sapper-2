extends "res://experiments/painted_map/main.gd"
const REVIEW = "res://build/detector-review/"

func snap(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(REVIEW+name+".png") == OK)

func capture_all() -> void:
	await get_tree().create_timer(0.3).timeout
	player.set_physics_process(false)
	player.input_enabled = false
	player.position = spawn
	player.lamp.visible = false
	player.set_shadow_visible(false)
	set_night(false)
	update_camera(1)
	var north = -camera.global_basis.z
	north.y = 0
	var east = camera.global_basis.x
	east.y = 0
	var poses = {}
	for sample in [{"name":"south","direction":-north},{"name":"east","direction":east},{"name":"north","direction":north},{"name":"west","direction":-east}]:
		for walking in [false,true]:
			var name = sample.name+("_walk" if walking else "_idle")
			player.visible = true
			player.instrument.visible = true
			player.heading = sample.direction.normalized()
			player.elapsed = 0.14
			player.update_sprites(walking)
			var coil: Vector2 = camera.unproject_position(player.detector_coil_world)
			poses[name] = {"coil":[coil.x,coil.y]}
			await snap(name+"_tool")
			player.instrument.visible = false
			await snap(name+"_body")
			player.visible = false
			await snap(name+"_empty")
	var file = FileAccess.open(REVIEW+"poses.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(poses,"\t"))
	file.close()
	print("DETECTOR_RENDERED")
	get_tree().quit()
