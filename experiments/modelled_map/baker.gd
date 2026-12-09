extends "res://experiments/hybrid_3d/baker.gd"
const ROOT = "res://experiments/modelled_map/"

func _init() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"map.json"))
	directory = ROOT+"passes/"
	artwork_path = ROOT+"art/"+config.artwork
	bake_color = false
	resolution = Vector2i(config.resolution[0],config.resolution[1])
	coverage = Vector2(config.coverage[0],config.coverage[1])
	camera_yaw = config.yaw

func geometry_signature() -> String:
	var signature = ""
	for file in [ROOT+"map.json",ROOT+"layout.json",ROOT+"blender/environment.glb",ROOT+"blender_world.gd","res://experiments/hybrid_3d/technical_pass.gdshader"]:
		signature += FileAccess.get_sha256(file)
	return signature

func cache_available() -> bool:
	if not super.cache_available(): return false
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory+"camera.json"))
	return data.get("geometry_signature","") == geometry_signature() and data.get("artwork","") == artwork_path

func bake(app: Node3D) -> bool:
	if not await super.bake(app): return false
	var path = directory+"camera.json"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.geometry_signature = geometry_signature()
	data.workflow = "model first; generated overpaint from the exact camera render"
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"\t"))
	file.close()
	return true

func prepare_reference(app: Node3D) -> bool:
	bake_color = true
	var selected = artwork_path
	artwork_path = ""
	var ok = await bake(app)
	artwork_path = selected
	bake_color = false
	if not ok: return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT+"guides/"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(directory+"albedo.png"),ProjectSettings.globalize_path(ROOT+"guides/model_reference.png"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(directory+"camera.json"),ProjectSettings.globalize_path(ROOT+"guides/camera.json"))
	await capture_lit_reference(app)
	# An editable copy, including lights, materials and physical shapes.
	var copy = app.world.duplicate()
	copy.set_script(null)
	set_owners(copy,copy)
	var scene = PackedScene.new()
	if scene.pack(copy) != OK: return false
	var saved = ResourceSaver.save(scene,ROOT+"geometry.tscn")
	copy.free()
	return saved == OK

func capture_lit_reference(app: Node3D) -> void:
	var viewport = SubViewport.new()
	viewport.size = resolution
	viewport.world_3d = app.get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	app.add_child(viewport)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = coverage.y
	camera.cull_mask = 1
	camera.far = bake_far
	viewport.add_child(camera)
	camera.global_transform = app.world.projection
	camera.environment = app.environment.duplicate()
	camera.environment.fog_enabled = false
	camera.environment.ambient_light_energy = 0.72
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	camera.current = true
	var energy: float = app.moon.light_energy
	app.moon.light_energy = 0.5
	app.player.visible = false
	await app.get_tree().process_frame
	await app.get_tree().process_frame
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(ROOT+"guides/model_lit.png")
	app.player.visible = true
	app.moon.light_energy = energy
	viewport.queue_free()

func set_owners(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		set_owners(child,owner_node)
