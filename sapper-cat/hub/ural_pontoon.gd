@tool
extends "res://hub/details.gd"

const CAB := Color(0.458, 0.504, 0.414)
const FRAME := Color(0.22, 0.22, 0.22)
const RUBBER := Color(0.16, 0.16, 0.16)
const GLASS := Color(0.29, 0.29, 0.29)
const STEEL := Color(0.38, 0.38, 0.38)
const LIGHT := Color(0.73, 0.73, 0.73)
const FLOAT_TOP := Color(0.603, 0.569, 0.505)
const FLOAT_SIDE := Color(0.48, 0.48, 0.48)
const STRAP := Color(0.32, 0.32, 0.32)
const AXLES := [-3.35, -1.88, 2.48, 3.93]


func _ready() -> void:
	_build_frame()
	_build_cab()
	_build_wheels()
	_build_load()
	if not Engine.is_editor_hint():
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.0, 3.55, 10.1)
		collider.shape = shape
		collider.position = Vector3(0, 1.775, -0.25)
		add_child(collider)


func _build_frame() -> void:
	box(Vector3(0, 1.22, 0.15), Vector3(2.40, 0.46, 9.18), FRAME)
	box(Vector3(0, 1.72, 1.58), Vector3(2.85, 0.24, 6.12), STEEL)
	for side in [-1, 1]:
		var x := float(side)
		box(Vector3(x * 1.18, 1.53, 1.58), Vector3(0.21, 0.37, 6.26), FRAME)
		box(Vector3(x * 1.438, 1.75, 1.58), Vector3(0.024, 0.088, 6.0), LIGHT)
		box(Vector3(x * 1.06, 1.0, 0.43), Vector3(0.37, 0.49, 1.30), STEEL)
		for z in [-1.10, 0.60, 2.32, 4.18]:
			box(Vector3(x * 1.32, 1.94, z), Vector3(0.16, 0.34, 0.16), FRAME)
		for z in [-1.24, 0.22, 2.25, 4.49]:
			box(Vector3(x * 1.32, 1.58, z), Vector3(0.24, 0.18, 0.17), FRAME)
	for z in [-0.85, 0.52, 1.94, 3.36, 4.47]:
		box(Vector3(0, 1.89, z), Vector3(2.73, 0.11, 0.21), FRAME)
	box(Vector3(0, 1.17, 4.61), Vector3(2.64, 0.26, 0.20), FRAME)
	for side in [-1, 1]:
		box(Vector3(side * 1.10, 1.29, 4.73), Vector3(0.35, 0.14, 0.045), LIGHT)


func _build_cab() -> void:
	box(Vector3(0, 2.20, -3.10), Vector3(2.54, 1.31, 2.45), CAB)
	_beveled_cab_top()
	box(Vector3(0, 1.95, -4.34), Vector3(2.26, 0.60, 0.065), FRAME)
	for row in range(5):
		box(Vector3(0, 1.72 + row * 0.105, -4.38), Vector3(2.16, 0.036, 0.045), STEEL)
	var badge := box(Vector3(0, 1.97, -4.42), Vector3(0.16, 0.16, 0.045), LIGHT)
	badge.rotation.z = PI / 4.0
	box(Vector3(0, 1.32, -4.38), Vector3(2.73, 0.30, 0.30), FRAME)
	for side in [-1, 1]:
		var x := float(side)
		cylinder(Vector3(x * 0.98, 1.32, -4.552), 0.13, 0.055, LIGHT).rotation.x = PI / 2.0
		box(Vector3(x * 1.23, 1.31, -4.54), Vector3(0.13, 0.11, 0.055), LIGHT)
		box(Vector3(x * 1.29, 1.88, -3.1), Vector3(0.024, 0.08, 2.39), LIGHT)
		box(Vector3(x * 1.285, 2.39, -2.95), Vector3(0.036, 0.051, 0.21), FRAME)
		box(Vector3(x * 1.42, 1.51, -3.64), Vector3(0.27, 0.11, 0.68), FRAME)
		_bar(Vector3(x * 1.09, 3.23, -4.05), Vector3(x * 1.62, 3.18, -4.07), 0.065, FRAME)
		box(Vector3(x * 1.62, 3.06, -4.07), Vector3(0.22, 0.37, 0.13), FRAME)
		_bar(Vector3(x * 1.04, 3.94, -4.05), Vector3(x * 1.04, 3.94, -2.12), 0.06, FRAME)
		box(Vector3(x * 0.93, 1.25, -5.05), Vector3(0.10, 0.85, 0.12), FRAME)
		_bar(Vector3(x * 0.91, 1.14, -4.48), Vector3(x * 0.93, 1.08, -5.06), 0.12, FRAME)
	for y in [0.85, 1.66]:
		box(Vector3(0, y, -5.05), Vector3(2.00, 0.11, 0.13), FRAME)
	box(Vector3(0, 1.25, -5.05), Vector3(0.10, 0.84, 0.10), FRAME)
	box(Vector3(0, 3.94, -4.05), Vector3(2.08, 0.06, 0.06), FRAME)
	cylinder(Vector3(0.79, 3.96, -2.39), 0.095, 0.14, LIGHT)
	cylinder(Vector3(-0.74, 2.42, -1.75), 0.57, 0.32, RUBBER).rotation.x = PI / 2.0


func _beveled_cab_top() -> void:
	var a := Vector3(-1.27, 2.84, -4.32)
	var b := Vector3(1.27, 2.84, -4.32)
	var c := Vector3(1.16, 3.77, -4.12)
	var d := Vector3(-1.16, 3.77, -4.12)
	_quad(a, b, c, d, CAB)
	_window(a, b, c, d, 0.065, 0.484, Vector3(0, 0, -0.016))
	_window(a, b, c, d, 0.516, 0.935, Vector3(0, 0, -0.016))
	box(Vector3(0, 3.77, -3.00), Vector3(2.33, 0.12, 2.28), CAB)
	for side in [-1, 1]:
		var x := float(side)
		var lower_front := Vector3(x * 1.27, 2.84, -4.32)
		var lower_rear := Vector3(x * 1.27, 2.84, -1.88)
		var upper_rear := Vector3(x * 1.16, 3.77, -1.88)
		var upper_front := Vector3(x * 1.16, 3.77, -4.12)
		_quad(lower_front, lower_rear, upper_rear, upper_front, CAB)
		_window(lower_front, lower_rear, upper_rear, upper_front, 0.08, 0.52, Vector3(x * 0.014, 0, 0))
	box(Vector3(0, 3.31, -1.89), Vector3(2.31, 0.90, 0.08), CAB)


func _build_wheels() -> void:
	for axle in AXLES:
		var z: float = axle
		cylinder(Vector3(0, 0.68, z), 0.13, 2.47, FRAME).rotation.z = PI / 2.0
		for side in [-1, 1]:
			var x := float(side)
			cylinder(Vector3(x * 1.16, 0.68, z), 0.68, 0.46, RUBBER).rotation.z = PI / 2.0
			cylinder(Vector3(x * 1.405, 0.68, z), 0.34, 0.048, STEEL).rotation.z = PI / 2.0
			cylinder(Vector3(x * 1.446, 0.68, z), 0.13, 0.055, FRAME).rotation.z = PI / 2.0
			for i in range(10):
				var angle := TAU * float(i) / 10.0
				var tread := box(Vector3(x * 1.18, 0.68 + cos(angle) * 0.657, z + sin(angle) * 0.657),
						Vector3(0.40, 0.07, 0.145), RUBBER)
				tread.rotation.x = angle


func _build_load() -> void:
	for side in [-1, 1]:
		var x := float(side) * 0.62
		_pontoon(Vector3(x, 1.92, 1.64), 1.23, 0.66, 5.38)
		_pontoon(Vector3(x, 2.58, 1.64), 1.20, 0.62, 5.26)
	for z in [-0.08, 1.62, 3.42]:
		box(Vector3(0, 3.205, z), Vector3(2.23, 0.027, 0.095), STRAP)
		for side in [-1, 1]:
			var x := float(side)
			_bar(Vector3(x * 1.10, 3.20, z), Vector3(x * 1.41, 1.79, z + 0.30), 0.075, STRAP)


func _pontoon(at: Vector3, width: float, height: float, length: float) -> void:
	var w := width * 0.5
	var l := length * 0.5
	var lower := PackedVector2Array([
		Vector2(-w * 0.67, -l + 0.10), Vector2(w * 0.67, -l + 0.10),
		Vector2(w * 0.92, -l + 0.55), Vector2(w * 0.92, l - 0.55),
		Vector2(w * 0.67, l - 0.10), Vector2(-w * 0.67, l - 0.10),
		Vector2(-w * 0.92, l - 0.55), Vector2(-w * 0.92, -l + 0.55),
	])
	var upper := PackedVector2Array([
		Vector2(-w * 0.67, -l + 0.28), Vector2(w * 0.67, -l + 0.28),
		Vector2(w, -l + 0.67), Vector2(w, l - 0.67),
		Vector2(w * 0.67, l - 0.28), Vector2(-w * 0.67, l - 0.28),
		Vector2(-w, l - 0.67), Vector2(-w, -l + 0.67),
	])
	var top := at + Vector3.UP * height
	for i in range(upper.size()):
		var j := (i + 1) % upper.size()
		var a := top + Vector3(upper[i].x, 0, upper[i].y)
		var b := top + Vector3(upper[j].x, 0, upper[j].y)
		_quad(at + Vector3(lower[i].x, 0, lower[i].y),
				at + Vector3(lower[j].x, 0, lower[j].y), b, a, FLOAT_SIDE)
		_patch([top, a, b], FLOAT_TOP)
	for offset in [-1.74, -0.87, 0.0, 0.87, 1.74]:
		box(top + Vector3(0, 0.026, offset), Vector3(width * 0.94, 0.053, 0.060), STEEL)
		for side in [-1, 1]:
			box(at + Vector3(side * w, height * 0.56, offset), Vector3(0.053, height * 0.69, 0.068), STEEL)


func _bar(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var offset := b - a
	var bar := box((a + b) * 0.5, Vector3(width, width, offset.length()), tint)
	var up := Vector3.RIGHT if absf(offset.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP
	bar.basis = Basis.looking_at(offset, up)


func _window(a: Vector3, b: Vector3, c: Vector3, d: Vector3, left: float, right: float, out: Vector3) -> void:
	_quad(a.lerp(b, left).lerp(d.lerp(c, left), 0.10) + out,
			a.lerp(b, right).lerp(d.lerp(c, right), 0.10) + out,
			a.lerp(b, right).lerp(d.lerp(c, right), 0.85) + out,
			a.lerp(b, left).lerp(d.lerp(c, left), 0.85) + out, GLASS)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_patch([a, b, c, a, c, d], tint)


func _patch(vertices: Array[Vector3], tint: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in vertices:
		surface.add_vertex(vertex)
	surface.generate_normals()
	var panel := prop(surface.commit(), Vector3.ZERO, tint)
	var finish := material(tint).duplicate() as StandardMaterial3D
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	panel.material_override = finish
