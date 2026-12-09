extends "res://experiments/painted_map/main.gd"
## Reproduce a grounded approach to every edge of the bench, with real physics.
const REVIEW = "res://build/bench-review/"
var fixed_camera = false

func update_camera(weight: float) -> void:
	super.update_camera(weight)
	if not fixed_camera: return
	var focus = player.position+Vector3(0,0.5,0)
	camera.position = focus+Vector3(sin(yaw)*16,19,cos(yaw)*16)
	camera.look_at(focus)
	if is_instance_valid(light_camera): light_camera.global_transform = camera.global_transform

func snap(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(REVIEW+name+".png") == OK)

func capture_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REVIEW))
	await get_tree().create_timer(0.3).timeout
	player.set_physics_process(false)
	player.input_enabled = false
	player.lamp.visible = false
	player.set_shadow_visible(false)
	set_night(false)
	rain.visible = false
	wide = true
	fixed_camera = true
	follow_offset = Vector3(0,0.5,0)
	var spec: Dictionary = world.layout.proxies.filter(func(value): return value.name == "BenchSeat")[0]
	var points: Array[Vector3] = []
	var center = Vector3.ZERO
	for uv in spec.roof_uv:
		var p: Vector3 = world.uv_point(Vector2(uv[0],uv[1]),spec.height)
		p.y = 0
		points.append(p)
		center += p/float(spec.roof_uv.size())
	var report = []
	for i in range(points.size()):
		var a = points[i]
		var b = points[(i+1)%points.size()]
		var edge = b-a
		var outward = Vector3(edge.z,0,-edge.x).normalized()
		var middle = (a+b)*0.5
		if outward.dot(middle-center) < 0: outward *= -1
		player.position = middle+outward*2.2+Vector3(0,0.02,0)
		player.heading = -outward
		for step in range(80):
			await get_tree().physics_frame
			player.velocity = -outward*2.5+Vector3(0,-0.2,0)
			player.move_and_slide()
		player.update_sprites(false)
		update_camera(1)
		player.instrument.visible = false
		set_source_view(true)
		await snap("edge%d_proxy" % i)
		set_source_view(false)
		await snap("edge%d_painted" % i)
		camera.cull_mask = 2
		await snap("edge%d_actor" % i)
		player.visible = false
		await snap("edge%d_empty" % i)
		player.visible = true
		var actor_uv: Vector2 = camera.unproject_position(player.sprite.global_position)
		report.append({"edge":i,"position":[player.position.x,player.position.y,player.position.z],"gap":(player.position-middle).dot(outward),"front":outward.dot(camera.global_basis.z),"feet":[actor_uv.x,actor_uv.y]})
	var file = FileAccess.open(REVIEW+"contact.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("BENCH_RENDERED")
	get_tree().quit()
