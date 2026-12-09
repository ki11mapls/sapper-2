extends SceneTree
var checks = 0
var failures = 0

func _initialize() -> void:
	call_deferred("run")

func verify(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: "+message)

func run() -> void:
	var world = preload("res://experiments/modelled_map/world.gd").new()
	root.add_child(world)
	world.build()
	var camera = Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.global_transform = world.projection
	var player = preload("res://experiments/painted_map/level_player.gd").new()
	root.add_child(player)
	player.build(world)
	player.camera = camera
	player.position = world.spawn_point()
	player.input_enabled = false
	player.update_sprites(false)
	for i in range(12): await physics_frame
	player.set_physics_process(false)
	verify(player.is_on_floor(),"ground supports the actual player")
	var start: Vector3 = player.position
	for i in range(36):
		await physics_frame
		player.velocity = Vector3(0,-0.1,-2.5)
		player.move_and_slide()
	verify(player.position.distance_to(start) > 1,"central route is passable")
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://experiments/modelled_map/guides/camera.json"))
	verify(metadata.resolution == [1672.0,941.0],"render keeps the approved image canvas")
	verify(is_equal_approx(metadata.coverage[0],24.0) and is_equal_approx(metadata.coverage[1],world.map_coverage.y),"model and reference use the same field of view")
	var roofs = {"Shelter":[Vector2(188,110),Vector2(538,24),Vector2(724,61),Vector2(318,166)],"TruckCab":[Vector2(1260,111),Vector2(1365,91),Vector2(1435,108),Vector2(1326,135)],"TruckHood":[Vector2(1343,171),Vector2(1440,146),Vector2(1525,184),Vector2(1430,202)]}
	for id in roofs:
		var points: Array[Vector3] = world.roof_points(id)
		var aligned = true
		for i in range(4):
			var pixel: Vector2 = world.world_to_uv(points[i])*Vector2(1672,941)
			aligned = aligned and pixel.distance_to(roofs[id][i]) < 1.2
		verify(aligned,id+" roof follows image-measured corners")
	for id in ["BenchBack","WarningSign","Pallet"]:
		var node: Node3D = world.shape_nodes[id]
		var center: Vector3 = node.to_global(node.mesh.get_aabb().get_center())
		var transform = Transform3D(Basis(),Vector3(center.x,0.02,center.z)+node.basis.z*1.2)
		verify(player.test_move(transform,-node.basis.z*2.4),id+" blocks the real capsule")
	var top: Array[Vector3] = world.roof_points("Shelter")
	var d = Vector3(top[3].x,0,top[3].z)
	var c = Vector3(top[2].x,0,top[2].z)
	var outward = (c-d).cross(Vector3.UP).normalized()
	if outward.dot((c+d)*0.5-(top[0]+top[1]+top[2]+top[3])*0.25) < 0: outward *= -1
	var door = d.lerp(c,0.595)
	verify(not player.test_move(Transform3D(Basis(),door+outward*0.8+Vector3.UP*0.02),-outward*1.2),"door opening is passable")
	var wall = d.lerp(c,0.20)
	verify(player.test_move(Transform3D(Basis(),wall+outward*0.8+Vector3.UP*0.02),-outward*1.2),"solid facade blocks movement")
	var tyre_count = 0
	for body in world.collision_bodies:
		if body.name == "TyreCollision": tyre_count += 1
	verify(tyre_count == 2,"visible tyres have their own physical volumes")
	verify(ResourceLoader.exists("res://experiments/modelled_map/geometry.tscn"),"editable geometry scene exists")
	print("MODELLED_MAP: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
