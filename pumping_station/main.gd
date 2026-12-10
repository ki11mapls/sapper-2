extends "res://blockout3d/main.gd"

var review_camera: Camera3D
@onready var main_building: Node3D = $Level/PumpingStation/MainBuilding
@onready var roof: Node3D = main_building.get_node("RoofAssembly")
@onready var building_size: Vector3 = main_building.get_node("Foundation").mesh.size

func _init() -> void:
	save_path = "user://quiet_land_pumping_station_v1.json"
	route_verification_required = false

func _ready() -> void:
	spawn_position = $Level/Gameplay/Spawn.position
	objective_position = $Level/Gameplay/Objective.position
	super._ready()
	briefing = false
	DisplayServer.window_set_title("Тихая земля — Насосная станция")
	hud.map_bounds = Rect2(-90,-80,180,160)
	for road in $Level/Roads.get_children():
		var line: PackedVector3Array = road.get_node("Centerline").curve.get_baked_points()
		hud.map_paths.append(line)
	for p in preload("res://pumping_station/layout.gd").SHORE:
		hud.map_water.append(Vector3(clampf(p.x,-90,90),0,clampf(p.y,-80,80)))
	hud.map_water.append_array(PackedVector3Array([Vector3(90,0,80),Vector3(90,0,-80)]))
	print("PUMPING_STATION_READY: 180 x 160 m")

func build_targets() -> void:
	for anchor in $Level/Gameplay/TrainingSignals.get_children():
		add_target(anchor.position,"metal")
	for anchor in $Level/Gameplay/AbstractHazards.get_children():
		add_target(anchor.position,"hazard")

func build_stations() -> void:
	var rest := spawn_position+Vector3(-3.2,0,1.9)
	cube(self,rest+Vector3.UP*0.25,Vector3(1.7,0.5,0.85),0.38)
	add_sign("ОПОРНЫЙ ПУНКТ",rest+Vector3.UP*1.85)

func submit_report() -> bool:
	if not at_radio(): return false
	completed = true
	player.enabled = false
	player.velocity = Vector3.ZERO
	save_checkpoint(false)
	return true

func load_at_start() -> void:
	await get_tree().physics_frame
	load_checkpoint()
	briefing = false

func active() -> bool:
	return review_camera == null and super.active()

func _process(delta: float) -> void:
	super._process(delta)
	update_roof_visibility()

func update_roof_visibility() -> void:
	var local := main_building.to_local(player.global_position)
	var inside := absf(local.x)<building_size.x*0.5-0.18 and absf(local.z)<building_size.z*0.5-0.18 and local.y<4.7
	roof.visible = review_camera != null or not inside

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F7:
				show_review($Level/ReviewCameras/Plan)
				return
			KEY_F8:
				show_review($Level/ReviewCameras/Overview)
				return
			KEY_F9:
				show_review(null)
				return
	if review_camera == null: super._unhandled_input(event)

func show_review(view: Camera3D) -> void:
	review_camera = view
	hud.visible = view == null
	if view == null: camera.make_current()
	else: view.make_current()
