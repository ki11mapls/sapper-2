extends RefCounted
## Bake technical maps; an independent illustration can supply color separately.
const DIRECTORY = "res://experiments/hybrid_3d/baked/"
const RESOLUTION = Vector2i(2048,1536)
const COVERAGE = Vector2(60,45)
const FAR = 100.0
const YAW = 0.22
const PASSES = ["albedo","normal","depth","emission"]
var directory = DIRECTORY
var resolution = RESOLUTION
var coverage = COVERAGE
var bake_far = FAR
var camera_yaw = YAW
var bake_color = true
var artwork_path = ""

static func available() -> bool:
	for name in PASSES:
		if not FileAccess.file_exists(DIRECTORY+name+".png"): return false
	return FileAccess.file_exists(DIRECTORY+"camera.json")

func cache_available() -> bool:
	if not artwork_path.is_empty() and not FileAccess.file_exists(artwork_path): return false
	for name in PASSES:
		if name == "albedo" and not bake_color: continue
		if not FileAccess.file_exists(directory+name+".png"): return false
	return FileAccess.file_exists(directory+"camera.json")

func geometry_in(node: Node) -> Array[GeometryInstance3D]:
	var result: Array[GeometryInstance3D] = []
	for child in node.get_children():
		if child is GeometryInstance3D: result.append(child)
		result.append_array(geometry_in(child))
	return result

func bake(app: Node3D) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var viewport = SubViewport.new()
	viewport.size = resolution
	viewport.transparent_bg = true
	viewport.world_3d = app.get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	app.add_child(viewport)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = coverage.y
	camera.far = bake_far
	viewport.add_child(camera)
	camera.position = Vector3(sin(camera_yaw)*16,19,cos(camera_yaw)*16)+Vector3(0,0.5,0)
	camera.look_at(Vector3(0,0.5,0))
	camera.current = true
	var fog: bool = app.environment.fog_enabled
	var tone: int = app.environment.tonemap_mode
	var background: int = app.environment.background_mode
	app.environment.fog_enabled = false
	app.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	app.environment.background_mode = Environment.BG_CLEAR_COLOR
	app.player.visible = false
	app.rain.visible = false
	var objects = geometry_in(app.world)
	var originals: Array[Material] = []
	var materials: Array[ShaderMaterial] = []
	var technical_materials: Array[ShaderMaterial] = []
	for object in objects:
		originals.append(object.material_override)
		var source: Material = object.material_override
		if source == null:
			if object is MeshInstance3D: source = object.mesh.surface_get_material(0)
			elif object is MultiMeshInstance3D: source = object.multimesh.mesh.surface_get_material(0)
		var material = ShaderMaterial.new()
		material.shader = preload("res://experiments/hybrid_3d/surface.gdshader")
		if source is ShaderMaterial and source.shader.resource_path.ends_with("surface.gdshader"):
			material = source.duplicate()
		elif source is StandardMaterial3D:
			material.set_shader_parameter("base_color",source.albedo_color)
			material.set_shader_parameter("detail_color",source.albedo_color)
			material.set_shader_parameter("vertex_colors",source.vertex_color_use_as_albedo)
			material.set_shader_parameter("emission_mask",1.0 if source.emission_enabled else 0.0)
		else:
			material.set_shader_parameter("base_color",Color("283b3b"))
			material.set_shader_parameter("detail_color",Color("354947"))
		materials.append(material)
		var technical = ShaderMaterial.new()
		technical.shader = preload("res://experiments/hybrid_3d/technical_pass.gdshader")
		technical.set_shader_parameter("emission_mask",material.get_shader_parameter("emission_mask"))
		technical.set_shader_parameter("bake_far",bake_far)
		technical_materials.append(technical)
	var success = true
	for index in range(PASSES.size()):
		if index == 0 and not bake_color: continue
		for i in range(objects.size()):
			if objects[i] is Label3D:
				objects[i].visible = index == 0
				continue
			var material = materials[i] if index == 0 else technical_materials[i]
			material.set_shader_parameter("bake_pass",index+1)
			material.set_shader_parameter("bake_far",bake_far)
			objects[i].material_override = material
		await app.get_tree().process_frame
		await app.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image = viewport.get_texture().get_image()
		var error = image.save_png(directory+PASSES[index]+".png")
		if error != OK:
			push_error("Could not bake "+PASSES[index]+": "+str(error))
			success = false
	for i in range(objects.size()):
		objects[i].material_override = originals[i]
		if objects[i] is Label3D: objects[i].visible = true
	app.player.visible = true
	app.rain.visible = true
	app.environment.fog_enabled = fog
	app.environment.tonemap_mode = tone
	app.environment.background_mode = background
	var basis = camera.global_basis
	var origin = camera.global_position
	var metadata = {"version":2,"depth_encoding":"rgb5_centered","resolution":[resolution.x,resolution.y],"coverage":[coverage.x,coverage.y],"far":bake_far,"yaw":camera_yaw,"transform":[basis.x.x,basis.x.y,basis.x.z,basis.y.x,basis.y.y,basis.y.z,basis.z.x,basis.z.y,basis.z.z,origin.x,origin.y,origin.z],"source":"proxy geometry; world-space normals and packed centered RGB5x3 depth","artwork":artwork_path,"bake_color":bake_color}
	var file = FileAccess.open(directory+"camera.json",FileAccess.WRITE)
	if file == null: success = false
	else: file.store_string(JSON.stringify(metadata,"\t")); file.close()
	viewport.queue_free()
	return success

func create_backdrop(app: Node3D) -> MeshInstance3D:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory+"camera.json"))
	var values: Array = data.transform
	var transform = Transform3D(Basis(Vector3(values[0],values[1],values[2]),Vector3(values[3],values[4],values[5]),Vector3(values[6],values[7],values[8])),Vector3(values[9],values[10],values[11]))
	var material = ShaderMaterial.new()
	material.shader = preload("res://experiments/hybrid_3d/backdrop.gdshader")
	for name in PASSES:
		if name == "normal": continue # retained as an authoring pass; proxy normals drive live lighting
		var path = artwork_path if name == "albedo" and not artwork_path.is_empty() else directory+name+".png"
		var image = Image.load_from_file(path)
		material.set_shader_parameter(("color" if name == "albedo" else name)+"_pass",ImageTexture.create_from_image(image))
	material.set_shader_parameter("bake_transform",transform)
	material.set_shader_parameter("coverage",Vector2(data.coverage[0],data.coverage[1]))
	material.set_shader_parameter("bake_far",float(data.far))
	material.set_shader_parameter("depth_rgb5",data.get("depth_encoding","") == "rgb5_centered")
	var mesh = QuadMesh.new()
	mesh.size = Vector2(data.coverage[0],data.coverage[1])
	var backdrop = MeshInstance3D.new()
	backdrop.name = "FlatEnvironmentWithDepth"
	backdrop.layers = 4
	backdrop.mesh = mesh
	backdrop.material_override = material
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	app.add_child(backdrop)
	backdrop.global_transform = transform
	backdrop.position -= transform.basis.z*30
	backdrop.extra_cull_margin = 100
	return backdrop
