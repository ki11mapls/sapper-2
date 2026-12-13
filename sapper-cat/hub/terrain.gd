@tool
extends Node3D

const BUNKER = preload("res://hub/bunker.gd")
const SOIL = preload("res://hub/ground.gdshader")
const GRID := 126
const FOLIAGE_SHADER = preload("res://hub/foliage.gdshader")
const FERN_CELL := 28
const ROADS := [
	Rect2(-22, 6, 43, 5),
	Rect2(-18, 1, 4, 8),
	Rect2(-3, -4, 4, 13),
	Rect2(12, 4, 4, 5),
	Rect2(17, 8, 5, 15),
	Rect2(17, 19, 20, 6),
	Rect2(28, 19, 8, 107),
]
const GROVES := [
	Rect2(-113, -108, 65, 214),
	Rect2(62, -108, 54, 214),
	Rect2(-48, -109, 110, 39),
	Rect2(-45, 69, 83, 39),
]

var rng := RandomNumberGenerator.new()
var soil_material: ShaderMaterial
var subsoil_material: ShaderMaterial
var canopy_materials: Dictionary = {}
var ground_instance: MeshInstance3D
var entrances: Array[Node3D] = []
var openings: Array[Transform3D] = []


func _ready() -> void:
	rng.seed = 42301
	for path in ["../CommandBunker", "../Quarters", "../Depot", "../MotorPool"]:
		entrances.append(get_node_or_null(path))
	_sync_openings()
	_build_ground()
	_build_forest()
	_build_subsoil()


func height_at(_point: Vector2) -> float:
	return 0.0

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and _sync_openings():
		_build_ground()


func _sync_openings() -> bool:
	var next: Array[Transform3D] = []
	for entrance in entrances:
		next.append(entrance.transform if is_instance_valid(entrance) else Transform3D.IDENTITY)
	if next == openings:
		return false
	openings = next
	return true


func _cut(p: Vector2) -> bool:
	var point := Vector3(p.x, 0, p.y)
	for i in range(openings.size()):
		if not is_instance_valid(entrances[i]):
			continue
		var local := openings[i].affine_inverse() * point
		var half_width := 8.0 if i == 3 else 2.0
		if absf(local.x) < half_width and local.z < 0 and local.z > -(16.0 if i == 3 else BUNKER.RAMP_RUN):
			return true
	return false

func _build_ground() -> void:
	const SIDE := GRID * 2 + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in range(-GRID, GRID + 1):
		for x in range(-GRID, GRID + 1):
			var p := Vector2(x, z)
			vertices.append(Vector3(x, 0, z))
			normals.append(Vector3.UP)
			var i := (z + GRID) * SIDE + x + GRID
			if x < GRID and z < GRID and not _cut(p + Vector2(0.5, 0.5)):
				indices.append_array([i, i + 1, i + SIDE, i + 1, i + SIDE + 1, i + SIDE])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var ground := ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if ground_instance == null:
		ground_instance = MeshInstance3D.new()
		soil_material = ShaderMaterial.new()
		soil_material.shader = SOIL
		ground_instance.material_override = soil_material
		add_child(ground_instance)
	ground_instance.mesh = ground
	if not Engine.is_editor_hint():
		ground_instance.create_trimesh_collision()

func _build_subsoil() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (GRID * 2.0)
	var display := MeshInstance3D.new()
	display.mesh = plane
	display.position.y = -5.46
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	subsoil_material = soil_material.duplicate() as ShaderMaterial
	subsoil_material.set_shader_parameter("subsoil", true)
	display.material_override = subsoil_material
	add_child(display)


func set_camera_cut(camera: Camera3D, focus: Vector3, bunker: Node3D) -> void:
	var direction := -camera.global_basis.z
	_set_cutaway(soil_material, bunker, direction)
	for foliage: ShaderMaterial in canopy_materials.values():
		foliage.set_shader_parameter("view_start", focus + Vector3.UP)
		foliage.set_shader_parameter("view_end", camera.global_position)
		foliage.set_shader_parameter("opening", 2.3)
		_set_cutaway(foliage, bunker, direction)


func _set_cutaway(material: ShaderMaterial, bunker: Node3D, direction: Vector3) -> void:
	material.set_shader_parameter("cutaway", bunker != null)
	if bunker == null:
		return
	material.set_shader_parameter("cutaway_world_to_bunker", bunker.global_transform.affine_inverse())
	material.set_shader_parameter("cutaway_view_direction", direction)
	material.set_shader_parameter("cutaway_floor", BUNKER.FLOOR)
	material.set_shader_parameter("cutaway_room", BUNKER.ROOM_FLOOR_BOUNDS)
	material.set_shader_parameter("cutaway_passage", BUNKER.PASSAGE_FLOOR_BOUNDS)

func _build_forest() -> void:
	var bark := CylinderMesh.new()
	bark.top_radius = 0.12
	bark.bottom_radius = 0.26
	bark.height = 5.0
	bark.radial_segments = 7
	var pine := CylinderMesh.new()
	pine.top_radius = 0.06
	pine.bottom_radius = 1.25
	pine.height = 2.85
	pine.radial_segments = 7
	var crown := SphereMesh.new()
	crown.radius = 1.18
	crown.height = 2.40
	crown.radial_segments = 7
	crown.rings = 4
	var rock := SphereMesh.new()
	rock.radius = 0.6
	rock.height = 0.7
	rock.radial_segments = 6
	rock.rings = 4
	var understory := _fern_mesh()
	var trunks := _batch_mesh(bark, 710, Color(0.32, 0.28, 0.24))
	var needles := _batch_mesh(pine, 2150, Color(0.30, 0.36, 0.31))
	var leaves := _batch_mesh(crown, 2150, Color(0.37, 0.43, 0.33))
	var stones := _batch_mesh(rock, 340, Color(0.48, 0.47, 0.44))
	var fern_cells: Dictionary = {}
	var tree_count := 0
	var pine_count := 0
	var leaf_count := 0
	var stone_count := 0
	var tree_points := PackedVector2Array()
	for i in range(1600):
		var grove: Rect2 = GROVES[i % GROVES.size()]
		var p := grove.position + grove.size * Vector2(rng.randf(), rng.randf())
		var point := Vector3(p.x, height_at(p), p.y)
		var rot := rng.randf_range(0, TAU)
		var s := rng.randf_range(0.68, 1.5)
		if i % 4 == 0 and tree_count < trunks.instance_count and _tree_spacing(p, tree_points):
			tree_points.append(p)
			var body := StaticBody3D.new()
			body.position = point + Vector3.UP * 1.6
			var collider := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.height = 3.5
			shape.radius = 0.23 * s
			collider.shape = shape
			body.add_child(collider)
			add_child(body)
			_place(trunks, tree_count, point + Vector3.UP * (2.35 * s), Vector3.ONE * s, rot)
			tree_count += 1
			if i % 12 != 0:
				for layer in range(3):
					var width := s * (1.15 - layer * 0.24)
					_place(needles, pine_count, point + Vector3.UP * ((3.45 + layer * 1.37) * s),
							Vector3(width, s, width), rot + layer * 0.26)
					pine_count += 1
			else:
				for layer in range(3):
					var bough := Vector3(cos(layer * 2.2 + rot), 0.0, sin(layer * 2.2 + rot)) * s
					_place(leaves, leaf_count, point + bough + Vector3.UP * ((4.12 + layer * 0.81) * s),
							Vector3.ONE * s, rot)
					leaf_count += 1
		elif i % 7 == 0 and stone_count < stones.instance_count:
			_place(stones, stone_count, point, Vector3(s, s * 0.55, s * 1.4), rot)
			stone_count += 1
		elif i % 4 == 1:
			var cell := Vector2i(floori(p.x / FERN_CELL), floori(p.y / FERN_CELL))
			if not fern_cells.has(cell):
				fern_cells[cell] = []
			fern_cells[cell].append(Transform3D(Basis(Vector3.UP, rot).scaled_local(Vector3.ONE * s), point))
	trunks.visible_instance_count = tree_count
	needles.visible_instance_count = pine_count
	leaves.visible_instance_count = leaf_count
	stones.visible_instance_count = stone_count
	for cell: Vector2i in fern_cells:
		var transforms: Array = fern_cells[cell]
		var center := Vector3((cell.x + 0.5) * FERN_CELL, 0, (cell.y + 0.5) * FERN_CELL)
		var ferns := _batch_mesh(understory, transforms.size(), Color(0.35, 0.40, 0.31), 51.0, center)
		for i in range(transforms.size()):
			var transform: Transform3D = transforms[i]
			transform.origin -= center
			ferns.set_instance_transform(i, transform)
			ferns.set_instance_color(i, Color.WHITE.darkened(rng.randf_range(0.0, 0.32)))


func _fern_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in range(7):
		var angle := TAU * leaf / 7.0
		var forward := Vector3(cos(angle), 0, sin(angle))
		var side := forward.cross(Vector3.UP)
		for segment in range(5):
			var t := float(segment) / 5.0
			var stem := forward * (0.12 + t * 0.56) + Vector3.UP * sin(t * 2.25) * 0.48
			var tip := stem + forward * 0.16 + Vector3.UP * 0.09
			var width := 0.16 * (1.0 - t * 0.78)
			surface.add_vertex(stem - side * width)
			surface.add_vertex(tip)
			surface.add_vertex(stem + side * width)
	surface.generate_normals()
	return surface.commit()


func _tree_spacing(point: Vector2, stems: PackedVector2Array) -> bool:
	for stem in stems:
		if point.distance_squared_to(stem) < 6.25:
			return false
	return true


func _batch_mesh(mesh: Mesh, count: int, color: Color, cutoff := 0.0,
		center := Vector3.ZERO) -> MultiMesh:
	var instance := MultiMeshInstance3D.new()
	if not canopy_materials.has(color):
		var foliage := ShaderMaterial.new()
		foliage.shader = FOLIAGE_SHADER
		foliage.set_shader_parameter("tint", color)
		canopy_materials[color] = foliage
	instance.material_override = canopy_materials[color]
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = count
	instance.multimesh = batch
	instance.position = center
	if cutoff > 0.0:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = cutoff
		instance.visibility_range_end_margin = 8.0
	add_child(instance)
	return batch


func _place(batch: MultiMesh, index: int, point: Vector3, scale_value: Vector3, angle: float) -> void:
	batch.set_instance_transform(index, Transform3D(Basis(Vector3.UP, angle).scaled_local(scale_value), point))
	batch.set_instance_color(index, Color.WHITE.darkened(rng.randf_range(0.0, 0.16)))















