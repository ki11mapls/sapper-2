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
	var app = preload("res://experiments/metric_preview/main.gd").new()
	root.add_child(app)
	for i in range(12): await physics_frame
	verify(app.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"runtime uses a perspective camera")
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.ROOT+app.runtime_layout.camera))
	verify(absf(app.camera.fov-config.vertical_fov_degrees)<0.001,"Blender field of view is preserved")
	var model_report: Dictionary = app.runtime_layout
	verify(app.collision_count==int(model_report.collision_meshes),"all exported physical meshes are imported")
	verify(app.primitive_collision_count==int(model_report.primitive_collisions) and app.terrain_collision_count==1,"obstacles use primitive shapes; only terrain uses mesh collision")
	verify(app.geometry_triangle_count<6000,"runtime uses the simplified lighting geometry")
	verify(app.batches.size()<30,"static mesh batching reduces draw calls")
	verify(app.player.is_on_floor(),"character rests on the exported terrain")
	verify(app.player.body_height>1.8 and app.player.body_height<1.85,"character has metric height")
	verify(is_equal_approx(app.player.body_collision.shape.radius,0.30),"metric capsule radius")
	var start: Vector3 = app.player.position
	var event = InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = true
	Input.parse_input_event(event.duplicate())
	for i in range(36): await physics_frame
	event.pressed = false
	Input.parse_input_event(event.duplicate())
	verify(app.player.position.distance_to(start)>1,"actual WASD motion on the map")
	app.player.set_physics_process(false)
	for value in [{"id":"facade","start":"wall_start","end":"wall_end","blocked":true},{"id":"door opening","start":"door_clear_start","end":"door_clear_end","blocked":false},{"id":"bench","start":"bench_start","end":"bench_end","blocked":true},{"id":"truck","start":"truck_start","end":"truck_end","blocked":true}]:
		var p: Vector3 = app.landmark(value.start)
		var movement: Vector3 = app.landmark(value.end)-p
		movement.y = 0
		var hit: bool = app.player.test_move(Transform3D(Basis(),p),movement)
		verify(hit==value.blocked,value.id+" physical behaviour in the final layout")
	app.player.position = app.landmark("door_start")
	app.player.velocity = Vector3.ZERO
	app.player.set_physics_process(true)
	# Steer using actual camera-relative keyboard directions towards the rotated door.
	var destination: Vector3 = app.landmark("door_end")
	var right: Vector3 = app.camera.global_basis.x
	var forward: Vector3 = -app.camera.global_basis.z
	right.y = 0; forward.y = 0
	right = right.normalized(); forward = forward.normalized()
	for i in range(150):
		var remaining: Vector3 = destination-app.player.position
		remaining.y = 0
		if remaining.length()<0.18: break
		var horizontal: float = remaining.dot(right)
		var vertical: float = remaining.dot(forward)
		if absf(horizontal)>absf(vertical):
			event.physical_keycode = KEY_D if horizontal>0 else KEY_A
		else:
			event.physical_keycode = KEY_W if vertical>0 else KEY_S
		event.pressed = true
		Input.parse_input_event(event.duplicate())
		await physics_frame
		event.pressed = false
		Input.parse_input_event(event.duplicate())
	app.player.set_physics_process(false)
	print("DOOR_WALK: "+str(app.player.position))
	var error: Vector3 = destination-app.player.position
	error.y = 0
	verify(error.length()<0.30,"actual capsule walks through the rotated doorway")
	var shore: Array = app.runtime_layout.shoreline
	var a = Vector3(shore[3][0],0.05,shore[3][2])
	var b = Vector3(shore[4][0],0.05,shore[4][2])
	var normal = Vector3(-(b-a).z,0,(b-a).x).normalized()
	verify(app.player.test_move(Transform3D(Basis(),(a+b)*0.5+normal*.6),-normal*1.2),"painted shoreline stops the capsule")
	verify((app.player.lamp.shadow_caster_mask&16)==0,"flashlight excludes the actor shadow")
	var before: Transform3D = app.camera.global_transform
	app.set_night(true)
	verify(app.night and app.porch.light_energy>1,"night and local light are enabled")
	verify(app.camera.global_transform.is_equal_approx(before),"lighting controls keep the projection fixed")
	app.queue_free()
	await process_frame
	print("METRIC_RUNTIME: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
