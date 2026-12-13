extends "res://pumping_station/hazard_session.gd"

const AscentHud = preload("res://old_pumping_station/ascent_hud.gd")
@onready var level = get_parent().get_parent()
var config: Dictionary
var stages: Array
var paths: Array[Dictionary] = []
var stage := 0
var ready_to_play := false
var outside := 0.0
var last_inside: Vector3
var retries := 0
var debug_mode := false
var immune := false
var debug_layer: Node3D
var saved_stage := 0
var session_time := 0.0

func _ready() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://old_pumping_station/ascent.json"))
	stages = config.stages
	player = level.get_node("Player")
	camera = level.get_node("Camera")
	player.enabled = false
	route_verification_required = false
	show_automatic_target_markers = false
	rope_root = Node3D.new()
	rope_root.name = "FlagLinks"
	add_child(rope_root)
	collision_probe = CapsuleShape3D.new()
	collision_probe.radius = 0.32
	collision_probe.height = 1.8
	build_probe_outline()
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
	spawn_position = anchor("MARKER_PLAYER_SPAWN")
	for i in stages.size():
		var part: Dictionary = stages[i]
		part.goal = anchor(part.end) if part.end is String else surface(part.end)
		for route in part.paths:
			add_path(i,route)
		var count := clampi(ceili(part.signals.size()*config.density),int(part.red),part.signals.size())
		for point in part.signals.slice(0,count):
			var pos := surface(point)
			if i==0:
				add_target(pos,"metal")
			else:
				add_hazard(pos)
			targets.back().stage = i
	for branch in config.branches:
		add_path(int(branch.unlock),branch.points)
	objective_position = stages[0].goal
	last_inside = spawn_position
	checkpoint = snapshot()
	ready_to_play = true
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
	return ready_to_play and super.active()

func _physics_process(delta: float) -> void:
	if not ready_to_play:return
	if active():session_time += delta
	super._physics_process(delta)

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
	origin += ray * ((player.position.y+4.0-origin.y)/ray.y)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+ray*20.0,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():return hit.position
	return origin-ray*(4.0/ray.y)

func aim_at(world_pos: Vector3) -> void:
	# Shorten a long cursor ray on steeper steps instead of losing the tool.
	super.aim_at(world_pos)
	if not probe_valid:
		var flat := world_pos-player.position
		flat.y=0
		super.aim_at(player.position+flat.limit_length(1.38))
	if probe_valid:
		var hit := ground_at(probe_pos,0.28)
		if not hit.is_empty() and hit.normal.y>0.55:
			var right := Vector3.RIGHT.slide(hit.normal).normalized()
			probe_outline.basis = Basis(right,hit.normal,right.cross(hit.normal))
			probe_outline.position.y+=0.045

func on_hazard_entered(body: Node3D,target: Dictionary) -> void:
	if not immune:super.on_hazard_entered(body,target)

func trigger_danger() -> void:
	super.trigger_danger()
	wake_delay = config.retry_delay

func marked(target: Dictionary) -> bool:
	if not target.found:return false
	for flag in markers:
		if flag.kind=="danger" and flag.pos.distance_to(target.pos)<=config.red_radius:return true
	return false

func progress() -> Vector2i:
	var count := Vector2i.ZERO
	for target in targets:
		if target.stage==stage and marked(target):count.x+=1
	for i in markers.size():
		var flag := markers[i]
		if flag.kind!="route" or flag.pos.distance_to(objective_position)>config.white_radius:continue
		if stage==0 and not links.any(func(edge):return edge.a==i or edge.b==i):continue
		count.y+=1
	return count

func needs() -> Vector2i:
	return (Vector2i(stages[stage].red,stages[stage].white)-progress()).max(Vector2i.ZERO)

func distance_to_route(p: Vector3) -> float:
	p.y=0
	var best := INF
	for path in paths:
		if path.unlock>stage:continue
		var line: PackedVector3Array = path.line
		for j in range(1,line.size()):
			best=minf(best,p.distance_to(Geometry3D.get_closest_point_to_segment(p,line[j-1],line[j])))
	return best

func update_report(delta: float) -> void:
	if debug_mode and immune:return
	if distance_to_route(player.position)>config.width:
		outside+=delta
		if outside>=config.warning_seconds:
			player.position=last_inside
			player.velocity=Vector3.ZERO
			level.follow(true)
			outside=0
			notify("Возврат к границе участка. Схема — M.",2.5)
		return
	outside=0
	if player.is_on_floor():last_inside=player.position
	if player.position.distance_to(objective_position)>config.arrival or needs()!=Vector2i.ZERO:return
	if stage+1==stages.size():
		completed=true
		player.enabled=false
		player.velocity=Vector3.ZERO
		audio.stop()
		return
	spawn_position=objective_position+Vector3.UP*0.06
	stage+=1
	saved_stage=stage
	objective_position=stages[stage].goal
	checkpoint=snapshot()
	notify("Контрольная точка сохранена. Дальше — "+str(stages[stage].name).to_lower()+".",3)

func wake_from_nightmare() -> void:
	stage=saved_stage
	objective_position=stages[stage].goal
	super.wake_from_nightmare()
	last_inside=spawn_position
	outside=0
	tool=1
	last_marker="danger"
	signal_strength=0
	retries+=1
	notify("Возврат к контрольной точке. Разметка восстановлена.",3)

func new_mission() -> void:
	get_tree().reload_current_scene()

func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play:return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key=event.physical_keycode
		if OS.is_debug_build() and debug_input(key):return
		if completed and key==KEY_ENTER:
			new_mission()
			return
		if key in [KEY_Q,KEY_C,KEY_E]:return
		if key==KEY_F and not probe_valid:return
	super._unhandled_input(event)

func update_detection(delta: float) -> void:
	var was_found: bool = targets[0].found
	super.update_detection(delta)
	if stage==0 and not was_found and targets[0].found:
		notify("Учебный сигнал найден. Выберите 3 и щёлкните по золотому кольцу.",4)

func place_marker_at(pos: Vector3, kind: String, enforce_reach := true, rebuild := true) -> bool:
	if enforce_reach and not probe_valid:return false
	var placed := super.place_marker_at(pos,kind,enforce_reach,rebuild)
	if placed and enforce_reach:
		if kind=="danger":
			if needs().x>0:notify("Флаг установлен. Для зачёта нужен сигнал этого участка в золотом кольце.",3)
			else:notify("Сигнал отмечен. Красный флаг не отключает опасность.",2)
		elif stage==0 and marker_count("route")>=2 and links.is_empty():
			notify("Нет троса. Между флагами нужен свободный проход длиной до 8 м.",3)
		elif pos.distance_to(objective_position)>config.white_radius:
			notify("Белый флаг установлен. Следующий поставьте ближе к цели.",2)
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

