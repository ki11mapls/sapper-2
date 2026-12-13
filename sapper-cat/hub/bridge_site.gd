extends "res://hub/details.gd"

const CROSSING := preload("res://hub/pontoon_game.gd")
const CHECKPOINT := Vector3(5.4, 0.025, 2.7)
const RESIDENT := preload("res://hub/npc.tscn")
const CAMERA_OFFSET := Vector3(12, 12, 12)
const CAMERA_LOOK_AHEAD := Vector3(-1.0, 0, -1.5)
const CONCRETE := Color(0.52, 0.52, 0.52)
const ASPHALT := Color(0.32, 0.32, 0.32)
const GROUND := Color(0.416, 0.446, 0.386)
const WATER := Color(0.26, 0.34, 0.38)

var player: CharacterBody3D
var model: Node3D
var camera: Camera3D
var ready_to_walk := false
var crossing: Node3D
var crossing_complete := false
var marker: MeshInstance3D
var prompt: Button
var location_title: Label
var near_checkpoint := false
var saved_camera := Transform3D.IDENTITY


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_bridge()
	_build_trees()
	_build_player()
	_build_checkpoint()
	_show_arrival()


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.245, 0.266, 0.278)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.38
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func _build_ground() -> void:
	box(Vector3(0, -0.6, 16), Vector3(72, 1.2, 30), GROUND, true)
	box(Vector3(0, -0.6, -26), Vector3(72, 1.2, 26), GROUND, true)
	var river := box(Vector3(0, -0.48, -6), Vector3(72, 0.10, 14), WATER)
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = WATER
	water_material.roughness = 0.82
	river.material_override = water_material
	for z in [-11.4, -7.9, -4.4, -0.9]:
		box(Vector3(0, -0.422, z), Vector3(71.8, 0.008, 0.075), Color(0.45, 0.48, 0.50))
	box(Vector3(0, 0.005, 16), Vector3(6.6, 0.018, 30), ASPHALT)
	box(Vector3(0, 0.005, -26), Vector3(6.6, 0.018, 26), ASPHALT)
	for z in [3.8, 10.1, 16.4, 22.7, 29.0, -16.3, -22.6, -28.9, -35.2]:
		box(Vector3(0, 0.018, z), Vector3(0.12, 0.008, 1.65), Color(0.62, 0.62, 0.62))


func _build_bridge() -> void:
	for bank in [-1, 1]:
		var edge := 1.0 if bank == 1 else -13.0
		var stump: float = edge - bank * 1.7
		box(Vector3(0, -0.29, stump), Vector3(6.7, 0.58, 3.4), CONCRETE, true)
		box(Vector3(0, 0.008, stump), Vector3(6.15, 0.016, 3.39), ASPHALT)
		box(Vector3(0, -0.90, edge), Vector3(7.7, 1.4, 0.60), CONCRETE)
		for side in [-1, 1]:
			box(Vector3(side * 3.25, 0.30, stump), Vector3(0.24, 0.6, 3.38), CONCRETE, true)
		for i in range(4):
			var edge_piece := box(Vector3(-2.45 + i * 1.55, -0.22, edge - bank * (3.45 + (i % 2) * 0.24)),
					Vector3(1.48, 0.38, 0.32 + (i % 3) * 0.26), CONCRETE)
			edge_piece.rotation.y = float(i - 2) * 0.15
	var slab := box(Vector3(1.06, -0.34, -6.5), Vector3(3.9, 0.55, 2.45), CONCRETE)
	slab.rotation = Vector3(0.23, -0.31, 0.10)
	box(Vector3(-2.08, -0.82, -6.8), Vector3(1.1, 1.12, 1.35), CONCRETE)
	box(Vector3(-2.0, -0.24, -6.9), Vector3(1.65, 0.29, 1.55), CONCRETE).rotation.y = 0.18
	signpost(Vector3(4.0, 1.52, 3.5), "Зайцево")


func _build_trees() -> void:
	for point in [Vector2(-13, 5), Vector2(-16, 11), Vector2(-15, 21), Vector2(14, 4),
			Vector2(14, 11), Vector2(16, 18), Vector2(-14, -17), Vector2(-9, -21),
			Vector2(11, -16), Vector2(15, -20)]:
		var scale_value := 0.9 + absf(cos(point.x * 2.1 + point.y)) * 0.4
		cylinder(Vector3(point.x, 1.48 * scale_value, point.y), 0.17, 2.96 * scale_value, Color(0.322, 0.277, 0.243))
		for layer in range(2):
			var crown := CylinderMesh.new()
			crown.radial_segments = 6
			crown.top_radius = 0.08
			crown.bottom_radius = (1.42 - layer * 0.38) * scale_value
			crown.height = 2.35 * scale_value
			prop(crown, Vector3(point.x, (2.65 + layer * 1.31) * scale_value, point.y), Color(0.322, 0.402, 0.337))


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = $Arrival.position
	player.floor_snap_length = 0.38
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.75
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	player.add_child(collider)
	model = RESIDENT.instantiate()
	model.player_controlled = true
	model.torso_gray = 0.75
	player.add_child(model)
	add_child(player)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 25.0
	add_child(camera)
	camera.position = player.position + CAMERA_LOOK_AHEAD + CAMERA_OFFSET
	camera.look_at(player.position + CAMERA_LOOK_AHEAD)
	camera.make_current()


func _build_checkpoint() -> void:
	crossing = CROSSING.new()
	crossing.closed.connect(_finish_crossing)
	add_child(crossing)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.96
	ring.outer_radius = 1.12
	marker = prop(ring, CHECKPOINT, Color.WHITE)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.94, 0.77, 0.32)
	marker.material_override = glow
	marker.scale.y = 0.12


func _unhandled_key_input(event: InputEvent) -> void:
	if not crossing.exists and event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_E:
		_start_crossing()


func _start_crossing() -> void:
	if not near_checkpoint or crossing.exists or crossing_complete:
		return
	saved_camera = camera.transform
	player.hide()
	player.velocity = Vector3.ZERO
	marker.hide()
	prompt.hide()
	location_title.hide()
	var focus := Vector3(7.5, 0, -5.0)
	camera.position = focus + Vector3(0, 18, 12)
	camera.look_at(focus)
	camera.keep_aspect = Camera3D.KEEP_WIDTH if get_viewport().get_visible_rect().size.aspect() < 1.0 else Camera3D.KEEP_HEIGHT
	camera.size = 23.0
	crossing.start(camera, $UralLead)


func _finish_crossing(success: bool) -> void:
	crossing_complete = success
	camera.transform = saved_camera
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 25.0
	location_title.show()
	player.show()
	marker.visible = not success


func _show_arrival() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	location_title = Label.new()
	location_title.text = "Зайцево   ·   Разрушенный мост"
	location_title.position = Vector2(24, 20)
	location_title.add_theme_font_size_override("font_size", 22)
	location_title.add_theme_constant_override("outline_size", 5)
	ui.add_child(location_title)
	prompt = Button.new()
	prompt.text = "E   Строить переправу"
	prompt.position = Vector2(24, 58)
	prompt.pressed.connect(_start_crossing)
	prompt.hide()
	ui.add_child(prompt)
	var overlay := ColorRect.new()
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color("#171a18")
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := create_tween()
	fade.tween_property(overlay, "modulate:a", 0.0, 1.65)
	await fade.finished
	overlay.queue_free()
	ready_to_walk = true


func _physics_process(delta: float) -> void:
	if crossing.exists:
		return
	var direction := Vector3.ZERO
	if ready_to_walk:
		var axes := Vector2(
				float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
		var back := Vector3(camera.basis.z.x, 0, camera.basis.z.z).normalized()
		direction = camera.basis.x * axes.x + back * axes.y
	player.velocity.x = direction.x * 5.2
	player.velocity.z = direction.z * 5.2
	player.velocity.y = maxf(player.velocity.y - 19.0 * delta, -22.0)
	player.move_and_slide()
	if player.position.y < -1.2:
		player.position = $Arrival.position
		player.velocity = Vector3.ZERO
		camera.position = player.position + CAMERA_LOOK_AHEAD + CAMERA_OFFSET
	near_checkpoint = ready_to_walk and not crossing_complete and player.position.distance_to(CHECKPOINT) < 2.15
	prompt.visible = near_checkpoint
	var glow := marker.material_override as StandardMaterial3D
	glow.albedo_color = Color(1.0, 0.87, 0.38) if near_checkpoint else Color(0.64, 0.56, 0.28)
	model.walk_amount = clampf(player.get_real_velocity().slide(Vector3.UP).length() / 5.2, 0.0, 1.0)
	if direction.length_squared() > 0.01:
		model.rotation.y = atan2(-direction.x, -direction.z)
	camera.position = camera.position.lerp(player.position + CAMERA_LOOK_AHEAD + CAMERA_OFFSET, 1.0 - exp(-delta * 8.0))







