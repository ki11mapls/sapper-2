extends SceneTree
var checks = 0
var failures = 0

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)

func key(code: Key, pressed: bool) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func run() -> void:
	var selected = preload("res://experiments/painted_map/map_baker.gd").new()
	var artwork: String = selected.artwork_path
	var before = FileAccess.get_sha256(artwork)
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(selected.provenance_path))
	verify(before == record.sha256,"original generated drawing is intact")
	var app = load("res://experiments/painted_map/main.tscn").instantiate()
	if app.get_script() == null:
		quit(1)
		return
	root.add_child(app)
	await process_frame
	await process_frame
	verify(app.baker.artwork_path == artwork and not app.baker.bake_color,"drawing is separate from rendering")
	verify(app.baker.cache_available(),"technical maps available")
	verify(not FileAccess.file_exists(app.baker.directory+"albedo.png"),"no rendered color background")
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.baker.directory+"camera.json"))
	verify(not metadata.bake_color and metadata.artwork == artwork,"metadata records the actual art source")
	verify(Vector2i(metadata.resolution[0],metadata.resolution[1]) == selected.resolution,"maps match the drawing dimensions")
	verify(app.baker.geometry_in(app.world).size() <= 90,"bounded set of lighting and collision shapes")
	var accurate = true
	for uv in [Vector2(0.2,0.3),Vector2(0.5,0.5),Vector2(0.8,0.7)]: accurate = accurate and app.world.world_to_uv(app.world.uv_point(uv)).distance_to(uv) < 0.00001
	verify(accurate,"image and geometry projection agree")
	verify(app.player.sprite is Sprite3D,"hero remains a sprite")
	verify(app.camera.cull_mask == 14 and app.light_camera.cull_mask == 17,"proxy geometry is hidden from artwork camera")
	verify(app.light_viewport.size == Vector2i(1280,720),"lighting matches the display resolution")
	for i in range(12): await physics_frame
	verify(app.player.is_on_floor(),"spawn rests on terrain")
	var start: Vector3 = app.player.position
	key(KEY_W,true)
	for i in range(36): await physics_frame
	key(KEY_W,false)
	verify(app.player.position.distance_to(start) > 1,"actual WASD movement across drawing")
	app.player.position = app.world.uv_point(Vector2(0.30,0.45))+Vector3(0,0.1,0)
	app.player.velocity = Vector3.ZERO
	key(KEY_W,true)
	for i in range(80): await physics_frame
	key(KEY_W,false)
	var after: Vector2 = app.world.world_to_uv(app.player.position)
	verify(after.y > 0.31 and after.y < 0.42,"shelter proxy blocks walking into its painted wall")
	key(KEY_R,true)
	await process_frame
	await process_frame
	key(KEY_R,false)
	verify(app.player.position.distance_to(app.spawn) < 0.2,"R resets to this map's spawn")
	key(KEY_G,true)
	await process_frame
	await process_frame
	key(KEY_G,false)
	verify(app.art_only and app.backdrop.material_override.get_shader_parameter("unlit_art"),"G shows the source drawing")
	key(KEY_G,true)
	await process_frame
	await process_frame
	key(KEY_G,false)
	verify(not app.art_only,"G returns to dynamic lighting")
	key(KEY_V,true)
	await process_frame
	await process_frame
	key(KEY_V,false)
	verify(app.source_view and not app.backdrop.visible,"V reveals only proxy shapes")
	key(KEY_V,true)
	await process_frame
	await process_frame
	key(KEY_V,false)
	verify(not app.source_view and app.backdrop.visible,"V restores drawing")
	var yaw: float = app.yaw
	key(KEY_E,true)
	for i in range(12): await physics_frame
	key(KEY_E,false)
	verify(is_equal_approx(app.yaw,yaw),"painted-map camera keeps its angle")
	var size: float = app.camera.size
	key(KEY_C,true)
	await process_frame
	await process_frame
	await process_frame
	key(KEY_C,false)
	verify(app.camera.size < size,"C zooms into illustration (before=%f, after=%f, close=%s)" % [size,app.camera.size,str(app.wide)])
	key(KEY_T,true)
	await process_frame
	await process_frame
	key(KEY_T,false)
	verify(app.night,"T changes runtime lighting")
	key(KEY_F,true)
	await process_frame
	await process_frame
	key(KEY_F,false)
	verify(app.player.lamp.visible,"F switches on flashlight")
	var previous = checks
	player_regressions(app)
	verify(checks-previous == 6,"player regression suite completed")
	previous = checks
	collision_regressions(app)
	verify(checks-previous == 10,"collision regression suite completed")
	previous = checks
	lighting_regressions(app)
	verify(checks-previous == 4,"lighting regression suite completed")
	verify(FileAccess.get_sha256(artwork) == before,"all runtime controls preserve the artwork bytes")
	app.queue_free()
	await process_frame
	print("PAINTED_MAP: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)

func player_regressions(app: Node3D) -> void:
	verify(app.player.shadow_body.layers == 16,"actor shadow has its own render layer")
	verify((app.player.lamp.shadow_caster_mask & 16) == 0,"flashlight excludes actor's shadow")
	verify((app.player.lamp.light_cull_mask & 2) == 0,"flashlight does not illuminate its own sprite")
	var sprite: Sprite3D = app.player.sprite
	var top = sprite.global_position+sprite.global_basis.y*app.player.SCREEN_HEIGHT
	verify(sprite.global_basis.y.normalized().is_equal_approx(Vector3.UP) and absf(top.y-app.player.position.y-app.player.body_collision.shape.height) < 0.001,"standing sprite and physics capsule share the same vertical body")
	var legacy_top = sprite.global_position+app.camera.global_basis.y*app.player.SCREEN_HEIGHT
	verify(app.camera.unproject_position(top).distance_to(app.camera.unproject_position(legacy_top)) < 0.01,"standing sprite preserves the original screen size and position")
	app.set_source_view(false)
	app.wide = false
	app.player.set_physics_process(false)
	var contained = true
	for uv in [Vector2(0.04,0.04),Vector2(0.96,0.04),Vector2(0.96,0.96),Vector2(0.04,0.96)]:
		app.player.position = app.world.uv_point(uv)
		app.update_camera(1)
		var center: Vector2 = app.world.world_to_uv(app.follow_position)
		var half = Vector2(app.camera.size*1280.0/720.0/app.world.map_coverage.x,app.camera.size/app.world.map_coverage.y)*0.5
		contained = contained and center.x-half.x > -0.001 and center.x+half.x < 1.001 and center.y-half.y > -0.001 and center.y+half.y < 1.001
	verify(contained,"camera never reveals the empty region outside the drawing")
	app.player.position = app.spawn
	app.update_camera(1)

func collision_regressions(app: Node3D) -> void:
	var covered = true
	var count = 0
	for body in app.world.collision_bodies:
		var collision: CollisionShape3D = body.get_child(0)
		if collision.shape is ConcavePolygonShape3D: continue
		var local = Vector3.ZERO
		if collision.shape is ConvexPolygonShape3D:
			for p in collision.shape.points: local += p/float(collision.shape.points.size())
		var query = PhysicsPointQueryParameters3D.new()
		query.position = collision.global_transform*local
		query.collision_mask = 1
		var found = false
		for hit in app.world.get_world_3d().direct_space_state.intersect_point(query,64):
			if hit.collider == body: found = true
		covered = covered and found
		count += 1
	verify(covered and count >= 30,"all %d obstacle shapes are active in physics" % count)
	for name in ["WarningSign","Pallet","BenchSeat","BenchBack","Fence0Rail0","TruckCrateLarge","ShelterFrontLeft"]:
		var node: Node3D = app.world.shape_nodes[name]
		var normal = node.global_basis.z.normalized()
		var center: Vector3 = node.to_global(node.mesh.get_aabb().get_center())
		var start = center+normal*1.2
		start.y = 0.02
		var transform: Transform3D = app.player.global_transform
		transform.origin = start
		verify(app.player.test_move(transform,-normal*2.4),name+" blocks the real player capsule")
	var normals_correct = true
	for node in app.world.shape_nodes.values():
		if not node.mesh is ArrayMesh: continue
		var arrays: Array = node.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in range(0,vertices.size(),3):
			var edge = vertices[i+1]-vertices[i]
			normals_correct = normals_correct and absf(edge.normalized().dot(normals[i])) < 0.001
	verify(normals_correct,"lighting normals are perpendicular to the actual proxy faces")
	verify(app.baker.cache_available(),"technical maps match the new geometry signature")

func lighting_regressions(app: Node3D) -> void:
	app.player.position = app.spawn
	app.set_night(false)
	app.player.refresh_level_lighting()
	var day: Color = app.player.upper_tint
	app.set_night(true)
	app.player.refresh_level_lighting()
	var night: Color = app.player.upper_tint
	verify(day.get_luminance() > night.get_luminance()*1.15,"actor darkens with the actual night lighting")
	app.player.position = app.world.porch_point
	app.player.refresh_level_lighting()
	var porch: Color = app.player.upper_tint
	verify(porch.r > night.r+0.08,"actor receives warm light beside the entrance")
	app.player.lamp.visible = false
	app.player.refresh_level_lighting()
	var unlit: Color = app.player.upper_tint
	app.player.lamp.visible = true
	app.player.refresh_level_lighting()
	verify(app.player.upper_tint.is_equal_approx(unlit),"actor brightness does not jump under its own flashlight")
	var wall: Node3D = app.world.shape_nodes.ShelterFrontLeft
	var blocked = false
	for sign_value in [-1,1]:
		var p = wall.global_position+wall.global_basis.z*sign_value*0.35
		p.y = 1.45
		blocked = blocked or not app.player.unobstructed(p,app.world.warm_lights[0].global_position)
	verify(blocked,"world walls also occlude the actor lighting probes")
