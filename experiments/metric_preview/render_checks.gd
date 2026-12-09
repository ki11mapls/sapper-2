extends "res://experiments/metric_preview/main.gd"
const REVIEW = "res://build/metric-marsh/"

func _ready() -> void:
	super._ready()
	capture.call_deferred()

func snap(id: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(REVIEW+id+".png") == OK)

func capture() -> void:
	player.input_enabled = false
	for i in range(12): await get_tree().physics_frame
	player.set_physics_process(false)
	player.heading = Vector3(-0.1,0,-1).normalized()
	player.update_sprites(false)
	await snap("paint_day")
	models = true
	for batch in batches: batch.material_override = null
	set_night(false)
	await snap("models_day")
	models = false
	for batch in batches: batch.material_override = paint
	set_night(true)
	await snap("paint_night")
	player.lamp.visible = true
	await snap("paint_flashlight")
	player.lamp.shadow_enabled = false
	await snap("paint_no_shadow")
	player.lamp.shadow_enabled = true
	sun.light_energy = 0
	porch.light_energy = 0
	player.position = landmark("torch_probe")
	player.heading = landmark("torch_target")-player.position
	player.heading.y = 0
	player.heading = player.heading.normalized()
	player.update_sprites(false)
	player.set_shadow_visible(true)
	await snap("torch_caster")
	player.set_shadow_visible(false)
	await snap("torch_clear")
	player.lamp.shadow_enabled = false
	await snap("torch_world_no_shadow")
	var report = {"collisions":collision_count,"primitives":primitive_collision_count,"terrain_collisions":terrain_collision_count,"triangles":geometry_triangle_count,"batches":batches.size(),"projection":camera.projection,"fov":camera.fov,"player_grounded":player.is_on_floor(),"player_height":player.body_height,"artwork":runtime_layout.artwork,"model":runtime_layout.model,"camera":runtime_layout.camera,"camera_position":[camera.position.x,camera.position.y,camera.position.z]}
	var file = FileAccess.open(REVIEW+"runtime.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("METRIC_RENDERED")
	get_tree().quit()
