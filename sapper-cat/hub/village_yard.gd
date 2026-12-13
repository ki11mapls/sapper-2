extends "res://hub/details.gd"

const TIMBER := Color(0.454, 0.421, 0.377)
const METAL_DARK := Color(0.32, 0.32, 0.32)
const SOIL := Color(0.421, 0.372, 0.325)
const STONE := Color(0.56, 0.56, 0.56)
const CLOTH_TONE := Color(0.72, 0.72, 0.72)
const PICKETS := 0
const CORRUGATED := 1
const WIRE := 2
const FRUIT := Color(0.650, 0.539, 0.405)

var log_mesh := CylinderMesh.new()
var shrub_mesh := SphereMesh.new()
var trunk_mesh := CylinderMesh.new()
var crown_mesh := SphereMesh.new()
var rim_mesh := TorusMesh.new()


func _ready() -> void:
	log_mesh.top_radius = 0.115
	log_mesh.bottom_radius = 0.115
	log_mesh.height = 0.70
	log_mesh.radial_segments = 7
	shrub_mesh.radius = 0.52
	shrub_mesh.height = 0.73
	shrub_mesh.radial_segments = 7
	shrub_mesh.rings = 4
	trunk_mesh.top_radius = 0.13
	trunk_mesh.bottom_radius = 0.18
	trunk_mesh.height = 2.80
	trunk_mesh.radial_segments = 7
	crown_mesh.radius = 1.27
	crown_mesh.height = 2.06
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 5
	rim_mesh.inner_radius = 0.235
	rim_mesh.outer_radius = 0.28
	rim_mesh.rings = 9
	rim_mesh.ring_segments = 6


func fence(left: float, right: float, z: float, gate_x: float, facing: float,
		style: int, vehicle_gate: bool, repaired: bool) -> void:
	var hinge := gate_x + 0.88
	var drive_end := hinge + 2.82 if vehicle_gate else hinge
	_fence_section(left, gate_x - 0.88, z, style, repaired)
	_fence_section(drive_end, right, z, style, false)
	var posts := [gate_x - 0.88, hinge]
	if vehicle_gate:
		posts.append(drive_end)
		for leaf in range(2):
			var center := hinge + 0.70 + leaf * 1.41
			box(Vector3(center, 0.53, z), Vector3(1.37, 0.91, 0.085), METAL_DARK)
			for rib in range(5):
				box(Vector3(center + (rib - 2) * 0.23, 0.53, z + facing * 0.052),
						Vector3(0.032, 0.82, 0.030), STONE)
			_bar(Vector3(center - 0.57, 0.20, z + facing * 0.068),
					Vector3(center + 0.57, 0.86, z + facing * 0.068), 0.042, TIMBER)
	for x in posts:
		box(Vector3(x, 0.51, z), Vector3(0.15, 1.02, 0.15), STONE if vehicle_gate else TIMBER)
	if vehicle_gate:
		box(Vector3(hinge, 0.49, z - facing * 0.36), Vector3(0.081, 0.82, 0.68), METAL_DARK)
		box(Vector3(hinge - 0.039, 0.55, z - facing * 0.63), Vector3(0.035, 0.07, 0.10), STONE)
	else:
		for height in [0.29, 0.59]:
			box(Vector3(hinge, height, z - facing * 0.37), Vector3(0.071, 0.07, 0.74), TIMBER)
		for picket in range(4):
			box(Vector3(hinge, 0.42, z - facing * (0.12 + picket * 0.18)),
					Vector3(0.071, 0.69, 0.10), TIMBER)


func _fence_section(left: float, right: float, z: float, style: int, repaired: bool) -> void:
	var length := right - left
	if length < 0.16:
		return
	var center := (left + right) * 0.5
	if style == CORRUGATED:
		box(Vector3(center, 0.46, z), Vector3(length, 0.82, 0.076), METAL_DARK)
		var count := maxi(2, roundi(length * 4.1))
		for i in range(count):
			var x := left + (i + 0.5) * length / count
			var tint := STONE if repaired and i < 3 else TIMBER
			for side in [-1, 1]:
				box(Vector3(x, 0.46, z + side * 0.042), Vector3(0.048, 0.76, 0.021), tint)
	elif style == WIRE:
		for y in [0.23, 0.44, 0.65]:
			box(Vector3(center, y, z), Vector3(length, 0.024, 0.023), METAL_DARK)
		for x in [left + length * 0.26, left + length * 0.73]:
			_bar(Vector3(x - 0.35, 0.21, z), Vector3(x + 0.35, 0.66, z), 0.024, METAL_DARK)
	else:
		for y in [0.28, 0.57]:
			box(Vector3(center, y, z), Vector3(length, 0.068, 0.072), TIMBER)
		var count := maxi(2, roundi(length * 4.5))
		for i in range(count):
			var is_patch := repaired and i in [3, 4, 5]
			var x := left + (i + 0.5) * length / count
			var slat := box(Vector3(x, 0.42, z + (0.06 if is_patch else 0.032)),
					Vector3(0.124, 0.74 if is_patch else 0.71, 0.05), STONE if is_patch else TIMBER)
			if not is_patch:
				slat.rotation.z = (i % 3 - 1) * 0.025
	for x in [left, center, right]:
		box(Vector3(x, 0.45, z), Vector3(0.11, 0.91, 0.115), TIMBER)

func home_yard(house: Node3D, facing: float, number: int) -> void:
	var front: Vector3 = house.to_global(Vector3(0, 0, house.depth * 0.5))
	var back: Vector3 = house.to_global(Vector3(0, 0, -house.depth * 0.5))
	var side := -1.0 if number % 2 == 0 else 1.0
	if house.rear_addition_side != 0:
		side = -signf(house.to_global(Vector3(house.rear_addition_side, 0, 0)).x - house.position.x)
	if number % 3 != 0:
		bench(front + Vector3(side * 2.30, 0, facing * 0.74), facing)
	if number in [1, 4, 7, 11, 14, 17]:
		var shed_at := back + Vector3(side * 2.35, 0, -facing * 1.84)
		_shed(shed_at)
		_barrel(shed_at + Vector3(-side * 1.50, 0, 0))
		_firewood(shed_at + Vector3(0, 0, facing * 1.06))
	elif number in [2, 5, 9, 12, 15, 18]:
		_gardens(back + Vector3(side * 1.66, 0, -facing * 2.02))
		if number in [2, 15] and house.rear_addition_side == 0:
			_clothesline(back + Vector3(-side * 1.86, 0, -facing * 2.32))
	elif number in [3, 10, 16]:
		_clothesline(back + Vector3(0, 0, -facing * 1.91))
	if number in [3, 12, 15]:
		_bicycle(front + Vector3(-side * 2.34, 0, facing * 0.53))
	elif number in [4, 9, 17]:
		_wheelbarrow(back + Vector3(-side * 2.02, 0, -facing * 1.41))
	if number in [2, 5, 15, 18]:
		_fruit_tree(back + Vector3(-side * 2.73, 0, -facing * 3.04), number)
	if number in [5, 10, 14]:
		_trellis(back + Vector3(-side * 2.05, 0, -facing * 2.38))
	elif number % 3 != 0:
		shrubs(back + Vector3(3.2, 0, -facing * 1.30))


func bench(at: Vector3, facing: float = 1.0) -> void:
	box(at + Vector3.UP * 0.41, Vector3(1.37, 0.085, 0.39), TIMBER)
	box(at + Vector3(0, 0.65, -facing * 0.17), Vector3(1.35, 0.18, 0.066), TIMBER)
	for x in [-0.48, 0.48]:
		box(at + Vector3(x, 0.21, 0), Vector3(0.095, 0.42, 0.31), METAL_DARK)
		box(at + Vector3(x, 0.54, -facing * 0.16), Vector3(0.067, 0.41, 0.063), METAL_DARK)


func supply_crate(at: Vector3) -> void:
	box(at + Vector3.UP * 0.22, Vector3(0.67, 0.44, 0.55), TIMBER)
	for x in [-0.22, 0.22]:
		box(at + Vector3(x, 0.452, 0), Vector3(0.067, 0.024, 0.57), STONE)


func well(at: Vector3) -> void:
	cylinder(at + Vector3.UP * 0.31, 0.61, 0.62, STONE)
	cylinder(at + Vector3.UP * 0.63, 0.51, 0.03, METAL_DARK)
	for x in [-0.57, 0.57]:
		box(at + Vector3(x, 1.03, 0), Vector3(0.12, 1.95, 0.12), TIMBER)
		var roof := box(at + Vector3(x * 0.62, 1.95, 0), Vector3(0.84, 0.105, 1.20), METAL_DARK)
		roof.rotation.z = -signf(x) * 0.43
	_bar(at + Vector3(-0.57, 1.19, 0), at + Vector3(0.72, 1.19, 0), 0.09, TIMBER)
	_bar(at + Vector3(0, 1.19, 0), at + Vector3(0, 0.82, 0), 0.022, TIMBER)


func tree(at: Vector3, scale_value: float) -> void:
	prop(trunk_mesh, at + Vector3.UP * 1.36 * scale_value, TIMBER).scale = Vector3.ONE * scale_value
	for i in range(3):
		var offset := Vector3((i - 1) * 0.63, 2.90 + (i % 2) * 0.54, (i % 2) * 0.50)
		prop(crown_mesh, at + offset * scale_value, Color(0.381, 0.445, 0.354)).scale = Vector3.ONE * scale_value


func _fruit_tree(at: Vector3, number: int) -> void:
	prop(trunk_mesh, at + Vector3.UP * 0.85, TIMBER).scale = Vector3(0.86, 0.62, 0.86)
	for i in range(4):
		var angle := i * TAU / 4.0
		var bough := at + Vector3(cos(angle) * 0.46, 1.86 + (i % 2) * 0.26, sin(angle) * 0.42)
		prop(crown_mesh, bough, Color(0.381, 0.445, 0.354)).scale = Vector3(0.58, 0.55, 0.57)
		var fruit := bough + Vector3(cos(angle + 0.55) * 0.52, -0.07 + (number % 2) * 0.16, sin(angle + 0.55) * 0.52)
		prop(shrub_mesh, fruit, FRUIT).scale = Vector3.ONE * 0.20


func _trellis(at: Vector3) -> void:
	for x in [-0.95, 0.95]:
		for z in [-0.49, 0.49]:
			box(at + Vector3(x, 0.97, z), Vector3(0.072, 1.94, 0.072), TIMBER)
		box(at + Vector3(x, 1.91, 0), Vector3(0.088, 0.083, 1.13), TIMBER)
	for z in [-0.50, -0.16, 0.16, 0.50]:
		box(at + Vector3(0, 1.94, z), Vector3(2.12, 0.053, 0.061), TIMBER)
	for i in range(5):
		prop(shrub_mesh, at + Vector3((i - 2) * 0.36, 1.98 + (i % 2) * 0.13, (i % 3 - 1) * 0.27),
				Color(0.381, 0.445, 0.354)).scale = Vector3(0.61, 0.29, 0.54)
	_bar(at + Vector3(-0.88, 0.10, -0.46), at + Vector3(-0.87, 1.90, -0.46), 0.038, METAL_DARK)


func shrubs(at: Vector3) -> void:
	for i in range(3):
		var offset := Vector3((i - 1) * 0.46, 0.31, (i % 2) * 0.21)
		prop(shrub_mesh, at + offset, Color(0.454, 0.421, 0.377)).scale = Vector3.ONE * (0.74 + (i % 2) * 0.24)


func _shed(at: Vector3) -> void:
	box(at + Vector3.UP * 0.77, Vector3(1.87, 1.54, 1.36), TIMBER)
	box(at + Vector3(0, 0.66, 0.688), Vector3(0.68, 1.32, 0.05), METAL_DARK)
	box(at + Vector3(0, 1.60, 0), Vector3(2.04, 0.13, 1.58), STONE, false, 0.10)


func _barrel(at: Vector3) -> void:
	cylinder(at + Vector3.UP * 0.41, 0.30, 0.82, METAL_DARK)
	for height in [0.14, 0.67, 0.82]:
		cylinder(at + Vector3.UP * height, 0.311, 0.039, STONE)


func _firewood(at: Vector3) -> void:
	for i in range(6):
		var log := prop(log_mesh, at + Vector3((i % 3 - 1) * 0.23, 0.12 + (i / 3) * 0.21, 0), STONE)
		log.rotation.x = PI * 0.5


func _gardens(at: Vector3) -> void:
	for side in [-1, 1]:
		var bed := at + Vector3(side * 0.73, 0, 0)
		box(bed + Vector3.UP * 0.065, Vector3(1.13, 0.13, 2.30), SOIL)
		for edge in [-1, 1]:
			box(bed + Vector3(edge * 0.54, 0.11, 0), Vector3(0.09, 0.15, 2.31), TIMBER)
		for i in range(4):
			for row in [-1, 1]:
				var plant := prop(shrub_mesh, bed + Vector3(row * 0.24, 0.19, (i - 1.5) * 0.45), Color(0.442, 0.512, 0.395))
				plant.scale = Vector3(0.24, 0.25, 0.24)


func _clothesline(at: Vector3) -> void:
	for x in [-1.22, 1.22]:
		box(at + Vector3(x, 0.91, 0), Vector3(0.081, 1.81, 0.081), TIMBER)
	_bar(at + Vector3(-1.22, 1.69, 0), at + Vector3(1.22, 1.69, 0), 0.024, METAL_DARK)
	for i in range(3):
		var cloth := box(at + Vector3((i - 1) * 0.66, 1.42 + i * 0.048, 0), Vector3(0.42, 0.50 - i * 0.09, 0.039), CLOTH_TONE)
		cloth.rotation.x = 0.09 * (i - 1)


func _bicycle(at: Vector3) -> void:
	for x in [-0.46, 0.46]:
		var wheel := prop(rim_mesh, at + Vector3(x, 0.28, 0), METAL_DARK)
		wheel.rotation.x = PI * 0.5
		_bar(at + Vector3(x - 0.20, 0.28, 0), at + Vector3(x + 0.20, 0.28, 0), 0.019, STONE)
	_bar(at + Vector3(-0.46, 0.28, 0), at + Vector3(-0.11, 0.62, 0), 0.035, METAL_DARK)
	_bar(at + Vector3(-0.11, 0.62, 0), at + Vector3(0.33, 0.57, 0), 0.035, METAL_DARK)
	_bar(at + Vector3(0.33, 0.71, 0), at + Vector3(0.46, 0.28, 0), 0.035, METAL_DARK)
	_bar(at + Vector3(0.46, 0.28, 0), at + Vector3(-0.46, 0.28, 0), 0.034, METAL_DARK)
	box(at + Vector3(-0.11, 0.66, 0), Vector3(0.19, 0.058, 0.085), METAL_DARK)


func _wheelbarrow(at: Vector3) -> void:
	cylinder(at + Vector3(0, 0.19, 0.43), 0.17, 0.10, METAL_DARK).rotation.z = PI * 0.5
	box(at + Vector3(0, 0.40, 0.05), Vector3(0.52, 0.25, 0.73), STONE).rotation.x = -0.15
	for side in [-1, 1]:
		_bar(at + Vector3(side * 0.20, 0.36, 0.34), at + Vector3(side * 0.20, 0.53, -0.68), 0.05, TIMBER)
		_bar(at + Vector3(side * 0.16, 0.10, -0.28), at + Vector3(side * 0.16, 0.39, -0.15), 0.043, METAL_DARK)


func _bar(a: Vector3, b: Vector3, size: float, tint: Color) -> void:
	var direction := b - a
	var part := box((a + b) * 0.5, Vector3(size, size, direction.length() + 0.02), tint)
	var up := Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.93 else Vector3.UP
	part.basis = Basis.looking_at(direction, up)

