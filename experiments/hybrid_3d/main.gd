extends Node3D
## Run this scene with F6. The project's F5 entry point is deliberately unchanged.

const WORLD = preload("res://experiments/hybrid_3d/world.gd")
const PLAYER = preload("res://experiments/hybrid_3d/player.gd")
const BAKER = preload("res://experiments/hybrid_3d/baker.gd")
const CAPTURE_DIR = "res://build/hybrid_3d/"
const SPAWN = Vector3(-1.7,0.12,3.7)
var world: Node3D
var player: CharacterBody3D
var camera: Camera3D
var environment: Environment
var moon: DirectionalLight3D
var grading: ShaderMaterial
var preset_label: Label
var rain: MultiMeshInstance3D
var night = true
var effects = true
var wide = false
var yaw = 0.22
var follow_position = Vector3.ZERO
var capturing = false
var source_view = false
var baking = false
var backdrop: MeshInstance3D
var baker = BAKER.new()
var light_viewport: SubViewport
var light_camera: Camera3D
var proxy_material: ShaderMaterial
var source_materials: Dictionary = {}

func _ready() -> void:
	DisplayServer.window_set_title("BUSHWHACKER — 2.5D / визуальный прототип")
	world = WORLD.new()
	add_child(world)
	world.build()
	player = PLAYER.new()
	add_child(player)
	player.build(world)
	player.position = SPAWN
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.near = 0.1
	camera.far = 100
	camera.current = true
	add_child(camera)
	player.camera = camera
	follow_position = player.position+Vector3(0,0.5,-1.5)
	update_camera(1)
	setup_lighting()
	setup_rain()
	setup_interface()
	set_night(true)
	if "--capture-hybrid" in OS.get_cmdline_user_args():
		capturing = true
		player.input_enabled = false
		player.heading = Vector3(0.8,0,0.6).normalized()
	initialize_backdrop.call_deferred()

func initialize_backdrop() -> void:
	if DisplayServer.get_name() != "headless":
		if not BAKER.available() or "--rebake-hybrid" in OS.get_cmdline_user_args():
			baking = true
			player.input_enabled = false
			if not await baker.bake(self):
				push_error("Environment baking failed")
				get_tree().quit(1)
				return
			baking = false
		backdrop = baker.create_backdrop(self)
	elif BAKER.available():
		backdrop = baker.create_backdrop(self)
	if is_instance_valid(backdrop): setup_light_pass()
	set_source_view(false)
	player.input_enabled = not capturing
	if capturing: await capture_all()

func set_source_view(value: bool) -> void:
	source_view = value
	if is_instance_valid(backdrop): backdrop.visible = not source_view
	var flat = not source_view and is_instance_valid(backdrop)
	camera.cull_mask = 14 if flat else 27
	if is_instance_valid(light_viewport): light_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if flat else SubViewport.UPDATE_DISABLED
	for object in baker.geometry_in(world):
		var id = object.get_instance_id()
		if not source_materials.has(id): source_materials[id] = object.material_override
		object.material_override = proxy_material if flat else source_materials[id]
	if not source_view:
		yaw = BAKER.YAW
		world.roof.visible = true
		for item in world.facade.get_children(): item.visible = true
	set_night(night)

func setup_light_pass() -> void:
	light_viewport = SubViewport.new()
	light_viewport.name = "DynamicLightingAndShadows"
	light_viewport.size = Vector2i(640,360)
	light_viewport.world_3d = get_world_3d()
	add_child(light_viewport)
	light_camera = Camera3D.new()
	light_camera.cull_mask = 1 | PLAYER.SHADOW_LAYER
	light_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	light_camera.near = camera.near
	light_camera.far = camera.far
	light_viewport.add_child(light_camera)
	light_camera.current = true
	proxy_material = ShaderMaterial.new()
	proxy_material.shader = preload("res://experiments/hybrid_3d/lighting_pass.gdshader")
	backdrop.material_override.set_shader_parameter("lighting_pass",light_viewport.get_texture())

func setup_lighting() -> void:
	var holder = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("27343b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("81959d")
	environment.ambient_light_energy = 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("566b73")
	environment.fog_density = 0.014
	holder.environment = environment
	add_child(holder)
	moon = DirectionalLight3D.new()
	moon.layers = 1048575
	moon.rotation_degrees = Vector3(-57,-33,0)
	moon.light_color = Color("a3b5c8")
	moon.light_energy = 0.8
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 55
	add_child(moon)

func setup_rain() -> void:
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.012,0.24,0.012)
	var material = ShaderMaterial.new()
	material.shader = preload("res://experiments/hybrid_3d/rain.gdshader")
	mesh.material = material
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = 650
	var rng = RandomNumberGenerator.new()
	rng.seed = 418
	for i in range(multi.instance_count):
		multi.set_instance_transform(i,Transform3D(Basis(Vector3.FORWARD,-0.15),Vector3(rng.randf_range(-18,18),rng.randf_range(8,16),rng.randf_range(-18,18))))
		multi.set_instance_custom_data(i,Color(rng.randf(),0,0,1))
	rain = MultiMeshInstance3D.new()
	rain.layers = 8
	rain.multimesh = multi
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func setup_interface() -> void:
	var post = CanvasLayer.new()
	post.layer = 80
	add_child(post)
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grading = ShaderMaterial.new()
	grading.shader = preload("res://experiments/hybrid_3d/grade.gdshader")
	overlay.material = grading
	post.add_child(overlay)
	var hud = CanvasLayer.new()
	hud.layer = 90
	add_child(hud)
	var panel = ColorRect.new()
	panel.position = Vector2(12,12)
	panel.size = Vector2(218,47)
	panel.color = Color(0.035,0.05,0.047,0.82)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel)
	label(hud,Vector2(22,18),Vector2(220,20),"BUSHWHACKER",17,Color("d6ccb0"))
	label(hud,Vector2(22,40),Vector2(220,16),"НАСОСНАЯ / ГИБРИДНЫЙ СТЕНД",8,Color("9b9f88"))
	preset_label = label(hud,Vector2(380,18),Vector2(244,32),"",10,Color("b7b79c"))
	preset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var footer = ColorRect.new()
	footer.position = Vector2(0,332)
	footer.size = Vector2(640,28)
	footer.color = Color(0.035,0.05,0.047,0.85)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(footer)
	label(hud,Vector2(12,337),Vector2(620,17),"WASD ходьба · F фонарь · T день/ночь · V 3D/фон · C план · P фильтр · Q/E ракурс 3D",9,Color("b7b79c"))

func label(parent: Node, p: Vector2, size: Vector2, text: String, font_size: int, color: Color) -> Label:
	var item = Label.new()
	item.position = p
	item.size = size
	item.text = text
	item.add_theme_font_size_override("font_size",font_size)
	item.add_theme_color_override("font_color",color)
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Consolas","DejaVu Sans Mono"])
	item.add_theme_font_override("font",font)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func set_night(value: bool) -> void:
	night = value
	environment.ambient_light_energy = 0.68 if night else 0.8
	environment.ambient_light_color = Color("6a8297") if night else Color("bac0ab")
	environment.fog_light_color = Color("34454f") if night else Color("7e887b")
	moon.light_energy = 0.7 if night else 1.05
	moon.light_color = Color("9aafc5") if night else Color("c8ccbc")
	for i in range(world.warm_lights.size()): world.warm_lights[i].light_energy = (1.9 if i == 0 else 0.8) if night else 0.2
	grading.set_shader_parameter("night",night)
	if is_instance_valid(backdrop): backdrop.material_override.set_shader_parameter("window_emission",1.0 if night else 0.25)
	if is_instance_valid(light_camera):
		light_camera.environment = environment.duplicate()
		light_camera.environment.fog_enabled = false
		light_camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	preset_label.text = ("НОЧЬ / ДОЖДЬ" if night else "ПАСМУРНЫЙ ДЕНЬ")+"\n"+("ИСХОДНАЯ 3D-СЦЕНА" if source_view else "ПЛОСКИЙ ФОН + СПРАЙТЫ")

func _process(delta: float) -> void:
	if not capturing and source_view:
		yaw += (float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q)))*delta*0.7
	update_camera(1-exp(-delta*5))
	if source_view: world.update_cutaway(player.position)

func update_camera(weight: float) -> void:
	follow_position = follow_position.lerp(player.position+Vector3(0,0.5,-1.5),weight)
	camera.position = follow_position+Vector3(sin(yaw)*16,19,cos(yaw)*16)
	camera.look_at(follow_position)
	camera.size = 18 if wide else 13.5
	if is_instance_valid(light_camera):
		light_camera.global_transform = camera.global_transform
		light_camera.size = camera.size

func _unhandled_key_input(event: InputEvent) -> void:
	if baking: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_F: player.lamp.visible = not player.lamp.visible
		KEY_T: set_night(not night)
		KEY_P:
			effects = not effects
			grading.set_shader_parameter("enabled",effects)
			set_night(night)
		KEY_C: wide = not wide
		KEY_V:
			set_source_view(not source_view)
		KEY_R:
			player.position = SPAWN
			player.velocity = Vector3.ZERO
			yaw = 0.22
		KEY_ESCAPE: get_tree().quit()

func snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	var error = image.save_png(CAPTURE_DIR+filename+"_native.png")
	if error != OK:
		push_error("Could not save prototype capture: %s" % error)
		get_tree().quit(1)
		return
	image.resize(1280,720,Image.INTERPOLATE_NEAREST)
	image.save_png(CAPTURE_DIR+filename+".png")

func capture_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	await get_tree().create_timer(0.7).timeout
	light_viewport.get_texture().get_image().save_png(CAPTURE_DIR+"lighting.png")
	await snap("night")
	set_night(false)
	await snap("day")
	set_night(true)
	await capture_render_checks()
	set_source_view(true)
	await snap("source")
	yaw = -0.65
	update_camera(1)
	await snap("orbit")
	print("HYBRID_3D_CAPTURED: "+ProjectSettings.globalize_path(CAPTURE_DIR))
	get_tree().quit()

func capture_render_checks() -> void:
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
	for sample in [{"name":"front","position":Vector3(4.2,0,3.3)},{"name":"behind","position":Vector3(4.3,0,-0.95)},{"name":"roof","position":Vector3(-3.5,0.2,-5)}]:
		player.position = sample.position
		update_camera(1)
		player.update_sprites(false)
		player.visible = true
		await snap(sample.name+"_actor")
		player.visible = false
		await snap(sample.name+"_empty")
	player.visible = true
	player.position = SPAWN
	player.set_shadow_visible(true)
	player.lamp.visible = true
	player.update_sprites(false)
	update_camera(1)
	rain.visible = true
