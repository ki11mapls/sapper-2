extends "res://experiments/painted_map/main.gd"
## Offscreen render regression. The runner keeps its host window minimized.
const REVIEW = "res://build/lighting-fix-review/"

func snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error = get_viewport().get_texture().get_image().save_png(REVIEW+filename+".png")
	assert(error == OK,"Render check capture failed")

func place(point: Vector3, direction: Vector3) -> void:
	player.position = point
	player.velocity = Vector3.ZERO
	player.heading = direction.normalized()
	player.update_sprites(false)
	player.refresh_level_lighting()
	update_camera(1)

func capture_all() -> void:
	await get_tree().create_timer(0.3).timeout
	player.input_enabled = false
	player.set_physics_process(false)
	set_night(true)
	rain.visible = false
	place(spawn,Vector3(0.8,0,0.6))
	player.lamp.visible = false
	await snap("night")
	set_night(false)
	player.refresh_level_lighting()
	await snap("day")
	set_night(true)
	rain.visible = false
	player.refresh_level_lighting()
	await snap("shadow_on")
	player.set_shadow_visible(false)
	await snap("shadow_off")
	set_source_view(true)
	rain.visible = false
	await snap("shapes")
	set_source_view(false)
	rain.visible = false
	# The only directional emitter here is the player's flashlight.
	moon.light_energy = 0
	for light in world.warm_lights: light.light_energy = 0
	light_camera.environment = environment.duplicate()
	light_camera.environment.fog_enabled = false
	light_camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var north = -camera.global_basis.z
	north.y = 0
	var east = camera.global_basis.x
	east.y = 0
	for sample in [{"name":"north","direction":north},{"name":"east","direction":east},{"name":"south","direction":-north},{"name":"west","direction":-east}]:
		place(spawn,sample.direction)
		player.set_shadow_visible(true)
		player.lamp.visible = true
		await snap(sample.name+"_caster")
		player.set_shadow_visible(false)
		await snap(sample.name+"_clear")
		player.lamp.visible = false
		await snap(sample.name+"_off")
	var crate: Node3D = world.shape_nodes.TruckCrateLarge
	var target: Vector3 = crate.to_global(crate.mesh.get_aabb().get_center())
	var origin = Vector3(target.x,0.05,target.z)+Vector3(0,0,2.5)
	place(origin,Vector3(target.x,0,target.z)-Vector3(origin.x,0,origin.z))
	player.lamp.visible = true
	await snap("crate_shadow")
	player.lamp.shadow_enabled = false
	await snap("crate_no_shadow")
	player.lamp.shadow_enabled = true
	# Separate actor/body lighting checks, with an identical backdrop for subtraction.
	place(spawn,Vector3(0.8,0,0.6))
	for value in [false,true]:
		set_night(value)
		rain.visible = false
		player.lamp.visible = false
		player.set_shadow_visible(false)
		player.refresh_level_lighting()
		player.visible = true
		await snap("actor_night" if value else "actor_day")
		player.visible = false
		await snap("empty_night" if value else "empty_day")
	player.visible = true
	place(world.porch_point+Vector3(0,0.05,0),Vector3(0.8,0,0.6))
	await snap("porch_actor")
	player.visible = false
	await snap("porch_empty")
	print("LIGHTING_FIX_RENDERED")
	get_tree().quit()
