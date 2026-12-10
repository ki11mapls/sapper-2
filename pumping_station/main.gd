extends "res://blockout3d/main.gd"

const Layout = preload("res://pumping_station/layout.gd")
const HazardArea = preload("res://pumping_station/hazard_area.tscn")
const Corridor = preload("res://pumping_station/corridor_profile.gd")
enum Density { ORIGINAL, DENSE, STRESS_TEST, NARROW_PASSAGES }
const PROFILE_NAMES := ["Original", "Dense", "Stress Test", "Narrow Passages"]
const LEGACY_SAVE := "user://quiet_land_pumping_station_v1.json"

@export_group("Hazard scenario")
@export var density_profile := Density.STRESS_TEST
@export var scenario_seed := 472031
@export_range(100, 200) var corridor_hazard_count := 150

var review_camera: Camera3D
var hazards_ready := false
var mines_visible := false
var debug_stats: Label
var debug_banner: Label
var debug_refresh := 0.0
@onready var main_building: Node3D = $Level/PumpingStation/MainBuilding
@onready var roof: Node3D = main_building.get_node("RoofAssembly")
@onready var building_size: Vector3 = main_building.get_node("Foundation").mesh.size

func _init() -> void:
	save_path = LEGACY_SAVE
	route_verification_required = false
	show_automatic_target_markers = false

func _ready() -> void:
	spawn_position = $Level/Gameplay/Spawn.position
	objective_position = $Level/Gameplay/Objective.position
	if density_profile == Density.NARROW_PASSAGES and save_path == LEGACY_SAVE:
		save_path = "user://quiet_land_pumping_station_corridor_v1.json"
	super._ready()
	briefing = false
	DisplayServer.window_set_title("Тихая земля — Насосная станция")
	hud.map_bounds = Rect2(-90,-80,180,160)
	for road in $Level/Roads.get_children():
		var line: PackedVector3Array = road.get_node("Centerline").curve.get_baked_points()
		hud.map_paths.append(line)
	for p in Layout.SHORE:
		hud.map_water.append(Vector3(clampf(p.x,-90,90),0,clampf(p.y,-80,80)))
	hud.map_water.append_array(PackedVector3Array([Vector3(90,0,80),Vector3(90,0,-80)]))
	if OS.is_debug_build(): setup_debug()
	print("PUMPING_STATION_READY: 180 x 160 m")

func build_targets() -> void:
	for anchor in $Level/Gameplay/TrainingSignals.get_children():
		add_target(anchor.position,"metal")

func populate_hazards() -> void:
	var positions: Array[Vector3] = []
	for anchor in $Level/Gameplay/AbstractHazards.get_children():
		var position_on_ground := hazard_ground(Vector2(anchor.position.x,anchor.position.z))
		if position_on_ground.is_finite(): positions.append(position_on_ground)
		else: push_error("Invalid authored hazard position: %s" % anchor.name)

	var count: int = $Level/Gameplay/AbstractHazards.get_child_count() * (1 << density_profile)
	var rng := RandomNumberGenerator.new()
	rng.seed = scenario_seed
	if density_profile == Density.NARROW_PASSAGES:
		count = corridor_hazard_count
		populate_corridor(positions,count,rng)
	else:
		populate_open_ground(positions,count,rng)
	if positions.size() != count:
		push_error("Hazard profile %s: populated %d of %d" % [PROFILE_NAMES[density_profile],positions.size(),count])
	for pos in positions: add_hazard(pos)

func populate_open_ground(positions: Array[Vector3], count: int, rng: RandomNumberGenerator) -> void:
	var plan := Layout.new()
	for attempt in 1500:
		if positions.size() >= count: break
		var point := Vector2(rng.randf_range(-74,76),rng.randf_range(-72,59))
		if Layout.YARD.grow(2.0).has_point(point) or plan.road_data(point).x < 2.5: continue
		try_hazard_position(positions,point,2.5)

func populate_corridor(positions: Array[Vector3], count: int, rng: RandomNumberGenerator) -> void:
	var edges := Corridor.edge_candidates(rng)
	# Interleave the whole approach at low counts rather than filling from one end.
	var edge_limit := mini(edges.size(),roundi(count*0.68))
	for i in edge_limit:
		var point := edges[floori(float(i)*edges.size()/edge_limit)]
		if Corridor.distance_to_path(point) >= Corridor.CLEARANCE:
			try_hazard_position(positions,point,0.86)
	for attempt in 2200:
		if positions.size() >= count: return
		# Most remaining signals vary the choices around the approach. A quarter
		# of the samples pressure other open parts of the level.
		var point := Vector2(rng.randf_range(-39,38),rng.randf_range(16,54))
		if attempt % 4 == 0:
			point = Vector2(rng.randf_range(-78,72),rng.randf_range(-68,57))
		if Layout.YARD.has_point(point) or Corridor.distance_to_path(point)<Corridor.CLEARANCE: continue
		if Corridor.distance_to_path(point,Corridor.ENTRY)<1.50: continue
		try_hazard_position(positions,point,1.32)

func try_hazard_position(positions: Array[Vector3], point: Vector2, separation: float) -> void:
	var pos := hazard_ground(point)
	if not pos.is_finite() or pos.distance_squared_to(spawn_position)<64.0: return
	if positions.any(func(other: Vector3) -> bool:
		return other.distance_squared_to(pos) < separation*separation): return
	positions.append(pos)

func hazard_ground(point: Vector2) -> Vector3:
	var hit := ground_at(Vector3(point.x,1.0,point.y),4.0)
	if hit.is_empty() or hit.collider != $Level/Terrain/Ground/Collision: return Vector3.INF
	var pos: Vector3 = hit.position
	if pos.y <= Layout.WATER or hit.normal.y < 0.9: return Vector3.INF
	var overlap := PhysicsShapeQueryParameters3D.new()
	overlap.shape = collision_probe
	overlap.collision_mask = 1
	overlap.transform = Transform3D(Basis.IDENTITY,pos+Vector3.UP*0.94)
	if not get_world_3d().direct_space_state.intersect_shape(overlap,1).is_empty(): return Vector3.INF
	return pos

func add_hazard(pos: Vector3) -> void:
	add_target(pos,"hazard")
	var target := targets.back() as Dictionary
	var area := HazardArea.instantiate() as Area3D
	area.position = pos
	target.area = area
	target.spent = false
	area.body_entered.connect(on_hazard_entered.bind(target))
	area.tree_exiting.connect(on_hazard_removed.bind(target))
	add_child(area,true)
	area.show_indicator(mines_visible)
	debug_refresh = 0

func on_hazard_removed(target: Dictionary) -> void:
	target.area = null
	target.spent = true
	debug_refresh = 0.0

func on_hazard_entered(body: Node3D, target: Dictionary) -> void:
	if body != player or not active() or target.spent: return
	# The physics server can deliver an old overlap just after a respawn teleport.
	if player.position.distance_squared_to(target.pos) > 1.0: return
	target.spent = true
	target.area.set_deferred("monitoring",false)
	target.area.show_indicator(false)
	debug_refresh = 0
	trigger_danger()

func check_danger() -> void:
	# Reconcile bodies already inside an area when play resumes from pause/map.
	for target in targets:
		var area: Area3D = target.get("area")
		if is_instance_valid(area) and not target.spent and area.overlaps_body(player):
			on_hazard_entered(player,target)
			if failed: return

func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.hazard_seed = scenario_seed
	data.hazard_profile = density_profile
	if density_profile == Density.NARROW_PASSAGES: data.hazard_count = corridor_hazard_count
	return data

func restore(data: Dictionary) -> void:
	var progress := data
	var same_count: bool = density_profile != Density.NARROW_PASSAGES or data.get("hazard_count")==corridor_hazard_count
	if data.get("hazard_seed") != scenario_seed or data.get("hazard_profile") != density_profile or not same_count:
		progress = data.duplicate()
		progress.erase("found")
	super.restore(progress)
	for target in targets:
		var area: Area3D = target.get("area")
		if not is_instance_valid(area): continue
		target.spent = false
		area.set_deferred("monitoring",true)
		area.show_indicator(mines_visible)
	debug_refresh = 0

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
	populate_hazards()
	checkpoint = snapshot()
	load_checkpoint()
	briefing = false
	hazards_ready = true
	if density_profile == Density.NARROW_PASSAGES and not completed:
		notify("На подъезде к насосной опасно. Проверяйте путь головкой детектора и отмечайте проверенные повороты белыми флажками.",10)

func active() -> bool:
	return hazards_ready and review_camera == null and super.active()

func _process(delta: float) -> void:
	super._process(delta)
	update_roof_visibility()
	if is_instance_valid(debug_stats) and debug_stats.visible:
		debug_refresh -= delta
		if debug_refresh <= 0.0: refresh_debug()

func update_roof_visibility() -> void:
	var local := main_building.to_local(player.global_position)
	var inside := absf(local.x)<building_size.x*0.5-0.18 and absf(local.z)<building_size.z*0.5-0.18 and local.y<4.7
	roof.visible = review_camera != null or not inside

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F6:
				if OS.is_debug_build(): toggle_mine_indicators()
				return
			KEY_F7:
				show_review($Level/ReviewCameras/Plan)
				return
			KEY_F8:
				show_review($Level/ReviewCameras/Overview)
				return
			KEY_F9:
				show_review(null)
				return
			KEY_F10:
				if OS.is_debug_build():
					debug_stats.visible = not debug_stats.visible
					debug_refresh = 0.0
				return
	if review_camera == null: super._unhandled_input(event)

func show_review(view: Camera3D) -> void:
	review_camera = view
	hud.visible = view == null
	if view == null: camera.make_current()
	else: view.make_current()

func setup_debug() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	var panel := VBoxContainer.new()
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.position.y = 24
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_banner = debug_label(panel)
	debug_banner.text = "DEBUG: MINES VISIBLE"
	debug_banner.modulate = Color("#ff6363")
	debug_stats = debug_label(panel)

func debug_label(panel: Control) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_constant_override("outline_size",7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.hide()
	panel.add_child(label)
	return label

func toggle_mine_indicators() -> void:
	if not is_instance_valid(debug_banner): return
	mines_visible = not mines_visible
	debug_banner.visible = mines_visible
	for target in targets:
		var area: Area3D = target.get("area")
		if is_instance_valid(area): area.show_indicator(mines_visible and not target.spent)
	debug_refresh = 0.0

func hazard_counts() -> Vector4i:
	var counts := Vector4i.ZERO # total, active, found, spent
	for target in targets:
		var area: Area3D = target.get("area")
		if not is_instance_valid(area) or area.is_queued_for_deletion(): continue
		counts.x += 1
		if target.spent: counts.w += 1
		else: counts.y += 1
		if target.found: counts.z += 1
	return counts

func refresh_debug() -> void:
	var counts := hazard_counts()
	debug_stats.text = "%.2f m  /  %s  /  %d FPS\nMines  %d total  ·  %d active  ·  %d found  ·  %d spent\nF6  %s  /  F10  Hide stats" % [
		camera.size,PROFILE_NAMES[density_profile],Engine.get_frames_per_second(),
		counts.x,counts.y,counts.z,counts.w,"ON" if mines_visible else "OFF"]
	debug_refresh = 0.2
