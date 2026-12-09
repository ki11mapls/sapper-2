extends "res://experiments/hybrid_3d/main.gd"
## An authored image is the scene; 3D proxies are fitted to it afterwards.
const MAP_WORLD = preload("res://experiments/painted_map/proxy_world.gd")
const MAP_BAKER = preload("res://experiments/painted_map/map_baker.gd")
const LEVEL_PLAYER = preload("res://experiments/painted_map/level_player.gd")
const OUTPUT = "res://build/painted_map/"
var spawn = Vector3.ZERO
var follow_offset = Vector3.ZERO
var art_only = false

func create_map_baker() -> RefCounted:
	return MAP_BAKER.new()

func create_map_world() -> Node3D:
	return MAP_WORLD.new()

func _ready() -> void:
	DisplayServer.window_set_title("BUSHWHACKER — рисованная карта")
	get_window().content_scale_size = Vector2i(1280,720)
	get_window().size = Vector2i(1280,720)
	baker = create_map_baker()
	world = create_map_world()
	add_child(world)
	world.build()
	player = LEVEL_PLAYER.new()
	add_child(player)
	player.build(world)
	spawn = world.spawn_point()
	player.position = spawn
	follow_offset = Vector3(0,0.5,0)-spawn
	follow_position = spawn+follow_offset
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.1
	camera.far = 100
	camera.current = true
	add_child(camera)
	player.camera = camera
	update_camera(1)
	setup_lighting()
	player.configure_lighting(environment,moon,world.warm_lights)
	setup_rain()
	setup_interface()
	effects = false
	grading.set_shader_parameter("enabled",false)
	set_night(false)
	player.lamp.visible = false
	if "--capture-painted" in OS.get_cmdline_user_args():
		capturing = true
		player.input_enabled = false
		player.heading = Vector3(0.8,0,0.6).normalized()
	initialize_backdrop.call_deferred()

func initialize_backdrop() -> void:
	if not baker.cache_available() or "--rebake-painted" in OS.get_cmdline_user_args():
		if DisplayServer.get_name() == "headless":
			push_error("Technical passes missing. Run painted_map/launch.ps1 once with a window.")
			get_tree().quit(1)
			return
		baking = true
		player.input_enabled = false
		if not await baker.bake(self):
			push_error("Painted map technical-pass baking failed")
			get_tree().quit(1)
			return
		baking = false
	backdrop = baker.create_backdrop(self)
	setup_light_pass()
	set_source_view(false)
	player.input_enabled = not capturing
	if capturing: await capture_all()

func setup_light_pass() -> void:
	super.setup_light_pass()
	light_viewport.size = Vector2i(1280,720)

func setup_interface() -> void:
	super.setup_interface()
	for layer in get_children():
		if layer is CanvasLayer and layer.layer == 90:
			remove_child(layer)
			layer.queue_free()
	var hud = CanvasLayer.new()
	hud.layer = 90
	add_child(hud)
	var heading_panel = ColorRect.new()
	heading_panel.position = Vector2(12,12)
	heading_panel.size = Vector2(266,49)
	heading_panel.color = Color(0.025,0.04,0.03,0.75)
	heading_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(heading_panel)
	label(hud,Vector2(21,15),Vector2(250,25),"BUSHWHACKER",20,Color("ded6bd"))
	label(hud,Vector2(22,42),Vector2(250,15),"РИСОВАННАЯ КАРТА / БОЛОТНАЯ ДОРОГА",10,Color("adaf98"))
	preset_label = label(hud,Vector2(978,17),Vector2(286,38),"",12,Color("c1c4b0"))
	preset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var footer = ColorRect.new()
	footer.position = Vector2(0,686)
	footer.size = Vector2(1280,34)
	footer.color = Color(0.025,0.04,0.03,0.82)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(footer)
	label(hud,Vector2(18,694),Vector2(1240,22),"WASD ходьба · Shift бег · F фонарь · T день/ночь · G рисунок · V шейпы · C план · R возврат",14,Color("c1c4b0"))

func set_night(value: bool) -> void:
	super.set_night(value)
	environment.ambient_light_color = Color("819bb0") if night else Color.WHITE
	environment.ambient_light_energy = 0.42 if night else 0.96
	moon.light_color = Color("96b2cf") if night else Color("d8dfdc")
	moon.light_energy = 0.30 if night else 0.14
	for light in world.warm_lights: light.light_energy = 1.5 if night else 0.06
	if player.has_method("refresh_level_lighting"): player.refresh_level_lighting()
	if is_instance_valid(light_camera):
		light_camera.environment = environment.duplicate()
		light_camera.environment.fog_enabled = false
		light_camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	rain.visible = night and not art_only
	preset_label.text = ("ПРОКСИ-ГЕОМЕТРИЯ" if source_view else "НАРИСОВАННЫЙ ФОН")+"\n"+("ИСХОДНЫЙ РИСУНОК" if art_only else ("НОЧЬ / ДОЖДЬ" if night else "ПАСМУРНЫЙ ДЕНЬ"))

func update_camera(weight: float) -> void:
	var desired = player.position+follow_offset
	var aspect = 1280.0/720.0
	camera.size = minf(world.map_coverage.y,world.map_coverage.x/aspect)*(0.72 if wide else 1.0)
	if not source_view:
		var uv: Vector2 = world.world_to_uv(desired)
		var half = Vector2(camera.size*aspect/world.map_coverage.x,camera.size/world.map_coverage.y)*0.5
		uv.x = clampf(uv.x,half.x,1.0-half.x)
		uv.y = clampf(uv.y,half.y,1.0-half.y)
		desired = world.uv_point(uv,0.5)
	follow_position = follow_position.lerp(desired,weight)
	camera.position = follow_position+Vector3(sin(yaw)*16,19,cos(yaw)*16)
	camera.look_at(follow_position)
	if is_instance_valid(light_camera):
		light_camera.global_transform = camera.global_transform
		light_camera.size = camera.size

func _unhandled_key_input(event: InputEvent) -> void:
	if baking or not event is InputEventKey or not event.pressed or event.echo: return
	if event.physical_keycode == KEY_R:
		player.position = spawn
		player.velocity = Vector3.ZERO
		yaw = 0.22
		return
	if event.physical_keycode == KEY_G:
		art_only = not art_only
		backdrop.material_override.set_shader_parameter("unlit_art",art_only)
		set_night(night)
		return
	if event.physical_keycode == KEY_F3:
		get_tree().debug_collisions_hint = not get_tree().debug_collisions_hint
		return
	super._unhandled_key_input(event)

func snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	if image.save_png(OUTPUT+filename+".png") != OK:
		push_error("Could not save painted-map capture")
		get_tree().quit(1)

func capture_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	await get_tree().create_timer(0.5).timeout
	await snap("day")
	set_night(true)
	player.lamp.visible = true
	await snap("night")
	set_source_view(true)
	await snap("shapes")
	set_source_view(false)
	set_night(false)
	art_only = true
	backdrop.material_override.set_shader_parameter("unlit_art",true)
	await snap("drawing")
	art_only = false
	backdrop.material_override.set_shader_parameter("unlit_art",false)
	set_night(true)
	rain.visible = false
	player.set_physics_process(false)
	player.lamp.visible = false
	await snap("shadow_on")
	player.set_shadow_visible(false)
	await snap("shadow_off")
	await snap("lamp_off")
	player.lamp.visible = true
	await snap("lamp_on")
	player.lamp.visible = false
	for sample in [{"name":"front","uv":Vector2(0.5,0.60)},{"name":"truck","uv":Vector2(0.8235,0.272)},{"name":"shelter","uv":Vector2(0.279,0.273)}]:
		player.position = world.uv_point(sample.uv)
		player.update_sprites(false)
		update_camera(1)
		player.visible = true
		await snap(sample.name+"_actor")
		player.visible = false
		await snap(sample.name+"_empty")
	print("PAINTED_MAP_CAPTURED: "+ProjectSettings.globalize_path(OUTPUT))
	get_tree().quit()
