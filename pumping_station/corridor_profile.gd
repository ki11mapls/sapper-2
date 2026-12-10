extends RefCounted

# Test geometry for the player capsule and detector, in level XZ coordinates.
const APPROACH := [
	Vector2(-29,46), Vector2(-21,42), Vector2(-13,44), Vector2(-6,40),
	Vector2(-8,34), Vector2(1,36), Vector2(7,31), Vector2(13,32),
	Vector2(16,26), Vector2(17,21), Vector2(17,15), Vector2(22,14),
	Vector2(23,10), Vector2(26,9)
]
const CLEARANCE := 1.26
const ENTRY := [Vector2(-64.5,73), Vector2(-64,69), Vector2(-58,54),
	Vector2(-47,48), Vector2(-32,46), APPROACH[0]]

static func distance_to_path(point: Vector2, path: Array = APPROACH) -> float:
	var distance := INF
	for i in range(1,path.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point,path[i-1],path[i])
		distance = minf(distance,point.distance_to(closest))
	return distance

static func edge_candidates(rng: RandomNumberGenerator) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in range(1,APPROACH.size()):
		var start: Vector2 = APPROACH[i-1]
		var end: Vector2 = APPROACH[i]
		var lateral := (end-start).normalized().orthogonal()
		var steps := ceili(start.distance_to(end)/1.12)
		for j in steps:
			for side in [-1.0,1.0]:
				var progress := (j+rng.randf_range(0.35,0.65))/steps
				var offset: float = rng.randf_range(1.33,1.42)*side
				result.append(start.lerp(end,progress)+lateral*offset)
	return result
