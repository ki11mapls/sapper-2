@tool
extends Node3D

const TRAIL_HALF_WIDTH := 0.90
const TRAP_HALF_WIDTH := 1.10
const TRAIL_SUBDIVISIONS := 4
const TRAIL_SHADER_CAPACITY := 64
const MAX_WALK_GRADE := 1.15
const FOREST_BOUNDS := Rect2(-18.0, -45.0, 36.0, 53.0)
const START_POINT := Vector2(0.0, 3.35)
const PLAYER_RADIUS := 0.25
const MIN_TRAPS := 4
const MAX_TRAPS := 8
const WALK_SPEED := 2.9
const WIRE_HEIGHT := 0.16
const HOOK_CATCH_RADIUS := 0.38
const CHARGE_TIME := 1.35
const FLIGHT_TIME := 0.55

const FOREST_GROUND := preload("res://assets/game_art/forest_ground.gdshader")
const ForestTerrain := preload("res://forest_terrain.gd")
const UazVan := preload("res://uaz_van.gd")
const CAMERA_OFFSET := Vector3(9.5, 9.5, 9.5)

enum Phase { SEARCH, CHARGE, FLIGHT, PULL, RECOVER, FAILED, COMPLETE }
enum Trap { GRENADE, FLARE }

@export var layout_seed: int = 0
var rng := RandomNumberGenerator.new()
var terrain := ForestTerrain.new()
var trails: Array[PackedVector2Array] = []
var trail_segments := PackedVector4Array()
var phase := Phase.SEARCH
var cleared := 0
var charge := 0.0
var tension := 0.0
var pull_grace := 0.0
var elapsed := 0.0
var status := "Ищите растяжки на тропах и у деревьев. Shift — осмотр."
var result := ""
var wires: Array[Node3D] = []
var player: CharacterBody3D
var trees: Array[Node3D] = []
var obstacle_sites: Array[Vector3] = []
var tree_anchors: Array[Vector3] = []
var stump_anchors: Array[Vector3] = []
var avatar: Node3D
var left_leg: Node3D
var right_leg: Node3D
var walk_time := 0.0
var camera: Camera3D
var hook: MeshInstance3D
var rope: MeshInstance3D
var aim: MeshInstance3D
var blast_audio: AudioStreamPlayer
var counter: Label
var prompt: Label
var meter: ProgressBar
var shade: ColorRect
var ending: Label
var restart: Button
var throw_origin := Vector3.ZERO
var throw_target := Vector3.ZERO
var recovery_start := Vector3.ZERO
var latched_wire: Node3D
var trap_thread: StandardMaterial3D
var forest_thread: StandardMaterial3D

func _ready() -> void:
	if Engine.is_editor_hint() and layout_seed == 0:
		rng.seed = 68
	elif layout_seed == 0:
		rng.randomize()
	else:
		rng.seed = layout_seed
	_generate_trails()
	terrain.generate(rng.seed, trail_segments)
	_build_world()
	if not Engine.is_editor_hint():
		_build_hud()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	elapsed += delta
	match phase:
		Phase.SEARCH:
			_walk(delta)
		Phase.CHARGE:
			charge = minf(charge + delta / CHARGE_TIME, 1.0)
			var target := _landing_position()
			aim.position = target + Vector3.UP * 0.035
		Phase.FLIGHT:
			_advance_flight()
		Phase.PULL:
			pull_grace = maxf(0.0, pull_grace - delta)
			if pull_grace == 0.0:
				tension = maxf(0.0, tension - delta * 0.45)
		Phase.RECOVER:
			var reel_progress := smoothstep(0.0, 0.6, elapsed)
			hook.position = recovery_start.lerp(throw_origin, reel_progress)
			hook.visible = reel_progress < 1.0
			if hook.visible:
				_draw_rope()
			else:
				rope.hide()
			if elapsed >= 0.85:
				_finish_attempt()
		Phase.FAILED:
			if elapsed >= 1.65:
				shade.color.a = minf((elapsed - 1.65) / 0.5, 0.9)
				_show_end(result)
	camera.position = camera.position.lerp(player.position + CAMERA_OFFSET, 1.0 - exp(-delta * 8.0))
	var inspect := Input.is_physical_key_pressed(KEY_SHIFT)
	camera.size = lerpf(camera.size, 8.5 if inspect else 13.5, 1.0 - exp(-delta * 9.0))
	_update_tree_visibility(inspect)
	_update_hud()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and phase == Phase.CHARGE:
		_throw()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed and phase == Phase.SEARCH:
					phase = Phase.CHARGE
					charge = 0.0
					_set_avatar_idle()
					aim.show()
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and phase == Phase.PULL:
					tension = minf(1.0, tension + 0.105)
					pull_grace = 0.12
					if tension >= 1.0:
						_clear_wire()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R and phase in [Phase.FAILED, Phase.COMPLETE] and restart.visible:
			_leave_result()


func _walk(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	_move(input.limit_length(), delta)


func _generate_trails() -> void:
	var fork := Vector2(rng.randf_range(-1.0, 1.0), -5.0)
	var join := Vector2(rng.randf_range(-2.0, 2.0), -38.0)
	trails.append(PackedVector2Array([START_POINT, Vector2.ZERO, fork]))
	for side in [-1.0, 1.0]:
		var branch := PackedVector2Array([fork])
		var offsets := PackedFloat32Array([4.6, 8.9, 5.4, 9.6, 6.1])
		if rng.randf() < 0.5:
			offsets.reverse()
		var index := 0
		for z in [-10.0, -15.5, -21.0, -26.5, -32.0]:
			branch.append(Vector2(side * (offsets[index] + rng.randf_range(-1.35, 1.35)),
					z + rng.randf_range(-0.85, 0.85)))
			index += 1
		branch.append(join)
		trails.append(branch)
	for trail in trails:
		for index in range(trail.size() - 1):
			var start := trail[index]
			for step in range(1, TRAIL_SUBDIVISIONS + 1):
				var end := _trail_point(trail, index, float(step) / TRAIL_SUBDIVISIONS)
				trail_segments.append(Vector4(start.x, start.y, end.x, end.y))
				start = end


func _trail_point(trail: PackedVector2Array, index: int, fraction: float) -> Vector2:
	var start := trail[index]
	var end := trail[index + 1]
	return start.cubic_interpolate(end, trail[maxi(index - 1, 0)],
			trail[mini(index + 2, trail.size() - 1)], fraction)


func _nearest_trail_point(point: Vector2) -> Vector2:
	var closest := Vector2.ZERO
	var distance := INF
	for segment in trail_segments:
		var candidate := Geometry2D.get_closest_point_to_segment(
				point, Vector2(segment.x, segment.y), Vector2(segment.z, segment.w))
		var candidate_distance := candidate.distance_squared_to(point)
		if candidate_distance < distance:
			closest = candidate
			distance = candidate_distance
	return closest


func _wire_ends(wire: Node3D) -> PackedVector2Array:
	var half_width: float = wire.get_meta("half_width")
	var start := wire.to_global(Vector3.LEFT * half_width)
	var end := wire.to_global(Vector3.RIGHT * half_width)
	return PackedVector2Array([Vector2(start.x, start.z), Vector2(end.x, end.z)])


func _check_wire_crossing(from: Vector3, to: Vector3) -> bool:
	var start := Vector2(from.x, from.z)
	var end := Vector2(to.x, to.z)
	for wire in wires:
		if not wire.visible:
			continue
		var ends := _wire_ends(wire)
		if Geometry2D.segment_intersects_segment(start, end, ends[0], ends[1]) != null:
			_activate_trap(wire)
			wire.hide()
			_set_avatar_idle()
			result = "Сигнал выдал ваше положение" if wire.get_meta("kind") == Trap.FLARE else "Сработала граната"
			status = result
			phase = Phase.FAILED
			elapsed = 0.0
			return true
	return false


func _bounded_motion(motion: Vector3) -> Vector3:
	var destination := player.position + motion
	destination.x = clampf(destination.x, FOREST_BOUNDS.position.x, FOREST_BOUNDS.end.x)
	destination.z = clampf(destination.z, FOREST_BOUNDS.position.y, ForestTerrain.ROAD_EDGE_Z - PLAYER_RADIUS)
	destination.y = _ground_height(destination)
	var travel := destination - player.position
	if absf(travel.y) > Vector2(travel.x, travel.z).length() * MAX_WALK_GRADE + 0.001:
		return Vector3.ZERO
	return travel


func _move(input: Vector2, delta: float) -> void:
	if input.is_zero_approx():
		_set_avatar_idle()
		return
	var right := camera.global_basis.x
	var forward := -camera.global_basis.z
	forward.y = 0.0
	var direction := right * input.x - forward.normalized() * input.y
	var speed := WALK_SPEED * 0.48 if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	var start := player.position
	var collision := player.move_and_collide(_bounded_motion(direction * speed * delta))
	player.position.y = _ground_height(player.position)
	if _check_wire_crossing(start, player.position):
		return
	if collision != null:
		var slide_start := player.position
		var slide := collision.get_remainder().slide(collision.get_normal())
		slide.y = 0.0
		player.move_and_collide(_bounded_motion(slide))
		player.position.y = _ground_height(player.position)
		if _check_wire_crossing(slide_start, player.position):
			return
	var motion := player.position - start
	if motion.is_zero_approx():
		_set_avatar_idle()
	else:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-motion.x, -motion.z), minf(12.0 * delta, 1.0))
		walk_time += delta * 9.0
		left_leg.rotation.x = sin(walk_time) * 0.48
		right_leg.rotation.x = -left_leg.rotation.x


func _update_tree_visibility(inspect: bool = false) -> void:
	var toward_camera := camera.global_basis.z
	var horizontal := Vector2(toward_camera.x, toward_camera.z)
	var uphill := toward_camera.y / horizontal.length()
	horizontal = horizontal.normalized()
	var margin := 1.35 if inspect else 0.35
	var focus_height := 0.25 if inspect else 0.7
	var near_depth := -0.55 if inspect else 0.0
	for tree in trees:
		var offset := tree.position - player.position
		var planar := Vector2(offset.x, offset.z)
		var depth := planar.dot(horizontal)
		var crown_width := tree.scale.x * 0.37
		var blocks_view := depth > near_depth and depth * uphill + focus_height < tree.scale.y + offset.y
		var obscures_player := blocks_view and absf(planar.cross(horizontal)) < crown_width + margin
		tree.get_node("Crown").visible = not obscures_player


func _set_avatar_idle() -> void:
	walk_time = 0.0
	left_leg.rotation.x = 0.0
	right_leg.rotation.x = 0.0


func _ground_height(point: Vector3) -> float:
	return terrain.height_at(Vector2(point.x, point.z))


func _landing_position() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	var near := maxf(0.0, (origin.y - 10.0) / -ray.y)
	var far := maxf(near, (origin.y + 10.0) / -ray.y)
	for iteration in range(12):
		var distance := (near + far) * 0.5
		var sample := origin + ray * distance
		if sample.y > _ground_height(sample):
			near = distance
		else:
			far = distance
	var direction := origin + ray * far - player.position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		direction = Vector3.FORWARD
	var landing := player.position + direction.normalized() * lerpf(0.65, 8.0, charge)
	landing.y = _ground_height(landing)
	return landing


func _throw() -> void:
	throw_origin = player.position + Vector3.UP * 0.75
	throw_target = _landing_position()
	throw_target.y += WIRE_HEIGHT
	hook.position = throw_origin
	hook.show()
	aim.hide()
	phase = Phase.FLIGHT
	elapsed = 0.0
	status = "Кошка в полёте…"


func _advance_flight() -> void:
	var progress := minf(elapsed / FLIGHT_TIME, 1.0)
	hook.position = throw_origin.lerp(throw_target, progress)
	hook.position.y += sin(progress * PI) * 1.25
	hook.position.y = maxf(hook.position.y, _ground_height(hook.position) + WIRE_HEIGHT)
	_draw_rope()
	if progress < 1.0:
		return
	var closest: Node3D
	var closest_distance := INF
	var landing := Vector2(throw_target.x, throw_target.z)
	var catch_point := landing
	for wire in wires:
		if not wire.visible:
			continue
		var ends := _wire_ends(wire)
		var point := Geometry2D.get_closest_point_to_segment(landing, ends[0], ends[1])
		var distance := landing.distance_to(point)
		if distance < closest_distance:
			closest = wire
			closest_distance = distance
			catch_point = point
	if closest != null and closest_distance <= HOOK_CATCH_RADIUS:
		latched_wire = closest
		var x := closest.to_local(Vector3(catch_point.x, 0.0, catch_point.y)).x
		hook.position = closest.to_global(_wire_point(closest, x))
		_draw_rope()
		phase = Phase.PULL
		tension = 0.0
		pull_grace = 0.0
		var kind := "Сигнальная ракетница" if closest.get_meta("kind") == Trap.FLARE else "Граната"
		status = "%s. Прокручивайте колёсико вниз." % kind
		return
	status = "Промах. Совместите метку броска с нитью."
	_recover()


func _draw_rope() -> void:
	var end := hook.position
	rope.position = (throw_origin + end) * 0.5
	if throw_origin.distance_squared_to(end) > 0.001:
		rope.look_at(end, Vector3.UP)
		rope.scale.z = throw_origin.distance_to(end)
	rope.show()


func _clear_wire() -> void:
	latched_wire.hide()
	cleared += 1
	status = "Растяжка снята. Продолжайте обследование."
	_recover()


func _recover() -> void:
	phase = Phase.RECOVER
	elapsed = 0.0
	recovery_start = hook.position


func _finish_attempt() -> void:
	if cleared == wires.size():
		phase = Phase.COMPLETE
		status = "Обе тропы безопасны."
		shade.color.a = 0.85
		_show_end("Участок зачищен")
	else:
		phase = Phase.SEARCH


func _activate_trap(wire: Node3D) -> void:
	var source := wire.to_global(wire.get_meta("effect_position"))
	if wire.get_meta("kind") == Trap.FLARE:
		var flare := _ball(self, source, 0.21, _material(Color("#ff5545"), 3.0))
		var glow := OmniLight3D.new()
		glow.light_color = Color("#ff6048")
		glow.light_energy = 3.0
		glow.omni_range = 8.0
		flare.add_child(glow)
		var ascent := flare.create_tween()
		ascent.tween_property(flare, "position:y", source.y + 12.0, 1.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		ascent.tween_property(flare, "scale", Vector3.ZERO, 0.45)
		ascent.tween_callback(flare.queue_free)
		return
	blast_audio.play()
	for index in range(9):
		var spark := _ball(self, source, 0.20 + float(index % 3) * 0.08, _material(Color("#ffbe56"), 2.5))
		var offset := Vector3(cos(index * 2.4), 0.35 + float(index % 4) * 0.28, sin(index * 2.4))
		var effect := spark.create_tween().set_parallel()
		effect.tween_property(spark, "position", source + offset * 1.85, 0.46)
		effect.tween_property(spark, "scale", Vector3.ZERO, 0.64)
		effect.chain().tween_callback(spark.queue_free)


func _build_blast_audio() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var sample_rate := 22050
	var samples := PackedByteArray()
	samples.resize(sample_rate)
	var rumble := 0.0
	for index in range(sample_rate / 2):
		var time := float(index) / sample_rate
		var noise := rng.randf_range(-1.0, 1.0)
		rumble = lerpf(rumble, noise, 0.08)
		var wave := (rumble * 1.3 + noise * 0.23 + sin(time * TAU * 58.0) * 0.28)
		samples.encode_s16(index * 2, int(wave * exp(-time * 12.0) * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = samples
	blast_audio = AudioStreamPlayer.new()
	blast_audio.stream = stream
	add_child(blast_audio)


func _material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


func _mesh(parent: Node3D, at: Vector3, shape: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material
	parent.add_child(instance)
	instance.position = at
	return instance


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent, at, shape, material)


func _ball(parent: Node3D, at: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 10
	shape.rings = 5
	return _mesh(parent, at, shape, material)


func _gray(value: float) -> StandardMaterial3D:
	return _material(Color(value, value, value))


func _build_avatar() -> void:
	avatar = Node3D.new()
	player.add_child(avatar)
	_box(avatar, Vector3(0, 1.1, 0), Vector3(0.65, 0.7, 0.4), _gray(0.75))
	_box(avatar, Vector3(0, 1.68, 0), Vector3(0.43, 0.43, 0.43), _gray(0.84))
	_box(avatar, Vector3(0, 1.7, -0.224), Vector3(0.32, 0.1, 0.025), _gray(0.19))
	var sleeves := _gray(0.48)
	_box(avatar, Vector3(-0.4, 1.06, 0), Vector3(0.18, 0.65, 0.23), sleeves)
	_box(avatar, Vector3(0.4, 1.06, -0.18), Vector3(0.18, 0.65, 0.23), sleeves)
	_box(avatar, Vector3(0, 1.15, 0.28), Vector3(0.5, 0.58, 0.25), _gray(0.28))
	left_leg = Node3D.new()
	right_leg = Node3D.new()
	left_leg.position = Vector3(-0.19, 0.75, 0)
	right_leg.position = Vector3(0.19, 0.75, 0)
	var trousers := _gray(0.3)
	for leg in [left_leg, right_leg]:
		avatar.add_child(leg)
		_box(leg, Vector3(0, -0.35, 0), Vector3(0.23, 0.7, 0.28), trousers)


func _taper(top: float, bottom: float, height: float) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 7
	shape.rings = 0
	return shape


func _tree_model(conifer: bool, trunk: Material, dark: Material, light: Material) -> Node3D:
	var tree := Node3D.new()
	_mesh(tree, Vector3.UP * 0.35, _taper(0.023, 0.052, 0.70), trunk)
	var foliage := Node3D.new()
	foliage.name = "Crown"
	tree.add_child(foliage)
	if conifer:
		for tier in range(3):
			var radius := 0.29 - tier * 0.057
			var crown := _mesh(foliage, Vector3.UP * (0.41 + tier * 0.19),
					_taper(0.014, radius, 0.43), dark if tier == 0 else light)
			crown.rotation.y = tier * 0.31
	else:
		var crown := SphereMesh.new()
		crown.radius = 0.23
		crown.height = 0.46
		crown.radial_segments = 7
		crown.rings = 3
		_mesh(foliage, Vector3(0.0, 0.79, 0.0), crown, light)
		_mesh(foliage, Vector3(-0.15, 0.64, 0.07), crown, dark).scale = Vector3(0.9, 0.86, 0.9)
		_mesh(foliage, Vector3(0.16, 0.67, -0.06), crown, light).scale = Vector3(0.85, 0.80, 0.92)
	return tree


func _collision_shape(body: CollisionObject3D, shape: Shape3D, center: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	body.add_child(collider)


func _place_tree(model: Node3D, at: Vector3, height: float, yaw: float) -> void:
	var tree := model.duplicate() as Node3D
	add_child(tree)
	tree.position = at
	tree.scale = Vector3.ONE * height
	tree.rotation.y = yaw
	trees.append(tree)
	if FOREST_BOUNDS.grow(1.0).has_point(Vector2(at.x, at.z)):
		var trunk := StaticBody3D.new()
		add_child(trunk)
		trunk.position = at
		var shape := CylinderShape3D.new()
		shape.radius = height * 0.052
		shape.height = height * 0.7
		_collision_shape(trunk, shape, Vector3.UP * shape.height * 0.5)
		obstacle_sites.append(Vector3(at.x, shape.radius, at.z))
		if _is_forest_search_area(Vector2(at.x, at.z)):
			tree_anchors.append(Vector3(at.x, shape.radius, at.z))


func _can_place_obstacle(point: Vector2, radius: float) -> bool:
	if point.y + radius >= ForestTerrain.SHOULDER_START_Z:
		return false
	if point.length() < 3.0 + radius:
		return false
	if point.distance_to(_nearest_trail_point(point)) < 1.25 + radius:
		return false
	for site in obstacle_sites:
		if point.distance_to(Vector2(site.x, site.z)) < radius + site.y + 0.30:
			return false
	return true


func _build_rocks() -> void:
	var stone := _gray(0.39)
	var pale_stone := _gray(0.48)
	for index in range(22):
		var z := -10.0 - index * 1.1 + rng.randf_range(-0.6, 0.6)
		var x := terrain.cliff_x_at(z) - terrain.cliff_side * rng.randf_range(0.9, 2.6)
		var point := Vector2(x, z)
		var dimensions := Vector3(rng.randf_range(0.85, 1.75), rng.randf_range(0.65, 1.25),
				rng.randf_range(1.45, 2.55))
		if _can_place_obstacle(point, dimensions.z * 0.54):
			_place_rock(point, dimensions, rng.randf_range(-0.35, 0.35), stone)
	for index in range(48):
		var point := Vector2(rng.randf_range(-16.5, 16.5), rng.randf_range(-43.0, 5.0))
		var size := rng.randf_range(0.55, 1.65)
		if _can_place_obstacle(point, size * 0.64):
			var dimensions := Vector3(size, size * rng.randf_range(0.48, 0.90), size * 0.87)
			_place_rock(point, dimensions, rng.randf_range(0.0, TAU), pale_stone if index % 3 == 0 else stone)


func _place_rock(point: Vector2, dimensions: Vector3, yaw: float, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = "RockOutcrop" if dimensions.z > 1.45 else "Boulder"
	add_child(body, true)
	body.position = Vector3(point.x, terrain.height_at(point) - 0.12, point.y)
	body.rotation.y = yaw
	var lower := PackedVector3Array()
	var middle := PackedVector3Array()
	var upper := PackedVector3Array()
	var top := Vector3(dimensions.x * 0.08, dimensions.y * 0.98, -dimensions.z * 0.08)
	for index in range(7):
		var angle := index * TAU / 7.0 + rng.randf_range(-0.15, 0.15)
		var radial := Vector3(cos(angle) * dimensions.x, 0.0, sin(angle) * dimensions.z) * 0.5
		var foot := radial * rng.randf_range(0.67, 0.95)
		var world_foot := body.to_global(foot)
		foot.y = minf(0.0, _ground_height(world_foot) - body.position.y - 0.12)
		lower.append(foot)
		middle.append(radial * rng.randf_range(0.88, 1.1) + Vector3.UP * dimensions.y * rng.randf_range(0.32, 0.63))
		upper.append(radial * rng.randf_range(0.42, 0.67) + top * rng.randf_range(0.84, 1.0))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for index in range(7):
		var next := (index + 1) % 7
		for vertex in [lower[index], lower[next], middle[index], lower[next], middle[next], middle[index],
				middle[index], middle[next], upper[index], middle[next], upper[next], upper[index],
				top, upper[index], upper[next]]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var rock := surface.commit()
	_mesh(body, Vector3.ZERO, rock, material)
	_collision_shape(body, rock.create_convex_shape(), Vector3.ZERO)
	obstacle_sites.append(Vector3(point.x, maxf(dimensions.x, dimensions.z) * 0.56, point.y))


func _build_deadwood(bark: Material) -> void:
	var cut_wood := _gray(0.53)
	for index in range(34):
		var point := Vector2(rng.randf_range(-15.0, 15.0), rng.randf_range(-42.0, 5.0))
		var felled := index % 3 != 0
		var length := rng.randf_range(1.35, 2.8) if felled else 0.58
		if not _can_place_obstacle(point, length * 0.55):
			continue
		if felled:
			_place_log(point, length, bark, cut_wood)
			obstacle_sites.append(Vector3(point.x, length * 0.55, point.y))
		else:
			_place_stump(point, bark, cut_wood, rng.randf_range(0.20, 0.34))


func _place_log(point: Vector2, length: float, bark: Material, wood: Material) -> void:
	var log_root := StaticBody3D.new()
	log_root.name = "FallenTrunk"
	add_child(log_root, true)
	log_root.rotation.y = rng.randf_range(0.0, TAU)
	var half_axis := Vector2(log_root.basis.x.x, log_root.basis.x.z) * length * 0.5
	var base := terrain.height_at(point - half_axis)
	var tip := terrain.height_at(point + half_axis)
	var radius := rng.randf_range(0.15, 0.26)
	log_root.rotate_object_local(Vector3.BACK, atan2(tip - base, length))
	log_root.position = Vector3(point.x, (base + tip) * 0.5 + radius * 0.8, point.y)
	_mesh(log_root, Vector3.ZERO, _taper(radius, radius * 0.75, length), bark).rotation.z = PI / 2.0
	_mesh(log_root, Vector3.LEFT * length * 0.5, _taper(radius * 0.82, radius * 0.82, 0.018), wood).rotation.z = PI / 2.0
	_mesh(log_root, Vector3.RIGHT * length * 0.5, _taper(radius * 0.61, radius * 0.61, 0.018), wood).rotation.z = PI / 2.0
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, radius * 1.7, radius * 1.65)
	_collision_shape(log_root, shape, Vector3.ZERO)


func _place_stump(point: Vector2, bark: Material, wood: Material, radius: float) -> void:
	var stump := StaticBody3D.new()
	stump.name = "Stump"
	add_child(stump, true)
	stump.position = Vector3(point.x, terrain.height_at(point), point.y)
	stump.rotation.y = rng.randf_range(0.0, TAU)
	var height := rng.randf_range(0.26, 0.52)
	_mesh(stump, Vector3.UP * (height * 0.5 - 0.05), _taper(radius, radius * 1.35, height + 0.10), bark)
	_mesh(stump, Vector3.UP * height, _taper(radius * 0.85, radius * 0.85, 0.018), wood)
	_mesh(stump, Vector3.UP * (height + 0.01), _taper(radius * 0.43, radius * 0.43, 0.006), bark)
	var shape := CylinderShape3D.new()
	shape.radius = radius * 1.1
	shape.height = height
	_collision_shape(stump, shape, Vector3.UP * height * 0.5)
	obstacle_sites.append(Vector3(point.x, shape.radius, point.y))
	if _is_forest_search_area(point):
		stump_anchors.append(Vector3(point.x, shape.radius, point.y))


func _build_forest() -> void:
	var ground_material := ShaderMaterial.new()
	ground_material.shader = FOREST_GROUND
	ground_material.set_shader_parameter("trail_half_width", TRAIL_HALF_WIDTH)
	ground_material.set_shader_parameter("shoulder_start_z", ForestTerrain.SHOULDER_START_Z)
	ground_material.set_shader_parameter("road_edge_z", ForestTerrain.ROAD_EDGE_Z)
	ground_material.set_shader_parameter("road_width", ForestTerrain.ROAD_WIDTH)
	ground_material.set_shader_parameter("segment_count", trail_segments.size())
	var shader_segments := trail_segments.duplicate()
	shader_segments.resize(TRAIL_SHADER_CAPACITY)
	ground_material.set_shader_parameter("trail_segments", shader_segments)
	var ground := _mesh(self, Vector3.ZERO, terrain.build_mesh(), ground_material)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var bark := _material(Color(0.304, 0.263, 0.231))
	_build_rocks()
	_build_deadwood(bark)
	var pine := _tree_model(true, bark, _material(Color(0.287, 0.348, 0.301)), _material(Color(0.388, 0.436, 0.370)))
	var broadleaf := _tree_model(false, bark, _material(Color(0.374, 0.407, 0.330)), _material(Color(0.476, 0.509, 0.421)))
	for row in range(19):
		for column in range(17):
			var point := Vector2(-27.2 + column * 3.4, 13.0 - row * 3.55)
			point += Vector2(rng.randf_range(-1.35, 1.35), rng.randf_range(-1.35, 1.35))
			var distance := point.distance_to(_nearest_trail_point(point))
			if distance < 2.45 or not _can_place_obstacle(point, 0.24):
				continue
			var model := pine if rng.randf() < 0.65 else broadleaf
			var height := rng.randf_range(2.7, 5.2)
			if distance < 6.0:
				height = minf(height, distance * 0.65)
			var root := Vector3(point.x, terrain.height_at(point), point.y)
			_place_tree(model, root, height, rng.randf_range(0.0, TAU))
	var far_verge := ForestTerrain.ROAD_EDGE_Z + ForestTerrain.ROAD_WIDTH + 2.8
	# The far verge is scenery across the road, outside the movement bounds.
	for column in range(15):
		var x := -26.0 + column * 3.8 + rng.randf_range(-0.7, 0.7)
		var z := far_verge + rng.randf_range(-0.35, 1.0)
		var root := Vector3(x, terrain.height_at(Vector2(x, z)), z)
		_place_tree(pine if column % 3 != 0 else broadleaf, root, rng.randf_range(2.4, 3.9),
				rng.randf_range(0.0, TAU))
	pine.free()
	broadleaf.free()

	_build_undergrowth()


func _build_undergrowth() -> void:
	var foliage := SurfaceTool.new()
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(47):
		for slot in range(22):
			var z := 4.0 - row + rng.randf_range(-0.45, 0.45)
			var x := -16.0 + slot * 1.5 + rng.randf_range(-0.7, 0.7)
			if z >= ForestTerrain.SHOULDER_START_Z:
				continue
			if Vector2(x, z).distance_to(_nearest_trail_point(Vector2(x, z))) < TRAIL_HALF_WIDTH + 0.15:
				continue
			var root := Vector3(x, terrain.height_at(Vector2(x, z)), z)
			var fern := slot % 3 == 0
			var height := rng.randf_range(0.23, 0.48) if fern else rng.randf_range(0.08, 0.24)
			var gray := rng.randf_range(0.32, 0.49)
			var color := Color(gray * 0.96, gray * 1.055, gray * 0.89)
			var rotation := rng.randf_range(0.0, TAU)
			for blade in range(7):
				var angle := rotation + blade * TAU / 7.0
				var forward := Vector3(cos(angle), 0.0, sin(angle))
				var across := Vector3(-forward.z, 0.0, forward.x)
				var length := height * rng.randf_range(0.65, 1.1)
				var tip := root + forward * length + Vector3.UP * height * (0.58 if fern else 1.0)
				var bend := root.lerp(tip, 0.55) + Vector3.UP * height * 0.23
				var width := height * (0.10 if fern else 0.045)
				for vertex in [root, bend - across * width, bend + across * width,
						bend - across * width, tip, bend + across * width]:
					foliage.set_color(color.darkened(0.43) if vertex == root else color)
					foliage.add_vertex(vertex)
				if fern:
					for leaflet in range(3):
						var stem := bend.lerp(tip, leaflet * 0.26)
						var spread := height * (0.24 - leaflet * 0.05)
						for leaf_side in [-1.0, 1.0]:
							for vertex in [stem, stem + forward * length * 0.18,
									stem + forward * length * 0.04 + across * spread * leaf_side]:
								foliage.set_color(color.lightened(0.08))
								foliage.add_vertex(vertex)
	var material := _material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	foliage.generate_normals()
	var plants := _mesh(self, Vector3.ZERO, foliage.commit(), material)
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_world() -> void:
	if not Engine.is_editor_hint():
		_build_blast_audio()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.248, 0.268, 0.272)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.38
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	light.light_energy = 0.78
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 55.0
	light.shadow_bias = 0.1
	light.shadow_normal_bias = 1.2
	add_child(light)
	trap_thread = _material(Color("#6a6a63"))
	forest_thread = _material(Color("#5b5b50"))
	_build_forest()
	var van := UazVan.new()
	van.name = "UAZ_Bukhanka"
	van.position = Vector3(-3.65, terrain.height_at(Vector2(-3.65, 3.49)), 3.49)
	van.rotation.y = -PI / 2.0
	add_child(van)
	_build_traps()
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.collision_layer = 2
	add_child(player)
	player.position = Vector3(START_POINT.x, terrain.height_at(START_POINT), START_POINT.y)
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = 1.65
	_collision_shape(player, capsule, Vector3.UP * capsule.height * 0.5)
	_build_avatar()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	add_child(camera)
	camera.position = player.position + CAMERA_OFFSET
	camera.look_at(player.position)
	camera.make_current()
	hook = _ball(self, Vector3.ZERO, 0.11, _material(Color("#e0ae62")))
	rope = _box(self, Vector3.ZERO, Vector3(0.023, 0.023, 1.0), _material(Color("#d4c898")))
	aim = _box(self, Vector3.ZERO, Vector3(0.32, 0.035, 0.32), _material(Color("#f4d386"), 0.4))
	hook.hide()
	rope.hide()
	aim.hide()


func _build_traps() -> void:
	var total := rng.randi_range(MIN_TRAPS, MAX_TRAPS)
	if not Engine.is_editor_hint() and Campaign.vehicle >= 0:
		total = Campaign.trap_count()
	var first_kind := rng.randi_range(Trap.GRENADE, Trap.FLARE) as Trap
	var stump_sites := _forest_wire_sites(stump_anchors, tree_anchors, false)
	var tree_sites := _forest_wire_sites(tree_anchors, tree_anchors, true)
	var compatible_stumps := stump_sites.filter(func(site: PackedVector2Array) -> bool:
		return _has_distinct_tree_site(site, tree_sites))
	if not compatible_stumps.is_empty():
		stump_sites = compatible_stumps
	else:
		var extra_site := _add_stump_wire_site(tree_sites)
		if not extra_site.is_empty():
			stump_sites = [extra_site]
	_take_forest_site(stump_sites, first_kind, "tree_stump")
	_take_forest_site(tree_sites, (1 - first_kind) as Trap, "tree_tree")
	if total >= 7:
		_take_forest_site(tree_sites, first_kind, "tree_tree")

	var trail_count := total - wires.size()
	var left_count := rng.randi_range(maxi(1, trail_count - 4), mini(4, trail_count - 1))
	for branch_index in range(2):
		var branch := trails[branch_index + 1]
		var remaining_segments := [1, 2, 3, 4]
		var count := left_count if branch_index == 0 else trail_count - left_count
		for index in range(count):
			var slot := rng.randi_range(0, remaining_segments.size() - 1)
			var segment: int = remaining_segments.pop_at(slot)
			var kind := rng.randi_range(Trap.GRENADE, Trap.FLARE) as Trap
			if index == 0:
				kind = first_kind if branch_index == 0 else (1 - first_kind) as Trap
			var fraction := rng.randf_range(0.42, 0.58)
			var center := _trail_point(branch, segment, fraction)
			var ahead := _trail_point(branch, segment, fraction + 0.04)
			var behind := _trail_point(branch, segment, fraction - 0.04)
			var across := (ahead - behind).orthogonal().normalized() * TRAP_HALF_WIDTH
			_build_wire(center - across, center + across, kind, "trail")


func _is_forest_search_area(point: Vector2) -> bool:
	var near_route := point.distance_to(_nearest_trail_point(point)) < 6.2
	return absf(point.x) < 15.0 and point.y > -36.0 and point.y < -7.0 and near_route


func _forest_wire_sites(first_group: Array[Vector3], second_group: Array[Vector3],
		same_group: bool) -> Array[PackedVector2Array]:
	var sites: Array[PackedVector2Array] = []
	for first_index in range(first_group.size()):
		var anchor := first_group[first_index]
		var start := Vector2(anchor.x, anchor.z)
		for second_index in range(first_index + 1 if same_group else 0, second_group.size()):
			var other := second_group[second_index]
			var end := Vector2(other.x, other.z)
			var span := end - start
			var length := span.length()
			if length < 2.55 or length > 5.2:
				continue
			var direction := span / length
			var a := start + direction * anchor.y
			var b := end - direction * other.y
			if _forest_span_is_clear(a, b):
				sites.append(PackedVector2Array([a, b]))
	return sites


func _forest_span_is_clear(start: Vector2, end: Vector2) -> bool:
	var midpoint := (start + end) * 0.5
	var trail_distance := midpoint.distance_to(_nearest_trail_point(midpoint))
	if trail_distance < 1.85 or trail_distance > 4.6:
		return false
	var start_height := terrain.height_at(start)
	var end_height := terrain.height_at(end)
	if absf(start_height - end_height) > start.distance_to(end) * 0.54:
		return false
	for step in range(1, 8):
		var fraction := step / 8.0
		var point := start.lerp(end, fraction)
		if point.distance_to(_nearest_trail_point(point)) < 1.22:
			return false
		var offset := terrain.height_at(point) - lerpf(start_height, end_height, fraction)
		if offset > 0.10 or offset < -0.28:
			return false
	var lateral := (end - start).orthogonal().normalized() * 0.85
	var ground := terrain.height_at(midpoint)
	var side_a := absf(terrain.height_at(midpoint + lateral) - ground)
	var side_b := absf(terrain.height_at(midpoint - lateral) - ground)
	if maxf(side_a, side_b) > 0.62:
		return false
	var inner_start := start.lerp(end, 0.26)
	var inner_end := start.lerp(end, 0.74)
	for obstacle in obstacle_sites:
		var center := Vector2(obstacle.x, obstacle.z)
		var closest := Geometry2D.get_closest_point_to_segment(center, inner_start, inner_end)
		if closest.distance_to(center) < obstacle.y + 0.35:
			return false
	return true


func _add_stump_wire_site(tree_sites: Array[PackedVector2Array]) -> PackedVector2Array:
	const STUMP_RADIUS := 0.24
	var stump_footprint := STUMP_RADIUS * 1.1
	var rotation := rng.randf_range(0.0, TAU)
	for tree in tree_anchors:
		var center := Vector2(tree.x, tree.z)
		for angle in range(12):
			var direction := Vector2.RIGHT.rotated(rotation + angle * TAU / 12.0)
			var stump := center + direction * 2.9
			if not _is_forest_search_area(stump) or not _can_place_obstacle(stump, stump_footprint):
				continue
			var start := center + direction * tree.y
			var end := stump - direction * stump_footprint
			var candidate := PackedVector2Array([start, end])
			if _has_distinct_tree_site(candidate, tree_sites) and _forest_span_is_clear(start, end):
				_place_stump(stump, _gray(0.27), _gray(0.53), STUMP_RADIUS)
				return candidate
	return PackedVector2Array()


func _has_distinct_tree_site(site: PackedVector2Array, tree_sites: Array[PackedVector2Array]) -> bool:
	return tree_sites.any(func(other: PackedVector2Array) -> bool: return _forest_sites_are_separate(site, other))


func _forest_sites_are_separate(first: PackedVector2Array, second: PackedVector2Array) -> bool:
	var first_middle := (first[0] + first[1]) * 0.5
	var second_middle := (second[0] + second[1]) * 0.5
	if first_middle.distance_to(second_middle) < 3.2:
		return false
	if Geometry2D.segment_intersects_segment(first[0], first[1], second[0], second[1]) != null:
		return false
	for anchor in first:
		if minf(anchor.distance_to(second[0]), anchor.distance_to(second[1])) < 0.65:
			return false
	return true


func _take_forest_site(sites: Array[PackedVector2Array], kind: Trap, setting: String) -> void:
	while not sites.is_empty():
		var index := rng.randi_range(0, sites.size() - 1)
		var site: PackedVector2Array = sites.pop_at(index)
		var too_close := wires.any(func(other: Node3D) -> bool:
			return not _forest_sites_are_separate(site, _wire_ends(other)))
		if not too_close:
			_build_wire(site[0], site[1], kind, setting)
			return


func _build_wire(start: Vector2, end: Vector2, kind: Trap, setting: String) -> void:
	var center := (start + end) * 0.5
	var across := end - start
	var half_width := across.length() * 0.5
	var wooded := setting != "trail"
	var wire := Node3D.new()
	add_child(wire)
	wire.position = Vector3(center.x, terrain.height_at(center), center.y)
	wire.rotation.y = atan2(-across.y, across.x)
	wire.set_meta("half_width", half_width)
	wire.set_meta("setting", setting)
	if wooded:
		var ends := Vector2(terrain.height_at(start), terrain.height_at(end))
		wire.set_meta("wire_ends_y", ends - Vector2.ONE * wire.position.y)
	wires.append(wire)
	var previous := _wire_point(wire, -half_width)
	var segment_count := 1 if wooded else 10
	for segment in range(1, segment_count + 1):
		var x := lerpf(-half_width, half_width, float(segment) / segment_count)
		var current := _wire_point(wire, x)
		var thread := _box(wire, (previous + current) * 0.5,
				Vector3(previous.distance_to(current) + 0.002, 0.0115, 0.0115),
				forest_thread if wooded else trap_thread)
		thread.rotation.z = atan2(current.y - previous.y, current.x - previous.x)
		thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		previous = current
	if not wooded:
		var posts := _material(Color("#56534a"))
		for edge in [-1.0, 1.0]:
			var anchor := _wire_point(wire, edge * half_width)
			var stake := _mesh(wire, anchor - Vector3.UP * 0.075, _taper(0.009, 0.021, 0.18), posts)
			stake.rotation.z = edge * 0.12
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var source := _wire_point(wire, side * (half_width - 0.07)) - Vector3.UP * 0.055
	var casing := _material(Color("#4c4b43"))
	if kind == Trap.FLARE:
		_mesh(wire, source, _taper(0.032, 0.042, 0.17), casing)
	else:
		_ball(wire, source, 0.062, casing)
	wire.set_meta("kind", kind)
	wire.set_meta("effect_position", source)


func _wire_point(wire: Node3D, x: float) -> Vector3:
	if wire.has_meta("wire_ends_y"):
		var ends: Vector2 = wire.get_meta("wire_ends_y")
		var width: float = wire.get_meta("half_width")
		return Vector3(x, lerpf(ends.x, ends.y, (x + width) / (width * 2.0)) + WIRE_HEIGHT, 0.0)
	var point := wire.to_global(Vector3(x, 0.0, 0.0))
	return Vector3(x, _ground_height(point) - wire.position.y + WIRE_HEIGHT, 0.0)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var top := VBoxContainer.new()
	layer.add_child(top)
	top.position = Vector2(24, 20)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter = Label.new()
	counter.add_theme_font_size_override("font_size", 23)
	counter.add_theme_constant_override("outline_size", 5)
	top.add_child(counter)
	prompt = Label.new()
	prompt.add_theme_constant_override("outline_size", 5)
	top.add_child(prompt)
	meter = ProgressBar.new()
	meter.custom_minimum_size = Vector2(260, 18)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meter.max_value = 1.0
	meter.show_percentage = false
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(meter)
	var controls := Label.new()
	layer.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.position += Vector2(24, -24)
	controls.text = "WASD  Ходьба   ·   Shift  Осмотр   ·   ЛКМ  Бросок   ·   Колесо ↓  Тянуть"
	controls.add_theme_constant_override("outline_size", 5)
	shade = ColorRect.new()
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.06, 0.05, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack := VBoxContainer.new()
	center.add_child(stack)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 16)
	ending = Label.new()
	ending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending.add_theme_font_size_override("font_size", 40)
	stack.add_child(ending)
	restart = Button.new()
	restart.text = "Вернуться на базу  ·  R" if Campaign.vehicle >= 0 else "Новый участок  ·  R"
	restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart.pressed.connect(_leave_result)
	stack.add_child(restart)
	ending.hide()
	restart.hide()
	_update_hud()


func _update_hud() -> void:
	counter.text = "Обезврежено %d/%d  ·  Осталось %d" % [cleared, wires.size(), wires.size() - cleared]
	prompt.text = "Заряд броска" if phase == Phase.CHARGE else status
	meter.visible = phase in [Phase.CHARGE, Phase.PULL]
	meter.value = charge if phase == Phase.CHARGE else tension


func _show_end(message: String) -> void:
	ending.text = message
	ending.show()
	restart.show()


func _leave_result() -> void:
	if Campaign.vehicle < 0:
		get_tree().reload_current_scene()
		return
	if not Campaign.report.is_empty():
		return
	Campaign.report = {"success": phase == Phase.COMPLETE, "cleared": cleared, "total": wires.size()}
	get_tree().change_scene_to_file("res://base.tscn")
