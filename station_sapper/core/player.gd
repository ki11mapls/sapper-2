extends CharacterBody3D

var camera: Camera3D
var enabled := true
var scanning := false
var working := false
var model: Node3D
var left_leg: Node3D
var right_leg: Node3D
var time := 0.0
var facing := Vector3(0, 0, -1)
var probe_direction := Vector3(0, 0, -1)
var probe_length := 1.8
var instrument: Node3D
var shaft: MeshInstance3D
var head: MeshInstance3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(48)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)
	model = Node3D.new()
	add_child(model)
	build_model()
	instrument = Node3D.new()
	add_child(instrument)
	var kit := preload("res://station_sapper/kit.gd")
	shaft = kit.make("Stem")
	head = kit.make("Coil")
	instrument.add_child(shaft)
	instrument.add_child(head)
	instrument.add_child(kit.make("Grip"))

func build_model() -> void:
	part(model, Vector3(0, 1.1, 0), Vector3(0.65, 0.7, 0.4), 0.75)
	part(model, Vector3(0, 1.68, 0), Vector3(0.43, 0.43, 0.43), 0.84)
	part(model, Vector3(0, 1.7, -0.224), Vector3(0.32, 0.1, 0.025), 0.19)
	part(model, Vector3(-0.4, 1.06, 0), Vector3(0.18, 0.65, 0.23), 0.48)
	part(model, Vector3(0.4, 1.06, -0.18), Vector3(0.18, 0.65, 0.23), 0.48)
	part(model, Vector3(0, 1.15, 0.28), Vector3(0.5, 0.58, 0.25), 0.28)
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.19, 0.75, 0)
	model.add_child(left_leg)
	part(left_leg, Vector3(0, -0.35, 0), Vector3(0.23, 0.7, 0.28), 0.3)
	right_leg = Node3D.new()
	right_leg.position = Vector3(0.19, 0.75, 0)
	model.add_child(right_leg)
	part(right_leg, Vector3(0, -0.35, 0), Vector3(0.23, 0.7, 0.28), 0.3)

func set_probe(world_pos: Vector3, deployed: bool) -> void:
	var offset := world_pos - global_position
	offset.y = 0
	probe_length = offset.length()
	if probe_length > 0.1: probe_direction = offset.normalized()
	instrument.visible = deployed
	if not deployed: return
	instrument.rotation.y = atan2(-probe_direction.x, -probe_direction.z)
	var local_height := world_pos.y - global_position.y + 0.17
	head.position = Vector3(0, local_height, -probe_length)
	update_rod()

func update_rod() -> void:
	var start := instrument.to_local(hand_position(true))
	var end := head.position + Vector3.UP*.04
	var grip := instrument.get_child(2) as Node3D
	grip.position = start
	start += Vector3(0,-.076,-.057)
	shaft.position = (start + end) / 2
	shaft.scale.z = start.distance_to(end)
	shaft.look_at(instrument.to_global(end), Vector3.UP)

func hand_position(right: bool) -> Vector3:
	return model.to_global(Vector3(.25 if right else -.25,.93,-.1))

func part(parent: Node3D, pos: Vector3, size: Vector3, gray: float) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(gray, gray, gray)
	mat.roughness = 1.0
	item.mesh = mesh
	item.material_override = mat
	item.position = pos
	parent.add_child(item)
	return item

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if enabled:
		input = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	var direction := Vector3.ZERO
	if camera != null:
		var right := camera.global_basis.x
		var back := camera.global_basis.z
		right.y = 0
		back.y = 0
		direction = (right.normalized() * input.x + back.normalized() * input.y).limit_length()
	var speed := movement_speed(direction, delta)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor(): velocity.y -= 24.0 * delta
	else: velocity.y = -0.1
	move_and_slide()
	if scanning:
		model.rotation.y = lerp_angle(model.rotation.y, probe_yaw(), 12 * delta)
	elif direction.length() > 0.05 and not working:
		facing = direction
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-direction.x, -direction.z), 12 * delta)
	animate_model(direction, speed, delta)

func probe_yaw() -> float:
	return atan2(-probe_direction.x, -probe_direction.z)

func movement_speed(_direction: Vector3, _delta: float) -> float:
	var speed := 4.6
	if scanning: speed = 2.0
	elif Input.is_physical_key_pressed(KEY_SHIFT): speed = 7.8
	if working: speed = 0.0
	return speed

func animate_model(direction: Vector3, speed: float, delta: float) -> void:
	time += delta * speed * 2.2
	var step := sin(time) * 0.48 if direction.length() > 0.05 and not working else 0.0
	left_leg.rotation.x = step
	right_leg.rotation.x = -step
