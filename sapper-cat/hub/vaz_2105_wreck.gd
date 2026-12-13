@tool
extends "res://hub/details.gd"

const PANEL := Color(0.32, 0.32, 0.32)
const FRAME := Color(0.39, 0.39, 0.39)
const SOOT := Color(0.16, 0.16, 0.16)
const METAL_ASH := Color(0.47, 0.47, 0.47)
const EMPTY := Color(0.11, 0.11, 0.11)

@export var raised_hood := false


func _ready() -> void:
	_build_shell()
	_build_cabin()
	_build_wheels()
	_build_char()
	if not Engine.is_editor_hint():
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.72, 1.48 if raised_hood else 1.25, 4.12)
		collider.shape = shape
		collider.position.y = shape.size.y * 0.5
		add_child(collider)


func _build_shell() -> void:
	box(Vector3(0, 0.29, 0.04), Vector3(1.35, 0.17, 3.86), SOOT)
	box(Vector3(0, 0.48, 0.08), Vector3(1.59, 0.19, 3.67), PANEL)
	for side in [-1, 1]:
		var x := float(side)
		box(Vector3(x * 0.775, 0.64, -0.04), Vector3(0.14, 0.46, 1.09), PANEL)
		box(Vector3(x * 0.76, 0.715, 1.64), Vector3(0.17, 0.30, 0.65), FRAME)
		box(Vector3(x * 0.757, 0.733, -1.52), Vector3(0.15, 0.30, 0.88), PANEL)
		_bar(Vector3(x * 0.805, 0.862, -1.93), Vector3(x * 0.806, 0.872, 1.98), 0.067, FRAME)
		for z in [-0.22, 0.49]:
			box(Vector3(x * 0.850, 0.774, z), Vector3(0.033, 0.044, 0.15), SOOT)
		for z in [-0.52, 0.24, 0.91]:
			box(Vector3(x * 0.848, 0.664, z), Vector3(0.012, 0.36, 0.018), EMPTY)
		for axle in [-1.23, 1.24]:
			_bar(Vector3(x * 0.82, 0.47, axle - 0.37), Vector3(x * 0.82, 0.69, axle - 0.24), 0.09, FRAME)
			_bar(Vector3(x * 0.82, 0.69, axle - 0.24), Vector3(x * 0.82, 0.69, axle + 0.24), 0.09, FRAME)
			_bar(Vector3(x * 0.82, 0.69, axle + 0.24), Vector3(x * 0.82, 0.47, axle + 0.37), 0.09, FRAME)
	box(Vector3(0, 0.873, 1.57), Vector3(1.52, 0.055, 0.87), PANEL)
	box(Vector3(0, 0.50, -2.02), Vector3(1.72, 0.105, 0.17), SOOT).rotation.y = -0.035
	box(Vector3(0, 0.49, 2.02), Vector3(1.68, 0.105, 0.17), SOOT).rotation.y = 0.04
	box(Vector3(0, 0.699, -1.952), Vector3(1.54, 0.28, 0.099), FRAME)
	box(Vector3(0, 0.714, -2.011), Vector3(0.746, 0.177, 0.025), EMPTY)
	for side in [-1, 1]:
		box(Vector3(side * 0.58, 0.719, -2.013), Vector3(0.34, 0.184, 0.024), EMPTY)
		box(Vector3(side * 0.61, 0.72, 2.005), Vector3(0.37, 0.127, 0.027), EMPTY)
	box(Vector3(0, 0.85, -1.44), Vector3(1.30, 0.040, 0.91), SOOT)
	if raised_hood:
		var hood := box(Vector3(0.01, 1.267, -1.17), Vector3(1.48, 0.056, 1.05), FRAME, false, 0.88)
		for i in range(5):
			var stain := BoxMesh.new()
			stain.size = Vector3(0.16 + i * 0.054, 0.016, 0.28)
			var mark := prop(stain, Vector3.ZERO, SOOT)
			mark.reparent(hood, false)
			mark.position = Vector3(-0.49 + i * 0.22, 0.035, -0.30 + (i % 3) * 0.23)
		_bar(Vector3(0.38, 0.89, -1.48), Vector3(0.38, 1.40, -1.30), 0.025, SOOT)
	else:
		box(Vector3(0.01, 0.900, -1.44), Vector3(1.46, 0.059, 0.99), SOOT).rotation.z = -0.018


func _build_cabin() -> void:
	for side in [-1, 1]:
		var x := float(side)
		var lower_front := Vector3(x * 0.765, 0.89, -0.94)
		var upper_front := Vector3(x * 0.658, 1.40, -0.60)
		var upper_rear := Vector3(x * 0.648, 1.38, 0.92)
		var lower_rear := Vector3(x * 0.764, 0.90, 1.17)
		_bar(lower_front, upper_front, 0.105, FRAME)
		_bar(upper_front, upper_rear, 0.096, FRAME)
		_bar(upper_rear, lower_rear, 0.102, FRAME)
		_bar(Vector3(x * 0.76, 0.87, 0.18), Vector3(x * 0.65, 1.39, 0.18), 0.070, SOOT)
		_bar(Vector3(x * 0.41, 0.55, -0.12), Vector3(x * 0.40, 0.97, 0.07), 0.085, SOOT)
		_bar(Vector3(x * 0.42, 0.56, 0.63), Vector3(x * 0.43, 0.92, 0.82), 0.085, SOOT)
	box(Vector3(0, 1.404, 0.16), Vector3(1.31, 0.075, 1.57), PANEL).rotation.z = 0.018
	box(Vector3(0, 0.87, -0.72), Vector3(1.44, 0.13, 0.23), SOOT)
	var steering := TorusMesh.new()
	steering.inner_radius = 0.11
	steering.outer_radius = 0.17
	steering.rings = 12
	steering.ring_segments = 8
	prop(steering, Vector3(-0.39, 0.975, -0.65), SOOT).rotation.x = 0.83


func _build_wheels() -> void:
	for side in [-1, 1]:
		var x := float(side)
		for axle in [-1.23, 1.24]:
			var z: float = axle
			cylinder(Vector3(x * 0.73, 0.282, z), 0.283, 0.223, SOOT).rotation.z = PI / 2.0
			cylinder(Vector3(x * 0.846, 0.282, z), 0.164, 0.032, METAL_ASH).rotation.z = PI / 2.0
			cylinder(Vector3(x * 0.869, 0.282, z), 0.068, 0.027, SOOT).rotation.z = PI / 2.0


func _build_char() -> void:
	var shadow := CylinderMesh.new()
	shadow.top_radius = 1.0
	shadow.bottom_radius = 0.98
	shadow.height = 0.008
	shadow.radial_segments = 13
	var scorch := prop(shadow, Vector3(0.07, 0.031, -0.04), Color(0.26, 0.26, 0.26))
	scorch.scale = Vector3(1.31, 1, 2.02)
	for side in [-1, 1]:
		var x := float(side)
		for i in range(7):
			var z := -0.54 + i * 0.158
			var patch := box(Vector3(x * 0.847, 0.68 + (i % 3) * 0.064, z),
					Vector3(0.013, 0.12 + (i % 4) * 0.041, 0.105), METAL_ASH if i % 3 == 0 else SOOT)
			patch.rotation.x = float(i % 3 - 1) * 0.23


func _bar(a: Vector3, b: Vector3, size: float, tint: Color) -> void:
	var offset := b - a
	var bar := box((a + b) * 0.5, Vector3(size, size, offset.length() + size * 0.45), tint)
	var up := Vector3.RIGHT if absf(offset.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP
	bar.basis = Basis.looking_at(offset, up)
