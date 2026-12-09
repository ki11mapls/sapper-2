extends SceneTree
## Exercises actual input, physics and both rendering presets; no save subsystem.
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
	var app = load("res://experiments/hybrid_3d/main.tscn").instantiate()
	if app.get_script() == null:
		printerr("HYBRID_3D: scene script did not load")
		quit(1)
		return
	root.add_child(app)
	await process_frame
	verify(app.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"orthographic camera")
	verify(app.player is CharacterBody3D,"3D player physics")
	verify(app.player.sprite is Sprite3D and app.player.instrument is Sprite3D,"sprite character and instrument")
	verify(app.player.shadow_body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"sprite silhouette shadow caster")
	app.player.heading = app.camera.global_basis.x
	verify(app.player.facing_index() == 1,"east sprite relative to camera")
	app.player.heading = -app.camera.global_basis.x
	verify(app.player.facing_index() == 3,"west sprite relative to camera")
	app.player.heading = -app.camera.global_basis.z
	app.player.heading.y = 0
	verify(app.player.facing_index() == 2,"north sprite relative to camera")
	app.player.heading *= -1
	verify(app.player.facing_index() == 0,"south sprite relative to camera")
	app.player.elapsed = 0.14
	app.player.update_sprites(true)
	verify(app.player.frame_index % 2 == 1,"walking frame")
	app.player.update_sprites(false)
	verify(app.player.frame_index % 2 == 0,"idle frame")
	verify(is_instance_valid(app.backdrop) and app.backdrop.visible,"prerender cache loads")
	verify(app.camera.cull_mask == 14 and app.light_camera.cull_mask == 17,"separate background and geometry passes")
	verify(app.world.grass_transforms.size() > 1000,"instanced ground detail")
	for i in range(12): await physics_frame
	verify(app.player.is_on_floor(),"player rests on terrain")
	var start: Vector3 = app.player.position
	key(KEY_W,true)
	for i in range(36): await physics_frame
	key(KEY_W,false)
	verify(app.player.position.distance_to(start) > 1,"WASD moves character")
	verify(app.player.position.z < start.z,"W follows camera ground direction")
	app.yaw = 0
	app.update_camera(1)
	app.player.position = Vector3(0.9,0.1,-5)
	app.player.velocity = Vector3.ZERO
	key(KEY_A,true)
	for i in range(36): await physics_frame
	key(KEY_A,false)
	verify(app.player.position.x > 0.36 and app.player.position.x < 0.65,"station wall blocks movement")
	app.player.position = Vector3(-3.5,0.1,-5)
	app.set_source_view(true)
	app._process(0.02)
	verify(not app.world.roof.visible,"roof cutaway indoors")
	app.player.position = app.SPAWN
	app._process(0.02)
	verify(app.world.roof.visible,"roof restored outdoors")
	app.set_source_view(false)
	var night_energy: float = app.moon.light_energy
	app.set_night(false)
	verify(app.moon.light_energy > night_energy and not app.night,"daylight preset")
	key(KEY_T,true)
	await process_frame
	await process_frame
	key(KEY_T,false)
	verify(app.night,"T switches lighting")
	key(KEY_F,true)
	await process_frame
	await process_frame
	key(KEY_F,false)
	verify(not app.player.lamp.visible,"F toggles flashlight")
	key(KEY_P,true)
	await process_frame
	await process_frame
	key(KEY_P,false)
	verify(not app.effects and app.grading.get_shader_parameter("enabled") == false,"P disables grade")
	key(KEY_C,true)
	await process_frame
	await process_frame
	key(KEY_C,false)
	verify(app.camera.size == 18,"C widens framing")
	var start_yaw: float = app.yaw
	key(KEY_E,true)
	for i in range(12): await physics_frame
	key(KEY_E,false)
	verify(is_equal_approx(app.yaw,start_yaw),"fixed angle for prerendered backdrop")
	key(KEY_V,true)
	await process_frame
	await process_frame
	key(KEY_V,false)
	verify(app.source_view,"V shows source geometry")
	key(KEY_E,true)
	for i in range(12): await physics_frame
	key(KEY_E,false)
	verify(absf(app.yaw-start_yaw) > 0.05,"Q/E orbits source geometry")
	app.set_source_view(false)
	key(KEY_R,true)
	await process_frame
	await process_frame
	key(KEY_R,false)
	verify(app.player.position.distance_to(app.SPAWN) < 0.2 and is_equal_approx(app.yaw,0.22),"R resets view and player")
	app.queue_free()
	await process_frame
	print("HYBRID_3D: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
