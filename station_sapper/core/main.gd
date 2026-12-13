extends Node3D

const Player = preload("res://station_sapper/core/player.gd")
const Hud = preload("res://station_sapper/core/hud.gd")
const SPAWN := Vector3(0, 0.1, 69)
const DESTINATION := Vector3(0, 0, -73)
const LINK_RANGE := 8.0
const PROBE_REACH := 2.8
const SIGNAL_RADIUS := 1.65
const SURVEY_RADIUS := 0.85
const ROUTE_MARGIN := 1.25
const SAVE_VERSION := 2

@export_group("Camera zoom")
@export_range(1.0, 100.0, 0.01) var default_camera_size := 34.0
@export_range(1.0, 100.0, 0.01) var min_camera_size := 22.0
@export_range(1.0, 100.0, 0.01) var max_camera_size := 52.0
@export_range(0.1, 25.0, 0.1) var zoom_step := 3.0
@export_range(0.1, 40.0, 0.1) var zoom_response := 7.0

var player: CharacterBody3D
var camera: Camera3D
var hud: Control
var sectors: Array[Dictionary] = []
var footprints: Array[Dictionary] = []
var targets: Array[Dictionary] = []
var markers: Array[Dictionary] = []
var links: Array[Dictionary] = []
var surveyed: Dictionary = {}
var rope_root: Node3D
var probe_outline: Node3D
var mats: Dictionary = {}
var focus := Vector3.ZERO
var camera_angle := 45.0
var target_angle := 45.0
var zoom := 34.0
var target_zoom := 34.0
var tool := 1
var last_marker := "danger"
var scan_on := false
var probe_valid := false
var probe_pos := Vector3.ZERO
var pointer_pos := Vector3.ZERO
var signal_strength := 0.0
var elapsed := 0.0
var paused := false
var failed := false
var completed := false
var briefing := true
var map_open := false
var current_sector := -1
var report_progress := 0.0
var report_result := ""
var route_connected := false
var flash := 0.0
var wake_delay := 0.0
var message := ""
var message_time := 0.0
var beep_timer := 0.0
var audio: AudioStreamPlayer
var impact_audio: AudioStreamPlayer
var checkpoint: Dictionary = {}
var save_path := "user://quiet_ground_blockout_v2.json"
var spawn_position := SPAWN
var objective_position := DESTINATION
var route_verification_required := true
var show_automatic_target_markers := true
var collision_probe: CapsuleShape3D

func _ready() -> void:
	DisplayServer.window_set_title("Тихая земля — обследование прохода / 3D-блокаут")
	get_window().content_scale_size = Vector2i(1440, 900)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().min_size = Vector2i(1024, 640)
	var level := get_node("Level")
	sectors.assign(level.get_meta("sectors"))
	footprints.assign(level.get_meta("footprints"))
	for label in level.find_children("*", "Label3D", true, false):
		if "УЧЕБНЫЙ СИГНАЛ" in label.text: label.text = "НАЧАЛО ПРОХОДА"
		elif "ВХОД / ЭВАКУАЦИЯ" in label.text: label.text = "ОПОРНЫЙ ПУНКТ"
	player = Player.new()
	add_child(player)
	player.position = spawn_position
	camera = get_node("IsometricCamera")
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	target_zoom = clamp_camera_size(default_camera_size)
	player.camera = camera
	collision_probe = CapsuleShape3D.new()
	collision_probe.radius = 0.34
	collision_probe.height = 1.8
	rope_root = Node3D.new()
	add_child(rope_root)
	build_targets()
	build_stations()
	build_probe_outline()
	setup_audio()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Hud.new()
	hud.world = self
	canvas.add_child(hud)
	checkpoint = snapshot()
	load_at_start.call_deferred()
	focus = player.position + Vector3.UP
	update_camera(1, true)
	if route_verification_required:
		print("GDD_BLOCKOUT_READY: 180 x 164 m / manual probe / ambiguous signals / surveyed route / radio verification")

func active() -> bool:
	return not (briefing or paused or map_open or failed or completed)

func material(gray: float) -> StandardMaterial3D:
	if mats.has(gray): return mats[gray]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(gray, gray, gray)
	mat.roughness = 1
	mats[gray] = mat
	return mat

func cube(parent: Node3D, pos: Vector3, size: Vector3, gray: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(gray)
	node.position = pos
	parent.add_child(node)
	return node

func add_sign(text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = 40
	label.pixel_size = 0.013
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 7
	add_child(label)

func build_stations() -> void:
	cube(self, Vector3(5, 0.4, 72), Vector3(2, 0.8, 1.2), 0.62)
	cube(self, Vector3(5, 0.92, 72), Vector3(1.7, 0.25, 0.9), 0.78)
	add_sign("ОТДЫХ / СОХРАНЕНИЕ", Vector3(5, 2, 72))
	cube(self, DESTINATION + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1), 0.57)
	cube(self, DESTINATION + Vector3(0, 1.4, 0), Vector3(1.1, 0.45, 0.6), 0.26)
	cube(self, DESTINATION + Vector3(0.7, 2.4, 0), Vector3(0.06, 2.5, 0.06), 0.78)
	add_sign("ТОЧКА СБОРА / РАДИО", DESTINATION + Vector3(0, 3.8, 0))

func add_target(pos: Vector3, kind: String, response := 1.0) -> void:
	var node: Node3D
	if show_automatic_target_markers:
		node = Node3D.new()
		node.position = pos
		node.visible = false
		add_child(node)
		# Located signals share one marker in the original prototype.
		for i in range(4):
			var size := Vector3(0.75, 0.035, 0.04) if i < 2 else Vector3(0.04, 0.035, 0.75)
			var p := Vector3(0, 0.07, -0.375 if i == 0 else 0.375) if i < 2 else Vector3(-0.375 if i == 2 else 0.375, 0.07, 0)
			cube(node, p, size, 0.73)
	targets.append({"pos": pos, "kind": kind, "response": response, "scan": 0.0, "found": false, "node": node})
	if kind == "visual":
		for i in range(3): cube(self, pos + Vector3(-0.45 + i * 0.38, 0.045, i * 0.12), Vector3(0.28, 0.09, 0.5), 0.28)

func build_targets() -> void:
	var positions := [
		Vector3(0, 0, 59), Vector3(3.5, 0, 46),
		Vector3(-57, 0, 49), Vector3(-34, 0, 33), Vector3(-28, 0, 57), Vector3(-69, 0, 32),
		Vector3(28, 0, 46), Vector3(48, 0, 46), Vector3(65, 0, 65), Vector3(35, 0, 28),
		Vector3(-60, 0, -4), Vector3(-38, 0, -19), Vector3(-24, 0, 4), Vector3(-72, 0, -24),
		Vector3(32, 0, -3), Vector3(63, 0, -23), Vector3(48, 0, -18), Vector3(73, 0, 8),
		Vector3(-57, 1.7, -58), Vector3(-33, 1.7, -67), Vector3(-48, 1.7, -71), Vector3(-23, 0, -55),
		Vector3(57, 0, -64), Vector3(29, 0, -64), Vector3(74, 0, -48), Vector3(18, 0, -75),
		Vector3(-1, 0, -6), Vector3(2, 0, -28), Vector3(-1, 0, -52)
	]
	for pos in positions: add_target(pos, "mine")
	for pos in [Vector3(-3, 0, 63), Vector3(1, 0, 34), Vector3(-4, 0, 24), Vector3(3, 0, 6), Vector3(-3, 0, -18), Vector3(4, 0, -41), Vector3(2, 0, -63), Vector3(-40, 0, 48), Vector3(40, 0, 43), Vector3(-52, 0, -8), Vector3(56, 0, -6), Vector3(19, 0, -47)]:
		add_target(pos, "metal")
	add_target(Vector3(8, 0, -18), "visual", 0)
	add_target(Vector3(4, 0, -62), "visual", 0)

func build_probe_outline() -> void:
	probe_outline = Node3D.new()
	add_child(probe_outline)
	for i in range(4):
		var size := Vector3(1.7, 0.025, 0.035) if i < 2 else Vector3(0.035, 0.025, 1.7)
		var p := Vector3(0, 0.04, -0.85 if i == 0 else 0.85) if i < 2 else Vector3(-0.85 if i == 2 else 0.85, 0.04, 0)
		var edge := cube(probe_outline, p, size, 0.72)
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update_camera(delta: float, snap := false) -> void:
	var weight := 1.0 if snap else 1.0 - exp(-7 * delta)
	focus = focus.lerp(player.global_position + Vector3(0, 0.8, 0), weight)
	camera_angle = lerp(camera_angle, target_angle, weight)
	zoom = lerp(zoom, target_zoom, 1.0 if snap else 1.0 - exp(-zoom_response * delta))
	if absf(zoom - target_zoom) < 0.001: zoom = target_zoom
	var angle := deg_to_rad(camera_angle)
	camera.global_position = focus + Vector3(sin(angle) * 60, 60 / sqrt(2.0), cos(angle) * 60)
	camera.look_at(focus)
	camera.size = zoom

func clamp_camera_size(value: float) -> float:
	return clampf(value, minf(min_camera_size,max_camera_size), maxf(min_camera_size,max_camera_size))

func ground_at(pos: Vector3, rise := 3.0) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * rise, pos - Vector3.UP * 4, 1)
	return get_world_3d().direct_space_state.intersect_ray(query)

func visible_between(a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func cursor_ground(screen_pos := Vector2.INF) -> Vector3:
	var mouse: Vector2 = get_viewport().get_mouse_position() if screen_pos == Vector2.INF else screen_pos
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + direction * 350, 1))
	if not hit.is_empty(): return hit.position
	var plane := Plane(Vector3.UP, player.position.y)
	var intersection: Variant = plane.intersects_ray(origin, direction)
	return player.position + player.facing * 1.8 if intersection == null else intersection

func aim_at(world_pos: Vector3) -> void:
	var offset := world_pos - player.position
	offset.y = 0
	if offset.length() < 0.1: offset = player.facing
	var direction := offset.normalized()
	var reach := clampf(offset.length(), 0.75, PROBE_REACH)
	var candidate := player.position + direction * reach
	var ground := ground_at(candidate, 1.0)
	probe_valid = not ground.is_empty()
	if probe_valid:
		candidate = ground.position
		probe_valid = absf(candidate.y - player.position.y) < 0.65 and visible_between(player.position + Vector3.UP * 0.65, candidate + Vector3.UP * 0.18)
	probe_pos = candidate
	player.set_probe(probe_pos, scan_on and probe_valid)
	probe_outline.visible = scan_on and probe_valid
	probe_outline.position = probe_pos

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode
		if code == KEY_ENTER:
			if failed and wake_delay <= 0: wake_from_nightmare()
			elif briefing: briefing = false
			return
		if code == KEY_R and failed and wake_delay <= 0:
			wake_from_nightmare()
			return
		if code == KEY_ESCAPE:
			if map_open: map_open = false
			elif not (failed or completed or briefing):
				if paused: report_result = ""
				paused = not paused
			return
		if code in [KEY_M, KEY_TAB] and not (failed or completed or briefing or paused):
			map_open = not map_open
			return
		if not active(): return
		match code:
			KEY_1: tool = 1
			KEY_2:
				tool = 2
				last_marker = "route"
			KEY_3:
				tool = 3
				last_marker = "danger"
			KEY_Q: target_angle -= 90
			KEY_C: target_angle += 90
			KEY_F: place_marker_at(probe_pos, last_marker)
			KEY_X: remove_marker_at(probe_pos)
			KEY_E:
				if at_base(): save_checkpoint()
	if event is InputEventMouseButton and event.pressed and active():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: target_zoom = clamp_camera_size(target_zoom - zoom_step * event.factor)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: target_zoom = clamp_camera_size(target_zoom + zoom_step * event.factor)
		elif event.button_index == MOUSE_BUTTON_LEFT and tool in [2, 3]:
			aim_at(cursor_ground(event.position))
			place_marker_at(probe_pos, "route" if tool == 2 else "danger")

func _process(delta: float) -> void:
	flash = maxf(0, flash - delta * 1.8)
	wake_delay = maxf(0, wake_delay - delta)
	if hud != null: hud.queue_redraw()

func _physics_process(delta: float) -> void:
	var running := active()
	player.enabled = running
	player.working = false
	scan_on = running and (tool == 1 or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	player.scanning = scan_on
	if running:
		elapsed += delta
		message_time = maxf(0, message_time - delta)
		pointer_pos = cursor_ground()
		aim_at(pointer_pos)
		update_detection(delta)
		check_danger()
		if not failed: update_report(delta)
		update_sector()
	else:
		report_progress = 0
		probe_outline.visible = false
		player.set_probe(probe_pos, false)
	update_camera(delta)

func update_detection(delta: float) -> void:
	signal_strength = 0
	if not scan_on or not probe_valid: return
	# Survey only the physical footprint swept by the head, not the player radius.
	for x in range(int(floor(probe_pos.x - SURVEY_RADIUS)), int(ceil(probe_pos.x + SURVEY_RADIUS)) + 1):
		for z in range(int(floor(probe_pos.z - SURVEY_RADIUS)), int(ceil(probe_pos.z + SURVEY_RADIUS)) + 1):
			var sample := Vector3(x, probe_pos.y, z)
			if sample.distance_to(probe_pos) > SURVEY_RADIUS: continue
			if not visible_between(probe_pos + Vector3.UP * 0.2, sample + Vector3.UP * 0.2): continue
			var cell := Vector2i(x, z)
			var previous: Vector2 = surveyed.get(cell, Vector2(probe_pos.y, 0))
			surveyed[cell] = Vector2(probe_pos.y, minf(1, previous.y + delta / 0.25))
	for target in targets:
		if target.response <= 0 or target.get("spent",false): continue
		var distance: float = probe_pos.distance_to(target.pos)
		if distance >= SIGNAL_RADIUS: continue
		if not visible_between(probe_pos + Vector3.UP * 0.18, target.pos + Vector3.UP * 0.18): continue
		signal_strength = maxf(signal_strength, (1 - distance / SIGNAL_RADIUS) * target.response)
		if distance < 0.8:
			target.scan = minf(1, target.scan + delta / 0.65)
			if target.scan >= 1 and not target.found:
				target.found = true
				if is_instance_valid(target.node): target.node.show()
				notify("Сигнал локализован. Тип предмета неизвестен. Обозначьте опасность и выберите обход.", 6)
	if signal_strength > 0.03:
		beep_timer -= delta
		if beep_timer <= 0:
			audio.pitch_scale = 0.8 + signal_strength * 0.65
			audio.play()
			beep_timer = lerpf(0.75, 0.1, signal_strength)
	else: beep_timer = 0

func walkable_points(a: Vector3, b: Vector3) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var steps := maxi(1, int(ceil(a.distance_to(b) / 0.55)))
	var previous := a
	for i in range(steps + 1):
		var sample := a.lerp(b, float(i) / steps)
		var hit := ground_at(Vector3(sample.x, previous.y, sample.z), 0.42)
		if hit.is_empty(): return []
		var p: Vector3 = hit.position
		if absf(p.y - previous.y) > 0.35: return []
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = collision_probe
		query.collision_mask = 1
		query.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.94)
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(): return []
		points.append(p)
		previous = p
	if absf(points[-1].y - b.y) > 0.3: return []
	return points

func place_marker_at(pos: Vector3, kind: String, enforce_reach := true, rebuild := true) -> bool:
	if kind not in ["route", "danger"]: return false
	if enforce_reach and player.position.distance_to(pos) > PROBE_REACH + 0.4: return false
	var hit := ground_at(pos, 0.5)
	if hit.is_empty(): return false
	var p: Vector3 = hit.position
	if enforce_reach and (absf(p.y - player.position.y) > 0.65 or not visible_between(player.position + Vector3.UP * 0.65, p + Vector3.UP * 0.2)):
		notify("До этого места не дотянуться. Подойдите с другой стороны.", 3)
		return false
	for marker in markers:
		if marker.pos.distance_to(p) < 0.75:
			notify("Метка уже стоит. X — убрать её.", 2)
			return false
	if markers.size() >= 160:
		notify("Лимит разметки достигнут. Уберите лишние метки клавишей X.", 3)
		return false
	var node := Node3D.new()
	node.position = p
	add_child(node)
	cube(node, Vector3(0, 0.6, 0), Vector3(0.055, 1.2, 0.055), 0.75)
	var cloth := cube(node, Vector3(0.25, 1.03, 0), Vector3(0.5, 0.3, 0.08), 0.92 if kind == "route" else 0.22)
	if kind == "danger":
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.62, 0.15, 0.12)
		red.roughness = 1
		cloth.material_override = red
		cube(node, Vector3(0, 0.08, 0), Vector3(0.7, 0.1, 0.7), 0.25)
	markers.append({"pos": p, "kind": kind, "node": node})
	if rebuild: rebuild_links()
	return true

func remove_marker_at(pos: Vector3) -> bool:
	for i in range(markers.size()):
		if markers[i].pos.distance_to(pos) < 1 and player.position.distance_to(markers[i].pos) < PROBE_REACH + 0.5:
			markers[i].node.queue_free()
			markers.remove_at(i)
			rebuild_links()
			return true
	return false

func rebuild_links() -> void:
	for child in rope_root.get_children():
		rope_root.remove_child(child)
		child.queue_free()
	links.clear()
	for i in range(markers.size()):
		if markers[i].kind != "route": continue
		for j in range(i + 1, markers.size()):
			if markers[j].kind != "route" or markers[i].pos.distance_to(markers[j].pos) > LINK_RANGE: continue
			var points := walkable_points(markers[i].pos, markers[j].pos)
			if points.is_empty(): continue
			links.append({"a": i, "b": j, "points": points})
			for k in range(points.size() - 1):
				var a := points[k] + Vector3.UP * 0.12
				var b := points[k + 1] + Vector3.UP * 0.12
				var rope := cube(rope_root, (a + b) / 2, Vector3(0.035, 0.035, a.distance_to(b)), 0.81)
				rope.look_at(b, Vector3.UP)
	route_connected = not route_path().is_empty()

func segment_surveyed(points: Array[Vector3]) -> bool:
	for p in points:
		# The staffed starting area is already checked; the field beyond it is not.
		if p.distance_to(spawn_position) < 6: continue
		var key := Vector2i(roundi(p.x), roundi(p.z))
		var sample: Vector2 = surveyed.get(key, Vector2(-100, 0))
		if absf(sample.x - p.y) > 0.35 or sample.y < 0.8: return false
	return true

func segment_safe(points: Array[Vector3]) -> bool:
	for p in points:
		for target in targets:
			if target.kind != "metal" and p.distance_to(target.pos) < ROUTE_MARGIN: return false
	return true

func route_path(verified := false) -> Array[int]:
	var queue: Array[int] = []
	var parents: Dictionary = {}
	for i in range(markers.size()):
		if markers[i].kind != "route" or markers[i].pos.distance_to(spawn_position) > 6: continue
		var start_points := walkable_points(spawn_position, markers[i].pos)
		if start_points.is_empty(): continue
		if verified and not (segment_surveyed(start_points) and segment_safe(start_points)): continue
		queue.append(i)
		parents[i] = -1
	var cursor := 0
	while cursor < queue.size():
		var current: int = queue[cursor]
		cursor += 1
		if markers[current].pos.distance_to(objective_position) < 6:
			var end_points := walkable_points(markers[current].pos, objective_position)
			if not end_points.is_empty() and (not verified or (segment_surveyed(end_points) and segment_safe(end_points))):
				var path: Array[int] = [current]
				while parents[path[0]] != -1: path.push_front(parents[path[0]])
				return path
		for link in links:
			var next: int = link.b if link.a == current else (link.a if link.b == current else -1)
			if next < 0 or parents.has(next): continue
			if verified and not (segment_surveyed(link.points) and segment_safe(link.points)): continue
			parents[next] = current
			queue.append(next)
	return []

func at_base() -> bool:
	return player.position.distance_to(spawn_position) < 6

func at_radio() -> bool:
	return player.position.distance_to(objective_position) < 3.2

func update_report(delta: float) -> void:
	if not at_radio() or not Input.is_physical_key_pressed(KEY_E):
		report_progress = 0
		return
	player.working = true
	report_progress += delta / 2.0
	if report_progress >= 1:
		report_progress = 0
		submit_report()
		paused = not completed

func submit_report() -> bool:
	if not at_radio(): return false
	if route_path().is_empty():
		report_result = "Группа: разметка не образует проход от опорного пункта до радио. Проверьте разрывы и препятствия."
	elif route_path(true).is_empty():
		report_result = "Группа: проход не подтверждён. На линии остались опасные места или пропуски обследования. Перепроверьте маршрут."
	else:
		completed = true
		player.enabled = false
		player.velocity = Vector3.ZERO
		report_result = "Группа проверила обозначенный проход. Маршрут к точке сбора принят. Эвакуация разрешена."
		save_checkpoint(false)
		return true
	notify(report_result, 14)
	return false

func check_danger() -> void:
	for target in targets:
		if target.kind == "metal": continue
		if player.position.distance_to(target.pos) < 0.62:
			trigger_danger()
			return

func trigger_danger() -> void:
	if failed: return
	failed = true
	flash = 1
	wake_delay = 0.8
	player.enabled = false
	player.velocity = Vector3.ZERO
	audio.stop()
	impact_audio.play()

func update_sector() -> void:
	current_sector = -1
	for i in range(sectors.size()):
		if sectors[i].rect.has_point(Vector2(player.position.x, player.position.z)):
			current_sector = i
			return

func snapshot() -> Dictionary:
	var flags: Array = []
	for marker in markers: flags.append({"pos": [marker.pos.x, marker.pos.y, marker.pos.z], "kind": marker.kind})
	var cells: Array = []
	for key: Vector2i in surveyed:
		var value: Vector2 = surveyed[key]
		cells.append([key.x, key.y, value.x, value.y])
	var found: Array = []
	for i in range(targets.size()):
		if targets[i].found: found.append(i)
	return {"version": SAVE_VERSION, "markers": flags, "survey": cells, "found": found, "elapsed": elapsed, "completed": completed}

func restore(data: Dictionary) -> void:
	for marker in markers: marker.node.queue_free()
	markers.clear()
	surveyed.clear()
	for target in targets:
		target.found = false
		target.scan = 0.0
		if is_instance_valid(target.node): target.node.hide()
	for cell in data.get("survey", []):
		if cell is Array and cell.size() == 4: surveyed[Vector2i(int(cell[0]), int(cell[1]))] = Vector2(float(cell[2]), float(cell[3]))
	for id in data.get("found", []):
		if int(id) >= 0 and int(id) < targets.size():
			targets[int(id)].found = true
			targets[int(id)].scan = 1.0
			if is_instance_valid(targets[int(id)].node): targets[int(id)].node.show()
	for flag in data.get("markers", []):
		if flag is not Dictionary or not flag.get("pos") is Array or flag.pos.size() != 3: continue
		place_marker_at(Vector3(float(flag.pos[0]), float(flag.pos[1]), float(flag.pos[2])), str(flag.get("kind", "danger")), false, false)
	elapsed = float(data.get("elapsed", 0))
	completed = bool(data.get("completed", false))
	rebuild_links()

func save_checkpoint(show_message := true) -> bool:
	if show_message and not at_base(): return false
	var data := snapshot()
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		notify("Сохранение недоступно: не удалось записать файл.", 5)
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	if DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
		notify("Сохранение недоступно: не удалось обновить файл.", 5)
		return false
	checkpoint = data.duplicate(true)
	if show_message: notify("Отдых завершён. Разведка и разметка сохранены. После кошмара вы вернётесь сюда.", 7)
	return true

func load_checkpoint() -> void:
	if not FileAccess.file_exists(save_path): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is not Dictionary or int(data.get("version", 0)) != SAVE_VERSION: return
	checkpoint = data.duplicate(true)
	restore(checkpoint)
	briefing = not completed

func load_at_start() -> void:
	await get_tree().physics_frame
	load_checkpoint()

func wake_from_nightmare() -> void:
	restore(checkpoint)
	failed = false
	paused = false
	map_open = false
	briefing = false
	flash = 0
	report_progress = 0
	report_result = ""
	player.position = spawn_position
	player.velocity = Vector3.ZERO
	player.enabled = true
	notify("Вы проснулись в опорном пункте. Разведка после последнего отдыха потеряна.", 9)
	update_camera(1, true)

func new_mission() -> void:
	restore({})
	checkpoint = snapshot()
	if FileAccess.file_exists(save_path): DirAccess.remove_absolute(save_path)
	failed = false
	completed = false
	paused = false
	map_open = false
	briefing = true
	flash = 0
	report_result = ""
	player.position = spawn_position
	player.velocity = Vector3.ZERO
	tool = 1
	last_marker = "danger"
	report_progress = 0
	message_time = 0
	update_camera(1, true)

func notify(text: String, duration := 5.0) -> void:
	message = text
	message_time = duration

func marker_count(kind: String) -> int:
	var count := 0
	for marker in markers:
		if marker.kind == kind: count += 1
	return count

func setup_audio() -> void:
	audio = AudioStreamPlayer.new()
	add_child(audio)
	audio.volume_db = -22
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(2205 * 2)
	for i in range(2205):
		var value := int(sin(TAU * 780 * float(i) / 22050.0) * sin(PI * float(i) / 2205.0) * 14000)
		data.encode_s16(i * 2, value)
	tone.data = data
	audio.stream = tone
	impact_audio = AudioStreamPlayer.new()
	add_child(impact_audio)
	impact_audio.volume_db = -12
	var impact := AudioStreamWAV.new()
	impact.format = AudioStreamWAV.FORMAT_16_BITS
	impact.mix_rate = 22050
	data.resize(4410 * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 919
	for i in range(4410):
		var t := float(i) / 22050
		data.encode_s16(i * 2, int((random.randf_range(-1, 1) * 0.65 + sin(TAU * 75 * t) * 0.35) * exp(-t * 35) * 24000))
	impact.data = data
	impact_audio.stream = impact
