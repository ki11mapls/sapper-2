extends Node3D
const ROOT = "res://experiments/reference_layout/"
var runtime_layout: Dictionary
var camera: Camera3D
var player: CharacterBody3D
var environment: Environment
var sun: DirectionalLight3D
var porch: OmniLight3D
var paint: ShaderMaterial
var batches: Array[MeshInstance3D] = []
var collision_count = 0
var primitive_collision_count = 0
var terrain_collision_count = 0
var geometry_triangle_count = 0
var night = false
var models = false
var zoomed = false
var hud_text: Label
var reference_fov = 0.0

func _ready() -> void:
	DisplayServer.window_set_title("BUSHWHACKER — лесная станция / 6vcr")
	get_window().content_scale_size = Vector2i(1280,720)
	get_window().size = Vector2i(1280,720)
	runtime_layout = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"runtime_layout.json"))
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	assert(doc.append_from_file(ROOT+runtime_layout.model,state) == OK)
	var imported = doc.generate_scene(state)
	add_child(imported)
	var physical: Dictionary = {}
	for data in state.json.get("nodes",[]):
		physical[str(data.name).validate_node_name()] = data.get("extras",{})
	var grouped: Dictionary = {}
	for node in imported.find_children("*","MeshInstance3D",true,false):
		var properties: Dictionary = physical.get(str(node.name),{})
		if properties.get("collision",false):
			var body = StaticBody3D.new()
			body.name = str(node.name)+"Collision"
			body.collision_layer = 5
			var shape = CollisionShape3D.new()
			if properties.get("collision_shape","") == "box":
				var bounds: AABB = node.mesh.get_aabb()
				var primitive = BoxShape3D.new()
				primitive.size = bounds.size.max(Vector3.ONE*0.001)
				shape.shape = primitive
				shape.position = bounds.get_center()
				primitive_collision_count += 1
			else:
				shape.shape = node.mesh.create_trimesh_shape()
				shape.shape.backface_collision = true
				terrain_collision_count += 1
			body.add_child(shape)
			node.add_child(body)
			collision_count += 1
		if properties.get("collision_only",false):
			node.visible = false
			continue
		for surface in range(node.mesh.get_surface_count()):
			var arrays = node.mesh.surface_get_arrays(surface)
			var indices = arrays[Mesh.ARRAY_INDEX]
			geometry_triangle_count += indices.size()/3 if indices != null and indices.size()>0 else arrays[Mesh.ARRAY_VERTEX].size()/3
			var material: Material = node.get_active_material(surface)
			var key = material.get_instance_id()
			if not grouped.has(key):
				var tool = SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				grouped[key] = {"tool":tool,"material":material}
			grouped[key].tool.append_from(node.mesh,surface,node.global_transform)
		node.visible = false
	for data in grouped.values():
		var mesh: ArrayMesh = data.tool.commit()
		mesh.surface_set_material(0,data.material)
		var batch = MeshInstance3D.new()
		batch.mesh = mesh
		batch.layers = 1
		add_child(batch)
		batches.append(batch)
	setup_camera()
	setup_lights()
	paint = ShaderMaterial.new()
	paint.shader = preload("res://experiments/metric_preview/projected_paint.gdshader")
	paint.set_shader_parameter("artwork",ImageTexture.create_from_image(Image.load_from_file(ROOT+runtime_layout.artwork)))
	paint.set_shader_parameter("reference_view",camera.global_transform.affine_inverse())
	paint.set_shader_parameter("inv_tan_vertical",1.0/tan(deg_to_rad(camera.fov)*0.5))
	paint.set_shader_parameter("aspect",1920.0/1080.0)
	for batch in batches: batch.material_override = paint
	player = preload("res://experiments/metric_preview/player.gd").new()
	add_child(player)
	player.build(self)
	player.camera = camera
	player.position = landmark("spawn")
	var lamps: Array[OmniLight3D] = [porch]
	player.configure_lighting(environment,sun,lamps)
	player.lamp.visible = false
	add_boundaries()
	setup_hud()
	set_night(false)
	print("METRIC_PREVIEW_READY: %d collision shapes (%d primitive, %d terrain), %d visual batches, %d triangles" % [collision_count,primitive_collision_count,terrain_collision_count,batches.size(),geometry_triangle_count])
	print("VISUAL_ASSETS_READY: 6vcr_v01 / cleared_environment / camera pulled back 5m")

func landmark(id: String) -> Vector3:
	var p: Array = runtime_layout.points[id]
	return Vector3(p[0],p[1],p[2])

func setup_camera() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+runtime_layout.camera))
	var m: Array = data.godot_camera_world_rows
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = data.vertical_fov_degrees
	reference_fov = camera.fov
	camera.near = data.near
	camera.far = data.far
	camera.current = true
	camera.cull_mask = 1|2|16
	add_child(camera)
	camera.global_transform = Transform3D(Basis(Vector3(m[0][0],m[1][0],m[2][0]),Vector3(m[0][1],m[1][1],m[2][1]),Vector3(m[0][2],m[1][2],m[2][2])),Vector3(m[0][3],m[1][3],m[2][3]))

func setup_lights() -> void:
	var holder = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("18252b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	holder.environment = environment
	add_child(holder)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	add_child(sun)
	porch = OmniLight3D.new()
	porch.position = landmark("porch")
	porch.light_color = Color("ffca83")
	porch.omni_range = 5.0
	porch.shadow_enabled = true
	add_child(porch)

func invisible_wall(p: Vector3, size: Vector3, angle: float = 0) -> void:
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.position = p
	body.rotation.y = angle
	var shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)

func add_boundaries() -> void:
	for x in [-18.0,18.0]: invisible_wall(Vector3(x,1,0),Vector3(0.15,3,36))
	for z in [-18.0,18.0]: invisible_wall(Vector3(0,1,z),Vector3(36,3,0.15))
	var shore: Array = runtime_layout.shoreline
	for i in range(shore.size()-1):
		var a = Vector3(shore[i][0],0,shore[i][2])
		var b = Vector3(shore[i+1][0],0,shore[i+1][2])
		var midpoint = (a+b)*0.5
		midpoint.y = 0.5
		invisible_wall(midpoint,Vector3(0.14,2.0,a.distance_to(b)),atan2((b-a).x,(b-a).z))

func setup_hud() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	hud_text = Label.new()
	hud_text.position = Vector2(16,14)
	hud_text.add_theme_font_size_override("font_size",16)
	hud_text.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud_text.add_theme_constant_override("shadow_offset_x",1)
	hud_text.add_theme_constant_override("shadow_offset_y",1)
	layer.add_child(hud_text)
	var help = Label.new()
	help.position = Vector2(16,685)
	help.text = "WASD / Shift — движение · мышь — направление · F — фонарь · T — ночь · V — модели · C — ближе · R — возврат"
	help.add_theme_font_size_override("font_size",15)
	layer.add_child(help)

func set_night(value: bool) -> void:
	night = value
	environment.ambient_light_color = Color("899fae") if night else Color.WHITE
	environment.ambient_light_energy = 0.13 if night else 0.92
	sun.light_color = Color("90a9c3") if night else Color("d1d9d9")
	sun.light_energy = 0.10 if night else 0.22
	porch.light_energy = 2.0 if night else 0.06
	if player != null: player.refresh_level_lighting()
	if hud_text != null: hud_text.text = "BUSHWHACKER · ЛЕСНАЯ СТАНЦИЯ\n"+("БЛОКАУТ" if models else "6vcr")+" · "+("НОЧЬ" if night else "ДЕНЬ")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_V:
			models = not models
			for batch in batches: batch.material_override = null if models else paint
			set_night(night)
		KEY_T: set_night(not night)
		KEY_F: player.lamp.visible = not player.lamp.visible
		KEY_C:
			zoomed = not zoomed
			camera.fov = reference_fov*(0.8 if zoomed else 1.0)
		KEY_R:
			player.position = landmark("spawn")
			player.velocity = Vector3.ZERO
		KEY_ESCAPE: get_tree().quit()
