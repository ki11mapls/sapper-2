@tool
extends "res://hub/details.gd"

const PAINT := Color(0.380, 0.436, 0.381)
const EDGE := Color(0.438, 0.490, 0.434)
const TRIM := Color(0.19, 0.19, 0.19)
const GLASS := Color(0.26, 0.26, 0.26)
const LAMP := Color(0.78, 0.78, 0.78)
const ALLOY := Color(0.61, 0.61, 0.61)
const AXLES := [-1.57, 1.52]


func _ready() -> void:
	_build_cab()
	_build_body()
	_build_wheels()
	_build_trim()
	if not Engine.is_editor_hint():
		var collider := CollisionShape3D.new()
		collider.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.15, 1.90, 4.98)
		collider.shape = shape
		collider.position.y = 0.95
		add_child(collider)


func _build_cab() -> void:
	var lower := PackedVector3Array([
		Vector3(-0.88, 1.25, -1.02), Vector3(0.88, 1.25, -1.02),
		Vector3(0.88, 1.26, 0.93), Vector3(-0.88, 1.26, 0.93),
	])
	var upper := PackedVector3Array([
		Vector3(-0.80, 1.99, -0.76), Vector3(0.80, 1.99, -0.76),
		Vector3(0.82, 1.99, 0.89), Vector3(-0.82, 1.99, 0.89),
	])
	_quad(upper[3], upper[2], upper[1], upper[0], PAINT)
	box(Vector3(0, 1.991, 0.065), Vector3(1.59, 0.026, 1.62), PAINT)
	for i in range(4):
		var next := (i + 1) % 4
		_quad(lower[i], lower[next], upper[next], upper[i], PAINT)
		var out := Vector3((float(i == 1) - float(i == 3)) * 0.009, 0,
				(float(i == 2) - float(i == 0)) * 0.009)
		if i in [1, 3]:
			_window(lower[i], lower[next], upper[next], upper[i], 0.07, 0.46, out)
			_window(lower[i], lower[next], upper[next], upper[i], 0.51, 0.93, out)
		else:
			_window(lower[i], lower[next], upper[next], upper[i], 0.08, 0.92, out)


func _window(a: Vector3, b: Vector3, c: Vector3, d: Vector3, from: float, to: float, out: Vector3) -> void:
	_quad(a.lerp(b, from).lerp(d.lerp(c, from), 0.10) + out,
			a.lerp(b, to).lerp(d.lerp(c, to), 0.10) + out,
			a.lerp(b, to).lerp(d.lerp(c, to), 0.86) + out,
			a.lerp(b, from).lerp(d.lerp(c, from), 0.86) + out, GLASS)


func _build_body() -> void:
	box(Vector3(0, 0.70, 0), Vector3(1.48, 0.31, 4.70), TRIM)
	box(Vector3(0, 1.0, -0.15), Vector3(1.83, 0.48, 2.45), PAINT)
	box(Vector3(0, 0.94, 1.70), Vector3(1.78, 0.38, 1.47), PAINT)
	box(Vector3(0, 1.14, 1.70), Vector3(1.50, 0.04, 1.43), TRIM)
	for rib in range(-3, 4):
		box(Vector3(rib * 0.19, 1.166, 1.70), Vector3(0.028, 0.02, 1.40), PAINT)
	for side in [-1, 1]:
		box(Vector3(side * 0.832, 1.28, 1.70), Vector3(0.16, 0.30, 1.48), PAINT)
		box(Vector3(side * 0.833, 1.439, 1.70), Vector3(0.17, 0.026, 1.49), EDGE)
	box(Vector3(0, 1.25, 2.43), Vector3(1.82, 0.36, 0.14), PAINT)
	box(Vector3(0, 0.97, -2.20), Vector3(1.85, 0.48, 0.55), PAINT)
	box(Vector3(0, 1.23, -1.74), Vector3(1.85, 0.12, 1.44), PAINT)
	box(Vector3(0, 1.298, -1.72), Vector3(1.11, 0.024, 1.36), PAINT)
	for side in [-1, 1]:
		_quad(Vector3(side * 0.925, 1.20, -2.46), Vector3(side * 0.925, 1.20, -1.02),
				Vector3(side * 0.925, 0.92, -1.02), Vector3(side * 0.925, 0.92, -2.46), PAINT)

func _build_wheels() -> void:
	for side in [-1, 1]:
		for z in AXLES:
			cylinder(Vector3(side * 0.88, 0.42, z), 0.42, 0.28, TRIM).rotation.z = PI / 2.0
			cylinder(Vector3(side * 1.025, 0.42, z), 0.23, 0.026, ALLOY).rotation.z = PI / 2.0
			cylinder(Vector3(side * 1.044, 0.42, z), 0.086, 0.034, TRIM).rotation.z = PI / 2.0
			var arch := PackedVector2Array([
				Vector2(-0.52, 0.51), Vector2(-0.46, 0.76), Vector2(-0.27, 0.90),
				Vector2(0.27, 0.90), Vector2(0.46, 0.76), Vector2(0.52, 0.51),
			])
			for i in range(arch.size() - 1):
				var a := Vector3(side * 0.96, arch[i].y, z + arch[i].x)
				var b := Vector3(side * 0.96, arch[i + 1].y, z + arch[i + 1].x)
				var fender := box((a + b) * 0.5, Vector3(0.20, 0.073, a.distance_to(b) + 0.028), EDGE)
				fender.rotation.x = atan2(a.y - b.y, b.z - a.z)
				var top := 1.04 if z < 0 else 0.97
				_quad(a, b, Vector3(side * 0.93, top, b.z), Vector3(side * 0.93, top, a.z), PAINT)

func _build_trim() -> void:
	box(Vector3(0, 0.76, -2.41), Vector3(1.97, 0.30, 0.22), PAINT)
	box(Vector3(0, 0.63, -2.45), Vector3(1.83, 0.10, 0.19), TRIM)
	box(Vector3(0, 0.72, -2.528), Vector3(0.84, 0.16, 0.028), TRIM)
	box(Vector3(0, 0.67, 2.46), Vector3(1.94, 0.18, 0.23), TRIM)
	_grille(0.56, 1.0, 1.19, -2.482, ALLOY)
	_grille(0.52, 1.023, 1.165, -2.49, TRIM)
	cylinder(Vector3(0, 1.091, -2.511), 0.052, 0.018, ALLOY).rotation.x = PI / 2.0
	box(Vector3(0, 0.78, -2.549), Vector3(0.30, 0.082, 0.015), LAMP)
	box(Vector3(0, 1.31, 2.512), Vector3(0.34, 0.065, 0.035), TRIM)
	box(Vector3(0, 1.15, 2.509), Vector3(0.40, 0.145, 0.023), TRIM)
	box(Vector3(0, 1.15, 2.527), Vector3(0.30, 0.072, 0.014), LAMP)
	for side in [-1, 1]:
		_quad(Vector3(side * 0.53, 1.015, -2.486), Vector3(side * 0.90, 1.064, -2.486),
				Vector3(side * 0.91, 1.185, -2.486), Vector3(side * 0.53, 1.159, -2.486), LAMP)
		for x in [0.64, 0.79]:
			cylinder(Vector3(side * x, 1.106, -2.501), 0.052, 0.018, ALLOY).rotation.x = PI / 2.0
		box(Vector3(side * 0.75, 0.775, -2.528), Vector3(0.20, 0.12, 0.026), TRIM)
		cylinder(Vector3(side * 0.75, 0.775, -2.55), 0.042, 0.02, LAMP).rotation.x = PI / 2.0
		box(Vector3(side * 0.837, 1.22, 2.512), Vector3(0.13, 0.25, 0.032), TRIM)
		for row in range(3):
			box(Vector3(side * 0.837, 1.137 + row * 0.076, 2.533), Vector3(0.105, 0.061, 0.018),
					LAMP if row == 1 else ALLOY)
		box(Vector3(side * 1.0, 1.43, -0.76), Vector3(0.26, 0.15, 0.16), TRIM)
		box(Vector3(side * 0.91, 0.66, -0.11), Vector3(0.23, 0.092, 2.0), TRIM)
		for z in [-0.19, 0.65]:
			box(Vector3(side * 0.926, 1.175, z), Vector3(0.039, 0.046, 0.15), TRIM)
		box(Vector3(side * 0.92, 0.995, 0.07), Vector3(0.015, 0.026, 1.91), EDGE)
		box(Vector3(side * 0.922, 1.04, 0.23), Vector3(0.02, 0.37, 0.018), TRIM)


func _grille(half_width: float, bottom: float, top: float, z: float, tint: Color) -> void:
	var shoulder := bottom + 0.075
	_quad(Vector3(-half_width, shoulder, z), Vector3(half_width, shoulder, z),
			Vector3(half_width, top, z), Vector3(-half_width, top, z), tint)
	_quad(Vector3(-half_width * 0.76, bottom, z), Vector3(half_width * 0.76, bottom, z),
			Vector3(half_width, shoulder, z), Vector3(-half_width, shoulder, z), tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [a, b, c, a, c, d]:
		surface.add_vertex(vertex)
	surface.generate_normals()
	var panel := prop(surface.commit(), Vector3.ZERO, tint)
	var finish := material(tint).duplicate() as StandardMaterial3D
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	panel.material_override = finish




