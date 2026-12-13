@tool
extends RefCounted

const ORIGIN := Vector2(-32.0, -57.0)
const STEP := 0.5
const COLUMNS := 129
const ROWS := 153
const BASE_HEIGHT := -0.04
const SHOULDER_START_Z := 2.2
const ROAD_EDGE_Z := 4.85
const ROAD_WIDTH := 5.6
const ROAD_HEIGHT := 1.60

var heights := PackedFloat32Array()
var cliff_side := 1.0
var cliff_phase := 0.0
var ravine_phase := 0.0


func generate(seed_value: int, trail_segments: PackedVector4Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi_range(0, 2147483647)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.055
	noise.fractal_octaves = 2
	noise.fractal_gain = 0.28
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	cliff_side = side
	cliff_phase = rng.randf_range(0.0, TAU)
	ravine_phase = rng.randf_range(0.0, TAU)
	var hill := Vector2(side * rng.randf_range(6.0, 10.0), rng.randf_range(-18.0, -11.0))
	var hollow := Vector2(-side * rng.randf_range(4.0, 9.0), rng.randf_range(-30.0, -17.0))
	var ridge := Vector2(side * rng.randf_range(4.0, 11.0), rng.randf_range(-38.0, -31.0))
	heights.resize(COLUMNS * ROWS)
	for row in range(ROWS):
		for column in range(COLUMNS):
			var point := ORIGIN + Vector2(column, row) * STEP
			var elevation := 2.55 * exp(-point.distance_squared_to(hill) / 69.0)
			elevation -= 2.25 * exp(-point.distance_squared_to(hollow) / 61.0)
			elevation += 1.60 * exp(-point.distance_squared_to(ridge) / 92.0)
			elevation += noise.get_noise_2dv(point) * 1.1
			var ravine_width := absf(point.x - ravine_x_at(point.y))
			var ravine_length := smoothstep(-39.0, -32.0, point.y) * (1.0 - smoothstep(-13.0, -6.0, point.y))
			var cut := 2.55 * (1.0 - smoothstep(0.38, 2.7, ravine_width)) * ravine_length
			var cliff_distance := (point.x - cliff_x_at(point.y)) * cliff_side
			var cliff_length := smoothstep(-39.0, -32.0, point.y) * (1.0 - smoothstep(-14.0, -7.0, point.y))
			var shelf := 3.15 * smoothstep(-0.55, 1.05, cliff_distance) * cliff_length
			if cut > 0.0 or shelf > 0.0:
				var clearance_squared := _trail_clearance_squared(point, trail_segments)
				var clearance := sqrt(clearance_squared)
				elevation += shelf * smoothstep(1.7, 4.2, clearance)
				elevation -= cut * smoothstep(1.45, 3.1, clearance)
			var outside_base := smoothstep(3.0, 8.0, point.length())
			var forest_height := BASE_HEIGHT + elevation * outside_base
			var embankment := smoothstep(-5.5, SHOULDER_START_Z - STEP, point.y)
			heights[row * COLUMNS + column] = lerpf(forest_height, ROAD_HEIGHT, embankment)


func cliff_x_at(z: float) -> float:
	return cliff_side * (14.4 + sin(z * 0.24 + cliff_phase) * 1.1)


func ravine_x_at(z: float) -> float:
	return sin(z * 0.22 + ravine_phase) * 1.12 + sin(z * 0.48 + ravine_phase) * 0.40


func _trail_clearance_squared(point: Vector2, segments: PackedVector4Array) -> float:
	var nearest := 4.2 * 4.2
	for segment in segments:
		if point.y < minf(segment.y, segment.w) - 4.2 or point.y > maxf(segment.y, segment.w) + 4.2:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(point,
				Vector2(segment.x, segment.y), Vector2(segment.z, segment.w))
		nearest = minf(nearest, closest.distance_squared_to(point))
	return nearest


func height_at(point: Vector2) -> float:
	var grid := (point - ORIGIN) / STEP
	grid = grid.clamp(Vector2.ZERO, Vector2(COLUMNS - 1, ROWS - 1))
	var column := mini(floori(grid.x), COLUMNS - 2)
	var row := mini(floori(grid.y), ROWS - 2)
	var fraction := grid - Vector2(column, row)
	var index := row * COLUMNS + column
	var top_left := heights[index]
	var top_right := heights[index + 1]
	var bottom_left := heights[index + COLUMNS]
	var bottom_right := heights[index + COLUMNS + 1]
	# Match the diagonal used by the rendered triangles.
	if fraction.x + fraction.y <= 1.0:
		return top_left + (top_right - top_left) * fraction.x + (bottom_left - top_left) * fraction.y
	return bottom_right + (bottom_left - bottom_right) * (1.0 - fraction.x) \
			+ (top_right - bottom_right) * (1.0 - fraction.y)


func build_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	vertices.resize(heights.size())
	normals.resize(heights.size())
	for row in range(ROWS):
		for column in range(COLUMNS):
			var index := row * COLUMNS + column
			var point := ORIGIN + Vector2(column, row) * STEP
			vertices[index] = Vector3(point.x, heights[index], point.y)
			var left := heights[row * COLUMNS + maxi(column - 1, 0)]
			var right := heights[row * COLUMNS + mini(column + 1, COLUMNS - 1)]
			var back := heights[maxi(row - 1, 0) * COLUMNS + column]
			var front := heights[mini(row + 1, ROWS - 1) * COLUMNS + column]
			normals[index] = Vector3(left - right, 2.0 * STEP, back - front).normalized()
			if row < ROWS - 1 and column < COLUMNS - 1:
				indices.append_array([index, index + 1, index + COLUMNS,
						index + 1, index + COLUMNS + 1, index + COLUMNS])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
