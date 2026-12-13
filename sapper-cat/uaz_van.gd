@tool
extends StaticBody3D

const AXLES := [-1.28, 1.23]
const ARCH_CENTER_Y := 0.43
const ARCH_RADIUS := 0.49
const SILL_HEIGHT := 0.70

@export var monochrome := false
var paint: StandardMaterial3D
var trim: StandardMaterial3D
var rubber: StandardMaterial3D
var glass: StandardMaterial3D
var metal: StandardMaterial3D
var tire_mesh: ArrayMesh


func _ready() -> void:
	paint = _material(Color("#62695a"), 0.72)
	trim = _material(Color("#343733"))
	rubber = _material(Color("#222423"))
	rubber.vertex_color_use_as_albedo = true
	glass = _material(Color("#48575a"), 0.43)
	metal = _material(Color("#7c807a"), 0.64)
	var lamp := _material(Color("#c7c8bb"), 0.37)
	var marker := _material(Color("#8b635b"))
	tire_mesh = _build_tire_mesh()
	_build_shell()
	_box(Vector3(0, 0.56, 0), Vector3(1.44, 0.24, 3.76), rubber)
	for side in [-1.0, 1.0]:
		_build_side(side)
		for axle in AXLES:
			_build_wheel(Vector3(side * 0.89, 0.43, axle), side)
	_build_front(lamp)
	_build_rear(marker)
	_build_roof_rack()

	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.25, 2.35, 4.72)
	collider.shape = shape
	collider.position = Vector3(0, 1.18, 0.04)
	add_child(collider)


func _build_shell() -> void:
	var rings := [
		_outline(0.91, 2.06, 1.98, 0.23, 0.70),
		_outline(0.99, 2.18, 2.07, 0.22, 1.40),
		_outline(0.99, 2.04, 2.05, 0.22, 2.13),
		_outline(0.91, 1.98, 1.98, 0.24, 2.34),
		_outline(0.79, 1.85, 1.86, 0.28, 2.41),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for row in range(rings.size() - 1):
		var bottom: PackedVector3Array = rings[row]
		var top: PackedVector3Array = rings[row + 1]
		for index in range(8):
			if row == 0 and index in [2, 6]:
				continue
			var next := (index + 1) % 8
			for vertex in [bottom[index], bottom[next], top[index], bottom[next], top[next], top[index]]:
				surface.add_vertex(vertex)
	var roof: PackedVector3Array = rings.back()
	for index in range(1, roof.size() - 1):
		surface.add_vertex(roof[0])
		surface.add_vertex(roof[index])
		surface.add_vertex(roof[index + 1])
	surface.generate_normals()
	_mesh(surface.commit(), Vector3.ZERO, paint)
	_build_sills()


func _outline(width: float, front: float, rear: float, bevel: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-width + bevel, y, -front), Vector3(width - bevel, y, -front),
		Vector3(width, y, -front + bevel), Vector3(width, y, rear - bevel),
		Vector3(width - bevel, y, rear), Vector3(-width + bevel, y, rear),
		Vector3(-width, y, rear - bevel), Vector3(-width, y, -front + bevel),
	])


func _build_side(side: float) -> void:
	for window in [Vector2(-1.53, 0.56), Vector2(-0.69, 0.70),
			Vector2(0.20, 0.73), Vector2(1.17, 0.82)]:
		_side_window(side, window.x, window.y, window.x < -1.0)
	_bar(Vector3(side * 0.995, 2.13, -1.79), Vector3(side * 0.995, 2.13, 1.79), 0.025, paint)
	_bar(Vector3(side * 0.988, 1.35, -1.93), Vector3(side * 0.988, 1.35, 1.83), 0.025, paint)
	for split in [-1.12, 0.64, 1.66]:
		_bar(Vector3(side * 0.997, 1.96, split), Vector3(side * 0.997, 1.40, split), 0.012, trim)
		_bar(Vector3(side * 0.997, 1.40, split), Vector3(side * 0.946, 0.94, split), 0.013, trim)
	for handle in [-1.29, 0.50]:
		_box(Vector3(side * 1.014, 1.42, handle), Vector3(0.038, 0.042, 0.14), trim)
	_box(Vector3(side * 0.95, 0.84, 0.12), Vector3(0.11, 0.085, 1.38), trim)
	_bar(Vector3(side * 0.91, 1.70, -1.85), Vector3(side * 1.14, 1.84, -1.84), 0.038, trim)
	_box(Vector3(side * 1.14, 1.88, -1.83), Vector3(0.084, 0.19, 0.12), trim)


func _side_window(side: float, center: float, width: float, cab: bool) -> void:
	_window_panel(side, 1.001, center, width, 0.49, 0.050, 0.11 if cab else 0.0, trim)
	_window_panel(side, 1.007, center, width - 0.065, 0.42, 0.037, 0.09 if cab else 0.0, glass)
	if cab:
		_bar(Vector3(side * 1.010, 1.59, center - width * 0.26),
				Vector3(side * 1.010, 1.99, center - width * 0.21), 0.018, trim)


func _window_panel(side: float, x: float, center: float, width: float, height: float,
		corner: float, rake: float, material: Material) -> void:
	var w := width * 0.5
	var h := height * 0.5
	var outline := PackedVector2Array([
		Vector2(-w + corner, -h), Vector2(w - corner, -h), Vector2(w, -h + corner),
		Vector2(w, h - corner), Vector2(w - corner, h), Vector2(-w + rake + corner, h),
		Vector2(-w + rake, h - corner), Vector2(-w, -h + corner),
	])
	if side < 0.0:
		outline.reverse()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1, outline.size() - 1):
		for point in [outline[0], outline[index], outline[index + 1]]:
			surface.add_vertex(Vector3(side * x, 1.79 + point.y, center + point.x))
	surface.generate_normals()
	_mesh(surface.commit(), Vector3.ZERO, material)


func _build_tire_mesh() -> ArrayMesh:
	const TREAD_STEPS := 32
	var profile := PackedVector2Array([
		Vector2(0.24, -0.15), Vector2(0.36, -0.15), Vector2(0.423, -0.119),
		Vector2(0.443, -0.061), Vector2(0.443, 0.061), Vector2(0.423, 0.119),
		Vector2(0.36, 0.15), Vector2(0.24, 0.15),
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for band in range(profile.size() - 1):
		for step in range(TREAD_STEPS):
			var angle := TAU * step / TREAD_STEPS
			var next := TAU * (step + 1) / TREAD_STEPS
			var lower := profile[band]
			var upper := profile[band + 1]
			var shade := 0.72 if band in [2, 3, 4] and (step + band) % 2 == 0 else 1.0
			surface.set_color(Color(shade, shade, shade))
			var a := Vector3(cos(angle) * lower.x, lower.y, sin(angle) * lower.x)
			var b := Vector3(cos(next) * lower.x, lower.y, sin(next) * lower.x)
			var c := Vector3(cos(angle) * upper.x, upper.y, sin(angle) * upper.x)
			var d := Vector3(cos(next) * upper.x, upper.y, sin(next) * upper.x)
			for vertex in [a, b, c, b, d, c]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()


func _build_wheel(center: Vector3, side: float) -> void:
	var tire := _mesh(tire_mesh, center + Vector3.UP * 0.012, rubber)
	tire.rotation.z = PI / 2.0
	var wheel_center := center + Vector3.UP * 0.012
	var rim := _cylinder(wheel_center, 0.247, 0.304, 18, metal)
	rim.rotation.z = PI / 2.0
	var inset := _cylinder(wheel_center + Vector3.RIGHT * side * 0.154, 0.207, 0.012, 18, trim)
	inset.rotation.z = PI / 2.0
	var hub := _cylinder(wheel_center + Vector3.RIGHT * side * 0.168, 0.119, 0.026, 12, metal)
	hub.rotation.z = PI / 2.0
	for index in range(5):
		var angle := index * TAU / 5.0
		var bolt := Vector3(side * 0.184, cos(angle) * 0.077, sin(angle) * 0.077)
		_cylinder(wheel_center + bolt, 0.015, 0.019, 6, trim).rotation.z = PI / 2.0


func _build_sills() -> void:
	var arch_edge_angle := asin((SILL_HEIGHT - ARCH_CENTER_Y) / ARCH_RADIUS)
	var body_edge := PackedVector2Array([Vector2(-1.83, SILL_HEIGHT)])
	for axle in AXLES:
		var arch := PackedVector2Array()
		for index in range(10):
			var angle := lerpf(PI - arch_edge_angle, arch_edge_angle, index / 9.0)
			arch.append(Vector2(axle + cos(angle) * ARCH_RADIUS, ARCH_CENTER_Y + sin(angle) * ARCH_RADIUS))
		body_edge.append_array(arch)
		for side in [-1.0, 1.0]:
			_build_arch_trim(arch, axle, side)
	body_edge.append(Vector2(1.75, SILL_HEIGHT))

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for index in range(body_edge.size() - 1):
			var first := body_edge[index]
			var next := body_edge[index + 1]
			var a := Vector3(side * _sill_width(first.y), first.y, first.x)
			var b := Vector3(side * _sill_width(next.y), next.y, next.x)
			var c := Vector3(side * 0.99, 1.40, lerpf(-1.96, 1.85, (first.x + 1.83) / 3.58))
			var d := Vector3(side * 0.99, 1.40, lerpf(-1.96, 1.85, (next.x + 1.83) / 3.58))
			_add_quad(surface, a, b, c, d, side)
	surface.generate_normals()
	_mesh(surface.commit(), Vector3.ZERO, paint)


func _sill_width(height: float) -> float:
	return lerpf(0.91, 0.99, (height - SILL_HEIGHT) / (1.40 - SILL_HEIGHT))


func _build_arch_trim(arch: PackedVector2Array, axle: float, side: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2(axle, ARCH_CENTER_Y)
	for index in range(arch.size() - 1):
		var first := arch[index]
		var next := arch[index + 1]
		var outer_first := center + (first - center) * 1.13
		var outer_next := center + (next - center) * 1.13
		var a := Vector3(side * 1.017, first.y, first.x)
		var b := Vector3(side * 1.017, next.y, next.x)
		var c := Vector3(side * (_sill_width(outer_first.y) + 0.020), outer_first.y, outer_first.x)
		var d := Vector3(side * (_sill_width(outer_next.y) + 0.020), outer_next.y, outer_next.x)
		_add_quad(surface, a, b, c, d, side)
		var inside_first := Vector3(side * 0.81, first.y, first.x)
		var inside_next := Vector3(side * 0.81, next.y, next.x)
		_add_quad(surface, inside_first, inside_next, a, b, side)
	surface.generate_normals()
	_mesh(surface.commit(), Vector3.ZERO, trim)


func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: float) -> void:
	var vertices := [a, b, c, b, d, c] if side > 0.0 else [c, b, a, c, d, b]
	for vertex in vertices:
		surface.add_vertex(vertex)


func _build_front(lamp: Material) -> void:
	var windshield := _box(Vector3(0, 1.84, -2.107), Vector3(1.50, 0.49, 0.035), trim)
	windshield.rotation.x = 0.19
	for side in [-1.0, 1.0]:
		var pane := _box(Vector3(side * 0.373, 1.84, -2.131), Vector3(0.672, 0.395, 0.022), glass)
		pane.rotation.x = 0.19
		var pivot := Vector3(side * 0.08, 1.64, -2.187)
		var blade := Vector3(side * 0.35, 1.76, -2.164)
		_bar(pivot, blade, 0.014, metal)
		_bar(blade - Vector3.RIGHT * 0.14, blade + Vector3.RIGHT * 0.13, 0.016, trim)
		_cylinder(Vector3(side * 0.63, 1.155, -2.161), 0.183, 0.076, 18, trim).rotation.x = PI / 2.0
		_cylinder(Vector3(side * 0.63, 1.155, -2.204), 0.156, 0.019, 18, metal).rotation.x = PI / 2.0
		_cylinder(Vector3(side * 0.63, 1.155, -2.215), 0.137, 0.020, 18, lamp).rotation.x = PI / 2.0
		_box(Vector3(side * 0.68, 0.91, -2.13), Vector3(0.17, 0.072, 0.035), lamp)
		_bar(Vector3(side * 0.82, 0.65, -2.31), Vector3(side * 0.82, 1.33, -2.27), 0.062, trim)
	_box(Vector3(0, 1.17, -2.159), Vector3(0.74, 0.28, 0.054), trim)
	for index in range(5):
		_box(Vector3(0, 1.076 + index * 0.047, -2.19), Vector3(0.63, 0.014, 0.011), metal)
	_box(Vector3(0, 1.405, -2.186), Vector3(1.42, 0.018, 0.020), trim)
	_box(Vector3(0, 0.66, -2.25), Vector3(1.91, 0.14, 0.20), trim)
	_bar(Vector3(-0.82, 0.95, -2.30), Vector3(0.82, 0.95, -2.30), 0.055, trim)


func _build_rear(marker: Material) -> void:
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.397, 1.82, 2.06), Vector3(0.58, 0.45, 0.032), trim)
		_box(Vector3(side * 0.397, 1.82, 2.08), Vector3(0.50, 0.37, 0.016), glass)
		_box(Vector3(side * 0.74, 1.01, 2.045), Vector3(0.14, 0.25, 0.057), trim)
		_box(Vector3(side * 0.74, 1.035, 2.077), Vector3(0.10, 0.13, 0.024), marker)
		_box(Vector3(side * 0.74, 0.945, 2.077), Vector3(0.10, 0.039, 0.024), metal)
		for hinge_y in [1.21, 2.08]:
			_box(Vector3(side * 0.68, hinge_y, 2.063), Vector3(0.089, 0.045, 0.038), paint)
	_box(Vector3(0, 1.39, 2.078), Vector3(0.023, 1.33, 0.030), trim)
	_box(Vector3(0, 0.66, 2.07), Vector3(1.91, 0.15, 0.17), trim)
	var spare := _mesh(tire_mesh, Vector3(0.44, 1.24, 2.186), rubber)
	spare.scale = Vector3.ONE * 0.91
	spare.rotation.x = PI / 2.0
	_cylinder(Vector3(0.44, 1.24, 2.23), 0.222, 0.17, 18, metal).rotation.x = PI / 2.0
	_cylinder(Vector3(0.44, 1.24, 2.32), 0.18, 0.016, 18, trim).rotation.x = PI / 2.0
	_cylinder(Vector3(0.44, 1.24, 2.333), 0.077, 0.021, 10, metal).rotation.x = PI / 2.0
	_box(Vector3(-0.16, 1.28, 2.089), Vector3(0.13, 0.039, 0.06), trim)
	for side in [-0.72, -0.40]:
		_bar(Vector3(side, 1.10, 2.10), Vector3(side, 2.46, 2.01), 0.037, trim)
	for rung in range(5):
		var y := 1.23 + rung * 0.25
		_bar(Vector3(-0.72, y, 2.11), Vector3(-0.40, y, 2.11), 0.035, trim)


func _build_roof_rack() -> void:
	for side in [-1.0, 1.0]:
		var x: float = side * 0.73
		_bar(Vector3(x, 2.58, -1.73), Vector3(x, 2.58, 1.72), 0.049, trim)
		for z in [-1.53, -0.19, 1.36]:
			_bar(Vector3(x, 2.34, z), Vector3(x, 2.58, z), 0.055, trim)
	for z in [-1.73, -1.13, -0.47, 0.23, 0.96, 1.72]:
		_bar(Vector3(-0.73, 2.50, z), Vector3(0.73, 2.50, z), 0.046, trim)


func _material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	var gray := color.get_luminance()
	material.albedo_color = Color(gray, gray, gray, color.a).lerp(color, 0.38) if monochrome else color
	material.roughness = roughness
	return material


func _mesh(shape: Mesh, center: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material
	instance.position = center
	add_child(instance)
	return instance


func _box(center: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	return _mesh(shape, center, material)


func _cylinder(center: Vector3, radius: float, length: float, sides: int, material: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	shape.radial_segments = sides
	shape.rings = 0
	return _mesh(shape, center, material)


func _bar(start: Vector3, end: Vector3, width: float, material: Material) -> void:
	var offset := end - start
	var bar := _box((start + end) * 0.5, Vector3(width, width, offset.length() + width * 0.4), material)
	var up := Vector3.RIGHT if absf(offset.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
	bar.basis = Basis.looking_at(offset, up)



