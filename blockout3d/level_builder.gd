extends Node3D

var mats: Dictionary = {}
var sectors: Array[Dictionary] = []
var footprints: Array[Dictionary] = []

func material(gray: float) -> StandardMaterial3D:
	if mats.has(gray): return mats[gray]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(gray, gray, gray)
	mat.roughness = 0.95
	mats[gray] = mat
	return mat

func box(label: String, pos: Vector3, size: Vector3, gray: float, solid := true, on_map := true) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.material_override = material(gray)
	item.position = pos
	add_child(item)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var cube := BoxShape3D.new()
		cube.size = size
		shape.shape = cube
		body.add_child(shape)
		item.add_child(body)
		if on_map: footprints.append({"rect": Rect2(Vector2(pos.x - size.x / 2, pos.z - size.z / 2), Vector2(size.x, size.z)), "height": size.y})
	return item

func ground_patch(label: String, x: float, z: float, width: float, depth: float, gray: float, elevation := 0.012) -> void:
	box(label, Vector3(x, elevation, z), Vector3(width, 0.025, depth), gray, false)

func label_3d(text: String, pos: Vector3, font_size := 52, gray := 0.86) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = font_size
	label.pixel_size = 0.013
	label.modulate = Color(gray, gray, gray)
	label.outline_modulate = Color(0.16, 0.16, 0.16)
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	add_child(label)
	return label

func setup_lighting() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.26, 0.26, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_color = Color.WHITE
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 145
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 1.2
	add_child(sun)

func sector(id: String, title: String, center: Vector2, size: Vector2, gray: float) -> void:
	sectors.append({"id": id, "title": title, "center": center, "rect": Rect2(center - size / 2, size), "total": 0, "cleared": 0})
	ground_patch(title, center.x, center.y, size.x, size.y, gray)
	var sign_pos := Vector3(center.x, 0, center.y + size.y / 2 - 2)
	box("ZoneSign", sign_pos + Vector3(0, 1.8, 0), Vector3(4.4, 1.5, 0.22), 0.22)
	for x in [-1.6, 1.6]: box("SignPost", sign_pos + Vector3(x, 0.8, 0), Vector3(0.15, 1.6, 0.15), 0.3)
	label_3d(id + "  /  " + title, sign_pos + Vector3(0, 3.1, 0), 35)

func building(center: Vector2, size: Vector2, height: float) -> void:
	ground_patch("Foundation", center.x, center.y, size.x, size.y, 0.51, 0.045)
	var x := center.x
	var z := center.y
	var w := size.x
	var d := size.y
	box("NorthWall", Vector3(x, height / 2, z - d / 2), Vector3(w, height, 0.55), 0.59)
	box("WestWall", Vector3(x - w / 2, height / 2, z), Vector3(0.55, height, d), 0.58)
	# Wide doors on the south and east keep interiors traversable from two sides.
	for side in [-1, 1]:
		box("SouthWall", Vector3(x + side * (w / 4 + 1), height / 2, z + d / 2), Vector3(w / 2 - 2, height, 0.55), 0.62)
		box("EastWall", Vector3(x + w / 2, height / 2, z + side * (d / 4 + 1)), Vector3(0.55, height, d / 2 - 2), 0.56)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		box("CornerPillar", Vector3(x + corner.x * w / 2, (height + 0.4) / 2, z + corner.y * d / 2), Vector3(0.95, height + 0.4, 0.95), 0.7)

func crates(center: Vector2, columns: int, rows: int) -> void:
	for col in range(columns):
		for row in range(rows):
			var h := 1.1 + float((col + row) % 3) * 0.5
			box("SupplyBlock", Vector3(center.x + col * 2.5, h / 2, center.y + row * 2.5), Vector3(2, h, 2), 0.48 + 0.045 * ((col + row) % 3))

func build_level() -> void:
	var ground := box("Ground_180x164m", Vector3(0, -0.5, 0), Vector3(180, 1, 164), 0.43, true, false)
	var grid := ShaderMaterial.new()
	grid.shader = preload("res://blockout3d/ground.gdshader")
	grid.set_shader_parameter("base_color", Color(0.41, 0.41, 0.41, 1))
	ground.material_override = grid
	ground_patch("CentralRoad", 0, 0, 12, 158, 0.33)
	ground_patch("SouthCrossroad", 0, 17, 174, 10, 0.33)
	ground_patch("NorthCrossroad", 0, -36, 174, 10, 0.33)
	for z in range(-76, 80, 6): box("RoadDash", Vector3(0, 0.04, z), Vector3(0.17, 0.02, 2), 0.65, false)
	for x in range(-84, 88, 6):
		for z in [17.0, -36.0]: box("RoadDash", Vector3(x, 0.04, z), Vector3(2, 0.02, 0.17), 0.59, false)
	for x in [-89.0, 89.0]: box("Boundary", Vector3(x, 1.2, 0), Vector3(1, 2.4, 164), 0.36)
	for z in [-81.0, 81.0]: box("Boundary", Vector3(0, 1.2, z), Vector3(178, 2.4, 1), 0.36)
	# Six authored spaces connected by two crossroads and a central spine.
	sector("01", "КПП", Vector2(-45, 47), Vector2(65, 43), 0.44)
	sector("02", "СКЛАД", Vector2(45, 47), Vector2(65, 43), 0.46)
	sector("03", "РАЗВАЛИНЫ", Vector2(-45, -9), Vector2(65, 42), 0.46)
	sector("04", "ЦЕХ", Vector2(45, -9), Vector2(65, 42), 0.44)
	sector("05", "ЭСТАКАДА", Vector2(-45, -61), Vector2(65, 34), 0.43)
	sector("06", "ДАЛЬНИЙ ДВОР", Vector2(45, -61), Vector2(65, 34), 0.46)
	# Start / extraction. The first detector target lies on the clear approach.
	ground_patch("Extraction", 0, 70, 18, 15, 0.57, 0.045)
	for x in [-8.0, 8.0]:
		box("StartPillar", Vector3(x, 2, 77), Vector3(0.6, 4, 0.6), 0.69)
		crates(Vector2(x * 1.5, 72), 2, 2)
	box("StartBeam", Vector3(0, 4, 77), Vector3(16.6, 0.6, 0.6), 0.69)
	label_3d("ВХОД / ЭВАКУАЦИЯ", Vector3(0, 4.8, 77), 42)
	label_3d("УЧЕБНЫЙ СИГНАЛ\n↓", Vector3(0, 2.2, 60), 30)
	# 01. Checkpoint, open shelter and barriers with a broad walking lane.
	building(Vector2(-59, 49), Vector2(20, 16), 2.5)
	crates(Vector2(-64, 44), 2, 1)
	box("CheckpointDesk", Vector3(-61, 0.65, 50), Vector3(4, 1.3, 1.5), 0.58)
	for x in [-69.0, -47.0, -25.0]: box("RoadBarrier", Vector3(x, 0.55, 27), Vector3(13, 1.1, 1), 0.57)
	box("CheckpointBlock", Vector3(-26, 1.2, 47), Vector3(10, 2.4, 7), 0.54)
	# 02. Supply lanes: low stacks, narrow aisles and a loop around them.
	for x in [27.0, 47.0, 67.0]:
		for z in [36.0, 56.0]:
			box("StorageMass", Vector3(x, 1.6, z), Vector3(11, 3.2, 5), 0.52)
			box("StorageRib", Vector3(x, 3.23, z), Vector3(11.4, 0.16, 5.4), 0.63)
	crates(Vector2(17, 63), 3, 2)
	# 03. Broken walls, offset cover and several possible approaches.
	for data in [Vector3(-61, 0, -17), Vector3(-31, 0, -13), Vector3(-46, 0, 3)]:
		box("RuinWall", data + Vector3(0, 1.1, 0), Vector3(13, 2.2, 1), 0.61)
		box("RuinReturn", data + Vector3(-6, 0.7, 3), Vector3(1, 1.4, 7), 0.53)
	for i in range(12):
		var px := -74.0 + float((i * 13) % 55)
		var pz := -26.0 + float((i * 7) % 32)
		# Small rubble stays out of the mine interaction circles.
		if Vector2(px + 38, pz + 19).length() < 4: continue
		var rubble := box("Rubble", Vector3(px, 0.25, pz), Vector3(1.6, 0.5, 1.2), 0.5)
		rubble.rotation.y = float(i) * 0.7
	# 04. Roofless workshop: real walls, generous doorways, interior tables.
	building(Vector2(48, -10), Vector2(44, 30), 3.1)
	for x in [38.0, 58.0]: box("WorkBench", Vector3(x, 0.7, -13), Vector3(8, 1.4, 3), 0.58)
	box("Divider", Vector3(48, 1.0, -5), Vector3(1, 2, 9), 0.55)
	crates(Vector2(29, -23), 3, 1)
	# 05. Raised loading platform, two real ramps and a walkway above the cut.
	box("RaisedPlatform", Vector3(-48, 0.85, -63), Vector3(38, 1.7, 22), 0.56)
	for x in [-59.0, -37.0]:
		var ramp := box("WalkableRamp", Vector3(x, 0.65, -46.2), Vector3(7, 0.4, 12), 0.62)
		ramp.rotation.x = deg_to_rad(8.15)
	box("PlatformRail", Vector3(-48, 2.2, -74), Vector3(38, 1, 0.45), 0.7)
	for x in [-64.0, -47.0]: box("PlatformCargo", Vector3(x, 2.7, -65), Vector3(7, 2, 5), 0.48)
	label_3d("+1.7 м", Vector3(-69, 2.9, -53), 28)
	# 06. Final yard, perimeter passage and a simple tall landmark.
	building(Vector2(57, -65), Vector2(24, 20), 2.6)
	for x in [22.0, 34.0]:
		box("ConcreteBlock", Vector3(x, 1.2, -55), Vector3(7, 2.4, 9), 0.54)
		box("Cover", Vector3(x, 0.55, -71), Vector3(7, 1.1, 2), 0.6)
	for x in [43.0, 47.0]:
		for z in [-46.0, -50.0]: box("TowerLeg", Vector3(x, 3.5, z), Vector3(0.45, 7, 0.45), 0.47)
	box("TowerTop", Vector3(45, 7.1, -48), Vector3(5, 0.5, 5), 0.65)
	label_3d("СЕВЕРНЫЙ ПЕРИМЕТР", Vector3(0, 2.5, -77), 32)


