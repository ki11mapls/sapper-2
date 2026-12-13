@tool
extends "res://hub/details.gd"

const NPC = preload("res://hub/npc.tscn")
const FLOOR := -5.0
const RAMP_RUN := 10.0
const PASSAGE_LENGTH := 4.0
const PASSAGE_CENTER := -RAMP_RUN - PASSAGE_LENGTH * 0.5
const BACK_WALL_Z := -26.0
const ROOM_WIDTH := 10.0
const ROOM_FRONT_Z := -RAMP_RUN - PASSAGE_LENGTH
const PASSAGE_WIDTH := 4.0
const ROOM_FLOOR_BOUNDS := Vector4(-ROOM_WIDTH * 0.5, BACK_WALL_Z, ROOM_WIDTH * 0.5, ROOM_FRONT_Z)
const PASSAGE_FLOOR_BOUNDS := Vector4(-PASSAGE_WIDTH * 0.5, ROOM_FRONT_Z, PASSAGE_WIDTH * 0.5, -RAMP_RUN)
const LABELS := ["Командный", "Жилой", "Склад"]

@export_enum("Командный", "Жилой", "Склад") var kind := 0
var station: Vector3
var spawn: Vector3
var cutaway_parts: Array[Node3D] = []


func _ready() -> void:
	_build_portal()
	_build_tunnel()
	_build_chamber()
	match kind:
		0: _office()
		1: _quarters()
		2: _storage()
	station = to_global(Vector3(0, FLOOR, -20.8))
	spawn = to_global(Vector3(0, FLOOR + 0.06, -23.0))


func show_cutaway(enabled: bool) -> void:
	for part in cutaway_parts:
		if part is MeshInstance3D:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			part.visible = not enabled


func _build_portal() -> void:
	ramp(Vector3.ZERO, 4.0, RAMP_RUN, -FLOOR)
	for side in [-1, 1]:
		cylinder(Vector3(side * 2.13, 1.2, -0.7), 0.16, 2.7, BEAM)
		cylinder(Vector3(side * 2.13, 0.55, -4.4), 0.14, 3.8, BEAM)
	canopy(Vector3(0, 2.63, -2.6), 5.1, 5.4)
	signpost(Vector3(-2.95, 1.55, 0.23), LABELS[kind])
	lamp(Vector3(0, 1.86, -0.75), 6.0)


func _build_tunnel() -> void:
	plank_floor(Vector3(0, FLOOR, PASSAGE_CENTER), PASSAGE_WIDTH, PASSAGE_LENGTH)
	cutaway_parts.append(box(Vector3(0, FLOOR + 2.78, PASSAGE_CENTER), Vector3(4, 0.27, PASSAGE_LENGTH), BEAM, true))
	cutaway_parts.append(occlude(Vector3(0, FLOOR + 2.78, PASSAGE_CENTER), Vector3(3.92, 0.23, PASSAGE_LENGTH - 0.1)))
	for side in [-1, 1]:
		var wall := box(Vector3(side * 1.88, FLOOR + 1.35, PASSAGE_CENTER), Vector3(0.24, 2.7, PASSAGE_LENGTH), BEAM, true)
		if side > 0:
			cutaway_parts.append(wall)
		for level in range(8):
			var plank := box(Vector3(side * 1.74, FLOOR + 0.18 + level * 0.315, PASSAGE_CENTER),
					Vector3(0.045, 0.297, PASSAGE_LENGTH), WOOD.lightened(level * 0.02))
			if side > 0:
				cutaway_parts.append(plank)
	var cable := cylinder(Vector3(1.64, FLOOR + 2.46, PASSAGE_CENTER), 0.027, PASSAGE_LENGTH, METAL)
	cable.rotation.x = PI / 2.0
	cutaway_parts.append(cable)
	for z in [-10.9, -13.1]:
		for side in [-1, 1]:
			cylinder(Vector3(side * 1.62, FLOOR + 1.34, z), 0.125, 2.67, BEAM)
		var beam := cylinder(Vector3(0, FLOOR + 2.54, z), 0.13, 3.65, BEAM)
		beam.rotation.z = PI / 2.0
		cutaway_parts.append(beam)
		lamp(Vector3(0, FLOOR + 2.43, z - 0.42), 6.4)


func _build_chamber() -> void:
	plank_floor(Vector3(0, FLOOR, (BACK_WALL_Z + ROOM_FRONT_Z) * 0.5), ROOM_WIDTH, ROOM_FRONT_Z - BACK_WALL_Z)
	cutaway_parts.append(box(Vector3(0, FLOOR + 2.98, -20.0), Vector3(10, 0.39, 12), BEAM, true))
	cutaway_parts.append(occlude(Vector3(0, FLOOR + 2.98, -20.0), Vector3(9.9, 0.35, 11.9)))
	for side in [-1, 1]:
		var wall := box(Vector3(side * 4.91, FLOOR + 1.48, -20.0), Vector3(0.18, 2.96, 12), BEAM, true)
		if side > 0:
			cutaway_parts.append(wall)
		cutaway_parts.append(box(Vector3(side * 3.49, FLOOR + 1.48, -14.04), Vector3(3.0, 2.96, 0.28), WOOD, true))
		for row in range(9):
			var plank := box(Vector3(side * 4.79, FLOOR + 0.19 + row * 0.3, -20.0), Vector3(0.065, 0.278, 12),
					WOOD.lightened((row % 4) * 0.05))
			if side > 0:
				cutaway_parts.append(plank)
	box(Vector3(0, FLOOR + 1.48, -25.91), Vector3(10, 2.96, 0.18), WOOD, true)
	for z in [-15.0, -18.0, -21.0, -24.0]:
		var beam := cylinder(Vector3(0, FLOOR + 2.69, z), 0.13, 9.84, BEAM)
		beam.rotation.z = PI / 2.0
		cutaway_parts.append(beam)
		lamp(Vector3(0, FLOOR + 2.57, z), 6.5)
	box(Vector3(1.14, FLOOR + 1.24, -13.83), Vector3(0.16, 0.23, 0.1), METAL)


func _office() -> void:
	var desk := Vector3(0, FLOOR, -22.1)
	table(desk, 2.9, 0.94)
	box(desk + Vector3(-0.53, 0.94, 0), Vector3(0.88, 0.018, 0.55), Color("#a49b76"))
	for i in range(5):
		box(desk + Vector3(-0.81 + i * 0.12, 0.952, -0.05 + sin(i) * 0.13),
				Vector3(0.032, 0.013, 0.19), Color("#687b51")).rotation.y = i * 0.53
	box(desk + Vector3(0.65, 1.04, 0), Vector3(0.46, 0.23, 0.39), METAL)
	cylinder(desk + Vector3(0.81, 1.35, 0), 0.018, 0.55, METAL)
	lamp(desk + Vector3(-1.07, 1.34, -0.23), 2.35, 0.9)
	cylinder(desk + Vector3(-1.07, 1.09, -0.23), 0.032, 0.38, METAL)
	box(Vector3(0, FLOOR + 1.53, -25.78), Vector3(3.6, 1.46, 0.13), BEAM)
	for i in range(7):
		box(Vector3(-1.39 + i * 0.46, FLOOR + 1.55 + sin(i * 1.5) * 0.27, -25.68),
				Vector3(0.29, 0.43, 0.026), Color("#d4c39f")).rotation.z = cos(i) * 0.13
	table(Vector3(0, FLOOR, -24.42), 0.54, 0.50, 0.44)
	_add_npc(Vector3(0.27, FLOOR, -23.24), 0.59)
	crate(Vector3(3.9, FLOOR, -24.91), Vector3(1.25, 1.8, 0.72))
	table(Vector3(-3.3, FLOOR, -19.7), 1.69, 0.86, 0.43)


func _quarters() -> void:
	for x in [-3.6, 3.6]:
		for z in [-18.1, -22.6]:
			var bed := Vector3(x, FLOOR, z)
			for height in [0.38, 1.58]:
				box(bed + Vector3.UP * height, Vector3(1.05, 0.18, 2.16), WOOD, true)
				box(bed + Vector3.UP * (height + 0.16), Vector3(0.94, 0.15, 2.02), Color("#948977"))
				box(bed + Vector3(0, height + 0.245, 0.29), Vector3(0.87, 0.08, 1.23), CLOTH)
				box(bed + Vector3(0, height + 0.25, -0.73), Vector3(0.69, 0.12, 0.39), Color("#beb6a0"))
			for dx in [-0.5, 0.5]:
				for dz in [-1.04, 1.04]:
					cylinder(bed + Vector3(dx, 0.94, dz), 0.063, 1.88, BEAM)
	table(Vector3(-1.67, FLOOR, -20.97), 1.42, 0.85)
	cylinder(Vector3(-1.33, FLOOR + 1.0, -20.8), 0.074, 0.14, METAL)
	box(Vector3(-1.93, FLOOR + 0.95, -21.02), Vector3(0.27, 0.055, 0.18), Color("#845e45"))
	cylinder(Vector3(3.84, FLOOR + 0.56, -25.0), 0.36, 0.93, METAL)
	cylinder(Vector3(3.84, FLOOR + 1.93, -25.0), 0.108, 1.92, METAL)
	crate(Vector3(-3.91, FLOOR, -25.15), Vector3(1.12, 1.7, 0.56))
	_add_npc(Vector3(2.19, FLOOR, -20.4), 0.66, 0.55)


func _storage() -> void:
	for side in [-1, 1]:
		for z in [-18.7, -22.3, -24.55]:
			var shelf := Vector3(side * 3.83, FLOOR, z)
			for y in [0.24, 0.98, 1.72]:
				table(shelf, 1.52, 1.32, y)
				crate(shelf + Vector3(0.17, y + 0.045, -0.09), Vector3(0.71, 0.36, 0.73))
	table(Vector3(0, FLOOR, -24.51), 2.25, 0.84)
	cylinder(Vector3(-0.51, FLOOR + 0.98, -24.45), 0.048, 0.53, METAL).rotation.z = PI / 2.0
	crate(Vector3(0.64, FLOOR + 0.93, -24.52), Vector3(0.52, 0.29, 0.52))


func _add_npc(at: Vector3, torso_gray: float, motion := 0.15) -> void:
	var person := NPC.instantiate()
	person.position = at
	person.torso_gray = torso_gray
	person.activity = motion
	add_child(person)









