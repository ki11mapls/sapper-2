@tool
extends "res://hub/details.gd"

const NPC = preload("res://hub/npc.tscn")
const FLOOR := -1.6

var stations: Array[Vector3] = []
@onready var vehicles: Array[Node3D] = [$PatriotStory, $Uaz3151Side, $VanTraining]
var return_point: Vector3
var cover: MeshInstance3D


func _ready() -> void:
	ramp(Vector3.ZERO, 16, 6, -FLOOR, Color("#6d6350"))
	box(Vector3(0, FLOOR - 0.14, -11), Vector3(16, 0.28, 10), Color("#6d6350"), true)
	for side in [-1, 1]:
		box(Vector3(side * 8.0, -0.37, -11), Vector3(0.35, 2.6, 10.0), BEAM, true)
		for z in range(-16, -5, 2):
			cylinder(Vector3(side * 7.82, 0.44, z), 0.16, 4.18, WOOD)
		for row in range(8):
			box(Vector3(side * 7.78, FLOOR + 0.15 + row * 0.286, -11),
					Vector3(0.085, 0.265, 10), WOOD.lightened(row * 0.025))
	box(Vector3(0, -0.38, -16.0), Vector3(16.0, 2.6, 0.38), BEAM, true)
	for z in [-6.4, -10.8, -15.5]:
		if z < -7.0:
			cylinder(Vector3(0, 2.5, z), 0.15, 16.3, WOOD).rotation.z = PI / 2.0
		for x in [-5.0, 0.0, 5.0]:
			lamp(Vector3(x, 2.34, z), 6.6, 0.49)
	cover = canopy(Vector3(0, 2.59, -10.95), 16.4, 9.8)
	signpost(Vector3(-9.0, 1.55, 0.24), "Автопарк")
	for van in vehicles:
		var x := van.position.x
		stations.append(van.to_global(Vector3(0, 0, -3.1)))
		for side in [-1, 1]:
			box(Vector3(x + side * 0.79, FLOOR + 0.007, -9.29), Vector3(0.22, 0.012, 5.7), Color("#392f25"))
	return_point = to_global(Vector3(0, FLOOR + 0.08, -6.9))
	table(Vector3(-6.48, FLOOR, -14.67), 1.5, 0.72)
	cylinder(Vector3(-6.57, FLOOR + 0.97, -14.61), 0.037, 0.64, METAL).rotation.z = PI / 2.0
	crate(Vector3(6.6, FLOOR, -14.72), Vector3(1.18, 0.73, 1.07))
	var tire := TorusMesh.new()
	tire.inner_radius = 0.23
	tire.outer_radius = 0.47
	for i in range(3):
		prop(tire, Vector3(7.0, FLOOR + 0.13 + i * 0.21, -12.64), Color("#292a25"))
	var mechanic := NPC.instantiate()
	mechanic.position = Vector3(-6.9, FLOOR, -13.49)
	mechanic.rotation.y = PI
	mechanic.torso_gray = 0.57
	mechanic.activity = 0.86
	add_child(mechanic)



func show_cutaway(enabled: bool) -> void:
	cover.visible = not enabled








