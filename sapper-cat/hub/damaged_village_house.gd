@tool
extends "res://hub/details.gd"

const FOUNDATION := Color(0.39, 0.39, 0.39)
const TIMBER := Color(0.451, 0.420, 0.375)
const TRIM := Color(0.72, 0.72, 0.72)
const GLASS := Color(0.311, 0.344, 0.361)
const REFLECTION := Color(0.52, 0.52, 0.52)
const SCORCH := Color(0.26, 0.26, 0.26)
const COTTAGE := 0
const BRICK := 1
const PLASTER := 2
const WALLS := [Color(0.74, 0.724, 0.683), Color(0.565, 0.455, 0.424), Color(0.625, 0.605, 0.551)]
const ROOFS := [Color(0.410, 0.416, 0.386), Color(0.417, 0.357, 0.343), Color(0.454, 0.484, 0.508)]
const BRICK_JOINT := Color(0.637, 0.575, 0.533)

@export_enum("Whitewashed cottage", "Brick house", "Plastered timber-trim house") var variant := COTTAGE
@export var ridge_parallel := false
@export_range(-1, 1) var rear_addition_side := 0
@export var house_seed := 1
@export_range(0, 3) var damage := 1
@export var width := 6.8
@export var depth := 7.0

var random := RandomNumberGenerator.new()
var wall_tint: Color
var roof_tint: Color
var wall_height: float


func _ready() -> void:
	random.seed = house_seed
	wall_tint = WALLS[variant]
	roof_tint = ROOFS[variant]
	var nominal_height: float = [2.22, 2.61, 2.43][variant]
	wall_height = nominal_height + random.randf_range(-0.06, 0.06)
	_build_shell()
	_build_roof()
	if rear_addition_side != 0 and damage < 2:
		_build_rear_addition()
	if damage >= 2:
		_scatter()


func _build_shell() -> void:
	if variant == COTTAGE:
		for side in [-1, 1]:
			box(Vector3(side * (width * 0.5 + 0.095), 0.16, 0),
					Vector3(0.10, 0.32, depth + 0.31), SCORCH)
			box(Vector3(side * width * 0.30, 0.16, depth * 0.5 + 0.10),
					Vector3(width * 0.40, 0.32, 0.105), SCORCH)
		box(Vector3(0, 0.16, -depth * 0.5 - 0.10), Vector3(width + 0.26, 0.32, 0.105), SCORCH)
	else:
		box(Vector3(0, 0.06, 0), Vector3(width + 0.17, 0.17, depth + 0.17), FOUNDATION)
	box(Vector3(0, 0.071, 0), Vector3(width - 0.30, 0.025, depth - 0.30), TIMBER)
	for side in [-1, 1]:
		var x := float(side) * width * 0.5
		var broken: bool = damage >= 2 and side == (1 if house_seed % 2 == 0 else -1)
		if broken:
			for i in range(5):
				var z := (i - 2.0) * depth / 5.0
				var height := wall_height
				if i in [1, 2, 3]:
					height *= random.randf_range(0.26, 0.54) if damage == 2 or i != 2 else 0.11
				box(Vector3(x, height * 0.5, z), Vector3(0.22, height, depth / 5.0), wall_tint, true)
				if height < wall_height:
					_exposed_edge(Vector3(x, height, z))
		else:
			box(Vector3(x, wall_height * 0.5, 0), Vector3(0.22, wall_height, depth), wall_tint, true)
			for z in [-depth * 0.22, depth * 0.22]:
				_side_window(Vector3(x + float(side) * 0.12, 0, z), float(side) * PI * 0.5)
			if variant == BRICK:
				for course in [0.37, 0.69, 0.99]:
					box(Vector3(x + side * 0.113, course, 0),
							Vector3(0.018, 0.033, depth - 0.05), BRICK_JOINT)
		var rear_height := wall_height * (0.50 if damage == 3 and side == 1 else 1.0)
		box(Vector3(side * width * 0.25, rear_height * 0.5, -depth * 0.5),
				Vector3(width * 0.5, rear_height, 0.22), wall_tint, true)
	_build_front()


func _side_window(at: Vector3, angle: float) -> void:
	var window := Node3D.new()
	window.position = at
	window.rotation.y = angle
	add_child(window)
	for item in _glazed_window(0.0, 0.02, 1.01, 1.24 if variant == COTTAGE else 0.96, _window_height()):
		item.reparent(window, false)


func _build_front() -> void:
	var z := depth * 0.5
	var segment := width / 5.0
	for i in range(5):
		var x := (i - 2.0) * segment
		if i == 2:
			if damage <= 2:
				box(Vector3(0, wall_height - 0.18, z), Vector3(segment, 0.36, 0.21), wall_tint, true)
			continue
		if i in [1, 3]:
			box(Vector3(x, 0.47, z), Vector3(segment, 0.94, 0.22), wall_tint, true)
			if i != 3 or damage < 2:
				box(Vector3(x, wall_height - 0.27, z), Vector3(segment, 0.54, 0.22), wall_tint, true)
			for side in [-1, 1]:
				box(Vector3(x + side * segment * 0.41, 1.39, z), Vector3(segment * 0.18, 0.91, 0.22), wall_tint, true)
			if damage < 2:
				var span := segment * (0.76 if variant == COTTAGE else 0.65)
				_glazed_window(x, z + 0.127, 0.95, span, _window_height())
				box(Vector3(x, 1.39, z), Vector3(segment * 0.64, 0.89, 0.12), GLASS, true)
				if damage == 1 and i == (1 if house_seed % 2 == 0 else 3):
					_board_window(x, z)
			else:
				box(Vector3(x, 0.946, z + 0.12), Vector3(segment * 0.73, 0.08, 0.14), TIMBER)
				if i == 1:
					_board_window(x, z)
		else:
			var height := wall_height if i == 0 or damage < 2 else wall_height * 0.57
			box(Vector3(x, height * 0.5, z), Vector3(segment, height, 0.24), wall_tint, true)
			if variant == BRICK:
				_brick_courses(x, z + 0.13, segment, height)
	_build_entrance(z, segment)
	if damage >= 2:
		for i in range(6):
			var x := segment * 1.06 + random.randf_range(0, segment * 0.64)
			box(Vector3(x, 0.20 + i * 0.14, z + 0.13), Vector3(random.randf_range(0.24, 0.58), 0.10, 0.012), SCORCH)


func _window_height() -> float:
	return 0.63 if variant == COTTAGE else (0.96 if variant == BRICK else 0.82)


func _glazed_window(x: float, z: float, sill: float, span: float, height: float) -> Array[Node3D]:
	var parts: Array[Node3D] = []
	var frame := TIMBER if variant == PLASTER else TRIM
	var mid := sill + height * 0.5
	parts.append(box(Vector3(x, mid, z), Vector3(span, height, 0.083), frame))
	for pane in [-1, 1]:
		var px := x + float(pane) * span * 0.229
		parts.append(box(Vector3(px, mid, z + 0.050),
				Vector3(span * 0.387, height * 0.82, 0.014), GLASS))
		parts.append(box(Vector3(px, sill + height * 0.73, z + 0.061),
				Vector3(span * 0.32, 0.043, 0.010), REFLECTION))
	parts.append(box(Vector3(x, sill - 0.018, z + 0.04), Vector3(span + 0.18, 0.092, 0.21), frame))
	if variant == PLASTER:
		for side in [-1, 1]:
			var px: float = x + side * (span * 0.5 + 0.09)
			parts.append(box(Vector3(px, mid, z + 0.045), Vector3(0.17, height + 0.12, 0.095), TIMBER))
		parts.append(box(Vector3(x, sill + height + 0.04, z + 0.054),
				Vector3(span + 0.38, 0.12, 0.12), TIMBER))
	return parts


func _brick_courses(x: float, z: float, span: float, height: float) -> void:
	for i in range(5):
		var y := 0.41 + i * 0.33
		if y > height - 0.1:
			break
		box(Vector3(x, y, z), Vector3(span - 0.03, 0.031, 0.026), BRICK_JOINT)
		box(Vector3(x + (0.23 if i % 2 == 0 else -0.23), y - 0.144, z),
				Vector3(0.041, 0.23, 0.026), BRICK_JOINT)

func _board_window(x: float, z: float) -> void:
	for i in range(2):
		var board := box(Vector3(x, 1.20 + i * 0.34, z + 0.19), Vector3(width * 0.154, 0.15, 0.045), TIMBER)
		board.rotation.z = -0.13 + i * 0.18


func _build_entrance(z: float, span: float) -> void:
	box(Vector3(0, 0.045, z + 0.29), Vector3(span + 0.26, 0.09, 0.66), FOUNDATION)
	for side in [-1, 1]:
		box(Vector3(side * span * 0.47, 0.93, z + 0.13), Vector3(0.095, 1.86, 0.10), TRIM)
	if damage >= 2:
		return
	if variant == COTTAGE:
		_build_veranda(z, span)
	else:
		var reach := 0.97 if variant == BRICK else 0.65
		box(Vector3(0, 1.94, z + reach * 0.43), Vector3(span + 0.63, 0.085, reach), roof_tint, false, 0.12)
		for side in [-1, 1]:
			var x: float = side * (span * 0.5 + 0.17)
			_bar(Vector3(x, 1.61, z + 0.09), Vector3(x, 1.92, z + reach * 0.72), 0.057, TIMBER)
	var door := box(Vector3(-span * 0.46, 0.93, z - 0.26), Vector3(0.065, 1.79, 0.86), TIMBER)
	door.rotation.y = -0.08
	box(Vector3(-span * 0.425, 0.92, z - 0.60), Vector3(0.065, 0.047, 0.082), TRIM)


func _build_veranda(z: float, span: float) -> void:
	var outside := z + 0.99
	box(Vector3(0, 0.047, z + 0.48), Vector3(span + 0.71, 0.094, 1.15), FOUNDATION)
	box(Vector3(0, 1.97, z + 0.49), Vector3(span + 0.87, 0.11, 1.27), roof_tint, false, 0.10)
	for side in [-1, 1]:
		var x: float = side * (span * 0.5 + 0.29)
		box(Vector3(x, 0.40, z + 0.51), Vector3(0.095, 0.72, 1.04), wall_tint)
		box(Vector3(x, 1.26, z + 0.51), Vector3(0.074, 0.91, 0.98), GLASS)
		for at_z in [z + 0.08, z + 0.53, outside]:
			box(Vector3(x, 1.10, at_z), Vector3(0.098, 1.74, 0.09), TRIM)
		box(Vector3(x, 1.39, z + 0.50), Vector3(0.102, 0.066, 1.01), TRIM)
		var front_pane: float = x - side * 0.15
		box(Vector3(front_pane, 1.24, outside), Vector3(0.30, 0.93, 0.073), GLASS)
		box(Vector3(front_pane, 0.73, outside), Vector3(0.33, 0.081, 0.10), TRIM)


func _build_rear_addition() -> void:
	var x := rear_addition_side * width * 0.26
	var z := -depth * 0.5 - 0.66
	var tint := WALLS[COTTAGE] if variant == COTTAGE else TIMBER
	box(Vector3(x, 0.71, z), Vector3(1.95, 1.42, 1.36), tint, true)
	box(Vector3(x, 1.48, z - 0.025), Vector3(2.14, 0.117, 1.54), roof_tint, false, -0.17)
	box(Vector3(x, 0.92, z - 0.688), Vector3(0.64, 0.50, 0.065), TRIM)
	box(Vector3(x, 0.92, z - 0.725), Vector3(0.51, 0.38, 0.020), GLASS)


func _build_roof() -> void:
	var rise: float = [1.01, 1.59, 1.20][variant] + float(house_seed % 3) * 0.11
	var span := depth if ridge_parallel else width
	var run := width if ridge_parallel else depth
	var half := span * 0.5 + 0.32
	var slope := Vector2(half, rise).length()
	var step := (run + 0.40) / 7.0
	var first := get_child_count()
	var ridge_y := wall_height + rise
	for side in [-1, 1]:
		var angle: float = -side * atan2(rise, half)
		if damage < 2:
			var sheet := box(Vector3(side * half * 0.5, wall_height + rise * 0.5 + 0.06, 0),
					Vector3(slope + 0.07, 0.14, run + 0.42), roof_tint)
			sheet.rotation.z = angle
			var seams := 13 if variant == PLASTER else 3
			for i in range(seams):
				var z := (i - (seams - 1) * 0.5) * (run / (seams + 1.0))
				var seam := box(Vector3(side * half * 0.5, sheet.position.y + 0.096, z),
						Vector3(slope, 0.026, 0.045), FOUNDATION)
				seam.rotation.z = angle
				seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if damage == 1 and side == (1 if house_seed % 2 == 0 else -1):
				var patch := box(Vector3(side * half * 0.57, sheet.position.y - rise * 0.07 + 0.092, step * 1.55),
						Vector3(slope * 0.44, 0.032, step * 1.38), FOUNDATION)
				patch.rotation.z = angle
		else:
			for i in range(7):
				var z := (i - 3.0) * step
				var ridge := Vector3(0, ridge_y, z)
				var eave := Vector3(side * half, wall_height, z)
				var missing: bool = (side == 1 and i >= 3) or (damage == 3 and side == -1 and i in [2, 3, 5])
				if missing and i % 2 == 1:
					_bar(ridge, ridge.lerp(eave, 0.52) - Vector3.UP * 0.23, 0.11, SCORCH)
				else:
					_bar(ridge, eave, 0.10, TIMBER)
				if not missing:
					var panel := box((ridge + eave) * 0.5 + Vector3.UP * 0.06,
							Vector3(slope + 0.06, 0.14, step + 0.012), roof_tint)
					panel.rotation.z = angle
	if damage < 3:
		_gable(run * 0.5, rise, span)
		_gable(-run * 0.5, rise, span)
		box(Vector3(0, ridge_y + 0.079, 0), Vector3(0.18, 0.07, run + 0.46), roof_tint)
		box(Vector3(-span * 0.23, wall_height + 0.81, -run * 0.19), Vector3(0.43, 1.48, 0.41), FOUNDATION)
		box(Vector3(-span * 0.23, wall_height + 1.57, -run * 0.19), Vector3(0.50, 0.085, 0.48), TRIM)
		if variant == BRICK:
			box(Vector3(0, wall_height + rise * 0.40, run * 0.5 + 0.05), Vector3(0.54, 0.35, 0.09), TIMBER)
			for i in range(3):
				box(Vector3(0, wall_height + rise * 0.40 + (i - 1) * 0.085, run * 0.5 + 0.10),
						Vector3(0.51, 0.03, 0.065), FOUNDATION)
	else:
		_bar(Vector3(0, ridge_y, -run * 0.47), Vector3(0, ridge_y - 0.14, run * 0.27), 0.13, TIMBER)
	if ridge_parallel:
		var roof := Node3D.new()
		var end := get_child_count()
		add_child(roof)
		for i in range(end - 1, first - 1, -1):
			get_child(i).reparent(roof, false)
		roof.rotation.y = PI * 0.5


func _gable(z: float, rise: float, span: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-span * 0.5, wall_height - 0.035, z)
	var b := Vector3(span * 0.5, wall_height - 0.035, z)
	var c := Vector3(0, wall_height + rise, z)
	for vertex in ([a, c, b] if z > 0 else [a, b, c]):
		surface.add_vertex(vertex)
	surface.generate_normals()
	prop(surface.commit(), Vector3.ZERO, wall_tint)


func _exposed_edge(at: Vector3) -> void:
	for i in range(4):
		var height := random.randf_range(0.08, 0.24)
		box(at + Vector3(0, height * 0.5, (i - 1.5) * depth * 0.043),
				Vector3(0.19, height, depth * 0.031), wall_tint)


func _scatter() -> void:
	var pile_side := 1 if house_seed % 2 == 0 else -1
	for i in range(6 + damage * 2):
		var x := pile_side * random.randf_range(width * 0.31, width * 0.60)
		var z := depth * 0.5 + random.randf_range(-0.2, 1.25)
		var size := random.randf_range(0.16, 0.45)
		var chunk := box(Vector3(x, size * 0.20, z), Vector3(size, size * 0.61, size * 0.82), FOUNDATION)
		chunk.rotation = Vector3(0.17, random.randf_range(-PI, PI), -0.23)
	for i in range(3):
		var plank := box(Vector3(pile_side * (width * 0.40 + i * 0.25), 0.12, depth * 0.55 + i * 0.18),
				Vector3(0.14, 0.12, random.randf_range(0.65, 1.35)), TIMBER)
		plank.rotation = Vector3(0.08 * i, random.randf_range(-PI, PI), 0.09)


func _bar(a: Vector3, b: Vector3, size: float, tint: Color) -> void:
	var offset := b - a
	var bar := box((a + b) * 0.5, Vector3(size, size, offset.length() + size * 0.24), tint)
	var up := Vector3.RIGHT if absf(offset.normalized().dot(Vector3.UP)) > 0.92 else Vector3.UP
	bar.basis = Basis.looking_at(offset, up)






