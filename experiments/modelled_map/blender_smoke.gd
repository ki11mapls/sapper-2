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
	var world = preload("res://experiments/modelled_map/blender_world.gd").new()
	root.add_child(world)
	world.build()
	verify(world.collision_bodies.size()==83,"all 83 Blender collision tags are imported")
	verify(world.find_children("*","MeshInstance3D",true,false).size()>=1400,"runtime uses the detailed Blender export")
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
	verify(player.is_on_floor(),"Blender ground supports the actual player")
	var start: Vector3 = player.position
	for i in range(36):
		await physics_frame
		player.velocity = Vector3(0,-0.1,-2.5)
		player.move_and_slide()
	verify(player.position.distance_to(start)>1,"central route stays passable")
	var top: Array[Vector3] = world.roof_points("Shelter")
	var d = Vector3(top[3].x,0,top[3].z)
	var c = Vector3(top[2].x,0,top[2].z)
	var outward = (c-d).cross(Vector3.UP).normalized()
	if outward.dot((c+d)*0.5-(top[0]+top[1]+top[2]+top[3])*0.25)<0: outward *= -1
	var door = d.lerp(c,0.595)
	verify(not player.test_move(Transform3D(Basis(),door+outward*0.8+Vector3.UP*0.04),-outward*1.2),"Blender doorway has a real passable opening")
	var wall = d.lerp(c,0.20)
	verify(player.test_move(Transform3D(Basis(),wall+outward*0.8+Vector3.UP*0.04),-outward*1.2),"Blender facade stops the player")
	var tyre_count = 0
	for body in world.collision_bodies:
		if str(body.name).begins_with("Tyre"): tyre_count += 1
	verify(tyre_count==4,"all four tyres collide")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://experiments/modelled_map/guides/camera.json"))
	verify(data.resolution==[1672.0,941.0],"technical maps retain the reference canvas")
	verify(data.geometry_signature==preload("res://experiments/modelled_map/baker.gd").new().geometry_signature(),"technical maps match the actual Blender geometry")
	print("BLENDER_GODOT: %d checks, %d failures; %d collision bodies" % [checks,failures,world.collision_bodies.size()])
	quit(0 if failures==0 else 1)
