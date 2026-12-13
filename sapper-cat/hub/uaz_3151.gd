@tool
extends "res://hub/details.gd"

const BODY := Color(0.434, 0.464, 0.371)
const SHOULDER := Color(0.477, 0.503, 0.428)
const CANVAS := Color(0.610, 0.585, 0.513)
const SEAM := Color(0.31, 0.31, 0.31)
const GLASS := Color(0.25, 0.25, 0.25)
const RUBBER := Color(0.17, 0.17, 0.17)
const LENS := Color(0.85, 0.85, 0.85)
const MARKER := Color(0.64, 0.64, 0.64)
const AXLES := [-1.17, 1.20]
const TIRE_RADIUS := 0.425


func _ready() -> void:
	_build_body()
	_build_canvas()
	_build_front()
	_build_rear()
	if not Engine.is_editor_hint():
		var collider := CollisionShape3D.new()
		collider.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.96, 2.06, 4.26)
		collider.shape = shape
		collider.position = Vector3(0, 1.03, 0.06)
		add_child(collider)


func _build_body() -> void:
	box(Vector3(0, 0.48, 0), Vector3(1.35, 0.19, 3.64), RUBBER)
	box(Vector3(0, 1.015, 0.16), Vector3(1.70, 0.33, 3.43), BODY)
	box(Vector3(0, 0.77, 0.01), Vector3(1.68, 0.22, 1.30), BODY)
	box(Vector3(0, 1.175, 0.43), Vector3(1.65, 0.15, 2.67), BODY)
	for side in [-1, 1]:
		var x := float(side)
		box(Vector3(x * 0.857, 1.043, 0.12), Vector3(0.063, 0.080, 3.49), SHOULDER)
		box(Vector3(x * 0.86, 0.746, 0.04), Vector3(0.10, 0.09, 1.25), BODY)
		box(Vector3(x * 0.84, 0.612, 0.035), Vector3(0.16, 0.08, 1.22), RUBBER)
		for axle in AXLES:
			var z: float = axle
			_disc(Vector3(x * 0.79, TIRE_RADIUS, z), TIRE_RADIUS, 0.255, RUBBER, Vector3.FORWARD)
			_disc(Vector3(x * 0.927, TIRE_RADIUS, z), 0.228, 0.025, SEAM, Vector3.FORWARD)
			_disc(Vector3(x * 0.947, TIRE_RADIUS, z), 0.093, 0.03, RUBBER, Vector3.FORWARD)
			_arch(x, z)
		for z in [-0.69, 0.21, 0.98]:
			box(Vector3(x * 0.858, 0.901, z), Vector3(0.012, 0.30, 0.018), SEAM)
		for z in [-0.13, 0.71]:
			box(Vector3(x * 0.842, 1.17, z), Vector3(0.050, 0.045, 0.16), RUBBER)
		box(Vector3(x * 0.889, 1.213, -0.81), Vector3(0.054, 0.065, 0.105), MARKER)


func _arch(side: float, z: float) -> void:
	var shape := PackedVector2Array([
		Vector2(-0.49, 0.57), Vector2(-0.37, 0.88), Vector2(-0.27, 0.94),
		Vector2(0.29, 0.94), Vector2(0.38, 0.86), Vector2(0.49, 0.56),
	])
	for i in range(shape.size() - 1):
		var a := Vector3(side * 0.92, shape[i].y, z + shape[i].x)
		var b := Vector3(side * 0.92, shape[i + 1].y, z + shape[i + 1].x)
		_quad(a, b, Vector3(side * 0.853, 1.023, b.z), Vector3(side * 0.853, 1.023, a.z), BODY)
		_bar(a, b, 0.055, SHOULDER)


func _build_canvas() -> void:
	var base := PackedVector3Array([
		Vector3(-0.81, 1.23, -0.78), Vector3(0.81, 1.23, -0.78),
		Vector3(0.80, 1.22, 1.87), Vector3(-0.80, 1.22, 1.87),
	])
	var hem := PackedVector3Array([
		Vector3(-0.77, 1.96, -0.60), Vector3(0.77, 1.96, -0.60),
		Vector3(0.78, 1.95, 1.78), Vector3(-0.78, 1.95, 1.78),
	])
	var roof := PackedVector3Array([
		Vector3(-0.65, 2.035, -0.52), Vector3(0.65, 2.035, -0.52),
		Vector3(0.66, 2.035, 1.72), Vector3(-0.66, 2.035, 1.72),
	])
	_quad(roof[3], roof[2], roof[1], roof[0], CANVAS)
	for i in range(4):
		var j := (i + 1) % 4
		var outward := Vector3((float(i == 1) - float(i == 3)) * 0.012, 0,
				(float(i == 2) - float(i == 0)) * 0.012)
		_quad(hem[i], hem[j], roof[j], roof[i], CANVAS)
		if i == 0:
			_quad(base[i], base[j], hem[j], hem[i], BODY)
			_window(base[i], base[j], hem[j], hem[i], 0.05, 0.95, 0.11, 0.91, outward)
		elif i == 2:
			_quad(base[i], base[j], hem[j], hem[i], CANVAS)
			_window(base[i], base[j], hem[j], hem[i], 0.24, 0.76, 0.39, 0.83, outward)
		else:
			var a := base[i]
			var b := base[j]
			var c := hem[j]
			var d := hem[i]
			if i == 3:
				a = base[j]
				b = base[i]
				c = hem[i]
				d = hem[j]
			var soft_top_start := 0.68
			_quad(a, a.lerp(b, soft_top_start), d.lerp(c, soft_top_start), d, BODY)
			_quad(a.lerp(b, soft_top_start), b, c, d.lerp(c, soft_top_start), CANVAS)
			_window(a, b, c, d, 0.08, 0.34, 0.14, 0.85, outward)
			_window(a, b, c, d, 0.39, 0.64, 0.14, 0.85, outward)
			for offset in [0.71, 0.81, 0.91, 0.98]:
				var tie := a.lerp(b, offset) + outward
				_bar(tie + Vector3.UP * 0.095, tie + Vector3.DOWN * 0.024, 0.026, SEAM)
		_bar(hem[i], hem[j], 0.032, CANVAS)


func _build_front() -> void:
	box(Vector3(0, 0.97, -1.60), Vector3(1.72, 0.40, 0.79), BODY)
	box(Vector3(0, 1.128, -1.34), Vector3(1.66, 0.113, 1.17), SHOULDER)
	_quad(Vector3(-0.83, 1.198, -1.98), Vector3(0.83, 1.198, -1.98),
			Vector3(0.69, 1.273, -0.82), Vector3(-0.69, 1.273, -0.82), BODY)
	_bar(Vector3(-0.81, 1.194, -2.0), Vector3(0.81, 1.194, -2.0), 0.055, SHOULDER)
	box(Vector3(0, 0.702, -2.024), Vector3(1.88, 0.13, 0.16), RUBBER)
	for side in [-1, 1]:
		var x := float(side)
		_disc(Vector3(x * 0.598, 1.027, -2.006), 0.153, 0.055, RUBBER, Vector3.RIGHT)
		_disc(Vector3(x * 0.598, 1.027, -2.04), 0.119, 0.035, LENS, Vector3.RIGHT)
		_disc(Vector3(x * 0.655, 0.846, -2.011), 0.053, 0.035, MARKER, Vector3.RIGHT)
		_bar(Vector3(x * 0.785, 1.57, -0.69), Vector3(x * 0.99, 1.58, -0.78), 0.043, RUBBER)
		box(Vector3(x * 0.987, 1.62, -0.78), Vector3(0.13, 0.146, 0.059), RUBBER)
		_bar(Vector3(x * 0.45, 1.318, -0.772), Vector3(x * 0.23, 1.51, -0.724), 0.023, RUBBER)
	_slot(1.076, 0.74, 0.13)
	_slot(0.913, 0.80, 0.114)
	for x in [-0.23, 0.0, 0.23]:
		box(Vector3(x, 0.815, -2.007), Vector3(0.148, 0.034, 0.021), RUBBER)
	var badge := box(Vector3(0, 1.072, -2.045), Vector3(0.10, 0.043, 0.021), MARKER)
	badge.rotation.z = PI / 5.0


func _slot(y: float, width: float, height: float) -> void:
	box(Vector3(0, y, -2.010), Vector3(width - height, height, 0.035), RUBBER)
	for side in [-1, 1]:
		_disc(Vector3(side * (width - height) * 0.5, y, -2.010), height * 0.5,
				0.035, RUBBER, Vector3.RIGHT)


func _build_rear() -> void:
	box(Vector3(0, 0.953, 1.886), Vector3(1.65, 0.49, 0.14), BODY)
	box(Vector3(0, 0.654, 1.957), Vector3(1.76, 0.12, 0.15), RUBBER)
	for side in [-1, 1]:
		box(Vector3(side * 0.743, 0.877, 1.968), Vector3(0.125, 0.225, 0.039), SEAM)
		box(Vector3(side * 0.743, 0.923, 1.992), Vector3(0.093, 0.073, 0.02), MARKER)
		_bar(Vector3(side * 0.683, 1.23, 1.888), Vector3(side * 0.674, 1.91, 1.797), 0.025, SEAM)
	_disc(Vector3(0.19, 1.10, 2.006), 0.354, 0.24, RUBBER, Vector3.RIGHT)
	_disc(Vector3(0.19, 1.10, 2.132), 0.193, 0.027, SEAM, Vector3.RIGHT)
	_disc(Vector3(0.19, 1.10, 2.152), 0.077, 0.026, RUBBER, Vector3.RIGHT)
	box(Vector3(-0.43, 0.833, 1.976), Vector3(0.32, 0.122, 0.026), LENS)


func _disc(at: Vector3, radius: float, depth: float, tint: Color, axis: Vector3) -> void:
	cylinder(at, radius, depth, tint).rotate(axis, PI / 2.0)


func _bar(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var length := a.distance_to(b)
	var bar := box((a + b) * 0.5, Vector3(width, width, length + width * 0.35), tint)
	var up := Vector3.RIGHT if absf((b - a).normalized().dot(Vector3.UP)) > 0.93 else Vector3.UP
	bar.basis = Basis.looking_at(b - a, up)


func _window(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		left: float, right: float, bottom: float, top: float, out: Vector3) -> void:
	var low_left := a.lerp(b, left)
	var low_right := a.lerp(b, right)
	var high_left := d.lerp(c, left)
	var high_right := d.lerp(c, right)
	_quad(low_left.lerp(high_left, bottom) + out, low_right.lerp(high_right, bottom) + out,
			low_right.lerp(high_right, top) + out, low_left.lerp(high_left, top) + out, GLASS)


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

