extends "res://station_sapper/core/hazard_session.gd"

const AscentHud = preload("res://station_sapper/free_hud.gd")
@onready var level = get_parent().get_parent()
@onready var cat = $CatTool
var config: Dictionary
var stages: Array
var paths: Array[Dictionary] = []
var stage := 0
var ready_to_play := false
var retries := 0
var debug_mode := false
var immune := false
var debug_layer: Node3D
var saved_stage := 0
var session_time := 0.0
var dialogue
var detector_panel := false
var view_menu
@onready var kit = $AudioKit

func _ready() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://station_sapper/free.json"))
	var mode: String = config.intensity
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("intensity="): mode=arg.trim_prefix("intensity=")
	var tuning: Dictionary = config.presets.get(mode,config.presets.balanced)
	stages = config.stages
	player = level.get_node("Player")
	camera = level.get_node("Camera")
	player.enabled = false
	route_verification_required = false
	show_automatic_target_markers = false
	notify_on_detection = false
	rope_root = Node3D.new()
	rope_root.name = "FlagLinks"
	add_child(rope_root)
	collision_probe = CapsuleShape3D.new()
	collision_probe.radius = 0.32
	collision_probe.height = 1.8
	setup_audio()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = AscentHud.new()
	hud.world = self
	layer.add_child(hud)
	hud.map_bounds = Rect2(0,-140,200,140)
	if OS.is_debug_build():
		setup_debug()
	await get_tree().physics_frame
	cat.setup()
	spawn_position = anchor("MARKER_PLAYER_SPAWN")
	for i in stages.size():
		var part: Dictionary = stages[i]
		part.goal = anchor(part.end) if part.end is String else surface(part.end)
		for route in part.paths:
			add_path(i,route)
		var count := clampi(ceili(part.signals.size()*float(tuning.signals)*float(part.get("pace",1.0))),int(part.red),part.signals.size())
		for point in part.signals.slice(0,count):
			var pos := surface(point)
			if i==0:
				add_target(pos,"metal")
			else:
				add_hazard(pos)
			targets.back().stage = i
	cat.finds.build_passages(config.passages,tuning.visible)
	print("Intensity ",mode," visible ",cat.finds.objects.size())
	for branch in config.branches:
		add_path(int(branch.unlock),branch.points)
	objective_position = stages.back().goal
	briefing=false
	tool=4
	checkpoint = snapshot()
	ready_to_play = true
	dialogue = preload("dialogue/station.gd").new()
	add_child(dialogue)
	view_menu = preload("view_menu.gd").new()
	view_menu.game = self
	hud.add_child(view_menu)
	kit.bind_session()
	dialogue.request("van")
	print("ASCENT_READY ",targets.size()," signals / ",stages.size()," stages")

func anchor(key: String) -> Vector3:
	return level.markers.get_node(key).global_position

func surface(point: Array) -> Vector3:
	var start := Vector3(point[0],60,-point[1])
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*70,1))
	assert(not hit.is_empty(),str(point))
	return hit.position

func add_path(unlock: int, points: Array) -> void:
	var line := PackedVector3Array()
	for p in points: line.append(Vector3(p[0],0,-p[1]))
	paths.append({"unlock":unlock,"line":line})
	if unlock==0: hud.map_paths.append(line)

func active() -> bool:
	return ready_to_play and super.active() and not (dialogue and dialogue.locked()) and not editing_view()

func editing_view() -> bool:
	return view_menu != null and view_menu.visible

func _physics_process(delta: float) -> void:
	if not ready_to_play:return
	if active() or (dialogue and dialogue.current.get("mode")=="talk"):session_time += delta
	super._physics_process(delta)
	if active() or failed:cat.finds.advance(delta)
	cat.tick(delta,get_viewport().get_mouse_position())
	if cat.phase!=cat.Phase.READY:player.working=true

func update_camera(_delta: float,snap := false) -> void:
	if snap: level.follow(true)

func at_base() -> bool:
	return false

func at_radio() -> bool:
	return false

# Avoid the high outer boundary between the orthographic camera and the start.
func cursor_ground(screen_pos := Vector2.INF) -> Vector3:
	var mouse := get_viewport().get_mouse_position() if screen_pos==Vector2.INF else screen_pos
	var ray := camera.project_ray_normal(mouse)
	var origin := camera.project_ray_origin(mouse)
	if camera.projection==Camera3D.PROJECTION_PERSPECTIVE:
		# The top of a wide perspective view can extend above the horizon.
		var reach := minf(40.0, maxf(0.0,origin.y-player.position.y)/maxf(.001,-ray.y))
		var end := origin+ray*maxf(20.0,reach+5.0)
		var surface_hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,end,1))
		if not surface_hit.is_empty():return surface_hit.position
		var fallback := origin+ray*reach
		fallback.y=player.position.y
		return fallback
	origin += ray * ((player.position.y+4.0-origin.y)/ray.y)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+ray*20.0,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():return hit.position
	return origin-ray*(4.0/ray.y)

var sweep_time := 0.0
var sweep_angle := 0.0
var sweep_distance := 1.45

func aim_at(world_pos: Vector3) -> void:
	if scan_on:
		var ray := (world_pos-player.position).slide(Vector3.UP)
		var radius := clampf(ray.length(),player.NEAR_REACH,player.FAR_REACH)
		if ray.length() < .1: ray = player.probe_direction
		# The coil and the game sample use the same point on the cursor arc.
		var yaw := atan2(-ray.x,-ray.z)
		# Limit sudden reversals while keeping small cursor motions precise.
		var step := get_physics_process_delta_time()
		sweep_time += step
		if not player.deployed:
			sweep_angle = yaw
			sweep_distance = radius
		sweep_distance = move_toward(sweep_distance,radius,step*1.65)
		sweep_angle = rotate_toward(sweep_angle,yaw,step*5.2)
		var sway := .085*sin(sweep_time*2.35+.19*sin(sweep_time*1.1))
		world_pos = player.position + Vector3.FORWARD.rotated(Vector3.UP,sweep_angle+sway)*sweep_distance
	super.aim_at(world_pos)
	if not scan_on and not probe_valid:
		super.aim_at(player.position + (world_pos-player.position).slide(Vector3.UP).limit_length(1.38))

func check_danger() -> void:
	super.check_danger()
	if failed or immune or not active():return
	for t in cat.finds.objects:
		if t.open or not t.mount.overlaps_body(player):continue
		if player.position.distance_squared_to(t.pos)>1.0:continue
		cat.finds.show_result(t,true)
		cat.finds.burst(t.pos,true)
		trigger_danger()
		return

func on_hazard_entered(body: Node3D,target: Dictionary) -> void:
	if not immune:super.on_hazard_entered(body,target)

func play_impact() -> void:
	kit.emit_at("blast", player.global_position)

func trigger_danger() -> void:
	cat.reset()
	super.trigger_danger()
	wake_delay = config.retry_delay

func marked(target: Dictionary) -> bool:
	if not target.found:return false
	for flag in markers:
		if flag.kind=="danger" and flag.pos.distance_to(target.pos)<=config.red_radius:return true
	return false

func update_report(_delta: float) -> void:
	if cat.phase!=cat.Phase.READY or (debug_mode and immune):return
	if dialogue: dialogue.reach_yard()
	# Optional checkpoints never gate later ones or move the player.
	for i in range(stages.size()-2,stage-1,-1):
		if player.position.distance_to(stages[i].goal)>config.arrival:continue
		spawn_position=stages[i].goal+Vector3.UP*.06
		stage=i+1
		saved_stage=stage
		checkpoint=snapshot()
		notify("Прогресс сохранён",1.3)
		break

func wake_from_nightmare() -> void:
	stage=saved_stage
	super.wake_from_nightmare()
	tool=4
	last_marker="danger"
	signal_strength=0
	retries+=1
	notify("Возврат к контрольной точке. Разметка восстановлена.",3)

func new_mission() -> void:
	get_tree().reload_current_scene()

func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play:return
	if completed and event is InputEventKey and event.pressed and event.physical_keycode==KEY_ENTER:
		new_mission()
		return
	if dialogue and dialogue.locked():return
	if active() and tool==4 and event is InputEventMouseButton:
		cat.input_event(event)
		if cat.phase!=cat.Phase.READY:dialogue.seen_tools[KEY_4]=true
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key=event.physical_keycode
		if active() and key in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_M,KEY_TAB]:
			dialogue.seen_tools[KEY_M if key==KEY_TAB else key]=true
		if active() and key==KEY_H:
			detector_panel=not detector_panel
			return
		if OS.is_debug_build() and debug_input(key):
			cat.reset()
			return
		if active() and key==KEY_4:
			tool=4
			return
		if tool==4:
			if key in [KEY_1,KEY_2,KEY_3,KEY_M,KEY_TAB,KEY_ESCAPE,KEY_SPACE]:
				cat.reset()
			if key==KEY_F or (key==KEY_X and cat.phase!=cat.Phase.READY):return
		if key in [KEY_Q,KEY_C,KEY_E]:return
		if key==KEY_F and not probe_valid:return
	super._unhandled_input(event)

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_to_play:cat.reset()

func snapshot() -> Dictionary:
	var data:=super.snapshot()
	if dialogue:data.narrative=dialogue.remember()
	data.open_passages=cat.finds.open_ids()
	return data

func restore(data: Dictionary) -> void:
	cat.reset()
	cat.finds.clear_effects()
	super.restore(data)
	cat.finds.restore_passages(data.get("open_passages",[]))
	if dialogue:dialogue.rollback(data.get("narrative",{}))

func place_marker_at(pos: Vector3, kind: String, enforce_reach := true, rebuild := true) -> bool:
	if enforce_reach and not probe_valid:return false
	var placed := super.place_marker_at(pos,kind,enforce_reach,rebuild)
	if placed and enforce_reach:
		player.pose.place(markers.back().node)
		kit.emit_at("flag", markers.back().pos)
	return placed

func debug_input(key: Key) -> bool:
	if not OS.is_debug_build():return false
	if key==KEY_F10:
		debug_mode=not debug_mode
		if debug_mode:
			debug_layer=Node3D.new()
			add_child(debug_layer)
			for m in level.markers.get_children():
				var tag:=Label3D.new()
				tag.text=m.name
				tag.position=m.position+Vector3.UP*2
				tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
				tag.no_depth_test=true
				tag.font_size=32
				debug_layer.add_child(tag)
		else:
			immune=false
			debug_layer.queue_free()
			get_tree().debug_collisions_hint=false
		toggle_mine_indicators()
		debug_banner.hide()
		return true
	if not debug_mode:return false
	match key:
		KEY_F1:immune=not immune
		KEY_F2:toggle_shapes()
		KEY_F3:wake_from_nightmare()
		KEY_F4:new_mission()

		_:
			var ids=["MARKER_PLAYER_SPAWN","MARKER_TUTORIAL","MARKER_INTERACTION_A","MARKER_OPTIONAL_INTERACTION","MARKER_INTERACTION_B","MAIN_DANGER_ASCENT","MARKER_STATION_APPROACH","MARKER_NPC_OPERATOR","MARKER_PUMP_HALL"]
			if key<KEY_1 or key>KEY_9 or not Input.is_key_pressed(KEY_CTRL):return false
			if failed:wake_from_nightmare()
			immune=true
			briefing=false
			paused=false
			map_open=false
			player.position=anchor(ids[key-KEY_1])+Vector3.UP*.1
			player.velocity=Vector3.ZERO
			level.follow(true)
	return true

# SceneTree's hint alone does not refresh already-instantiated shapes.
func toggle_shapes() -> void:
	if not OS.is_debug_build() or not debug_mode:return
	var wire := debug_layer.get_node_or_null("CollisionWire")
	get_tree().debug_collisions_hint = wire==null
	if wire:
		debug_layer.remove_child(wire)
		wire.queue_free()
		return
	wire=Node3D.new()
	wire.name="CollisionWire"
	debug_layer.add_child(wire)
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color(0.08,0.84,0.96,0.46)
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	for source: CollisionShape3D in level.find_children("*","CollisionShape3D",true,false):
		if source.disabled or source.shape==null:continue
		if source.shape is BoxShape3D and source.shape.size.y>=80:continue
		var lines:=MeshInstance3D.new()
		lines.mesh=source.shape.get_debug_mesh()
		lines.material_override=ink
		lines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wire.add_child(lines)
		lines.global_transform=source.global_transform
		if source.get_parent()==player:
			var sync:=RemoteTransform3D.new()
			source.add_child(sync)
			sync.remote_path=sync.get_path_to(lines)
			lines.tree_exiting.connect(sync.queue_free)
