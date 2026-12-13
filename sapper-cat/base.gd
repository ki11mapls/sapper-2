@tool
extends Node3D

const Details = preload("res://hub/details.gd")
const Resident = preload("res://hub/npc.tscn")
const Acoustics = preload("res://hub/audio.gd")
const BUNKER_SCRIPT = preload("res://hub/bunker.gd")
const REST_AREA := Vector2(10, 16)
const TERRAIN_SCRIPT = preload("res://hub/terrain.gd")
const BRIDGE_SCENE = preload("res://hub/bridge_site.tscn")
const VILLAGE_SCENE = preload("res://hub/village_site.tscn")
const MISSION_SCENE = preload("res://mission.tscn")
const DEPARTURE_FADE_DELAY := 3.0
const DEPARTURE_FADE_DURATION := 1.5
const VEHICLE_NAMES := ["УАЗ Патриот Пикап", "УАЗ 3151", "УАЗ Буханка"]
const WALK_SPEED := 5.2
const CAMERA_OFFSET := Vector3(12, 12, 12)
const CAMERA_SIZE := 17.0

var terrain: Node3D
var player: CharacterBody3D
var camera: Camera3D
var player_model: Node3D
var bunkers: Array[Node3D] = []
var garage: Node3D
var cutaway_zone := -1
var objective: Label
var zone_label: Label
var prompt: Label
var dialog: AcceptDialog
var overlay: ColorRect
var environment: Environment
var sound: Node
var stations: Array[Vector3] = []
var names: Array = ["Командир", "Отдохнуть и сохранить", "Склад снаряжения"] + VEHICLE_NAMES
var zones := ["Командный блиндаж", "Жилой блиндаж", "Склад снаряжения"]
var nearest := -1
var departing := false
var travel_order: PackedScene
var distance_walked := 0.0


func _ready() -> void:
	_build_environment()
	terrain = $ForestTerrain
	bunkers.assign([$CommandBunker, $Quarters, $Depot])
	garage = $MotorPool
	_build_blockout_routes()
	_build_rest_area()
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process_unhandled_key_input(false)
		return
	for bunker in bunkers:
		stations.append(bunker.station)
	var spawn: Vector3 = $Quarters.spawn
	stations.append_array(garage.stations)
	_build_player(garage.return_point if not Campaign.report.is_empty() else spawn)
	sound = Acoustics.new()
	add_child(sound)
	sound.place_chatter(_surface(REST_AREA))
	_build_ui()
	_update_objective()
	_update_camera(0.0, true)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.252, 0.267, 0.268)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.38
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 85.0
	add_child(sun)


func _build_player(at: Vector3) -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = at
	player.floor_snap_length = 0.38
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.75
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height / 2.0
	player.add_child(collider)
	player_model = Resident.instantiate()
	player_model.torso_gray = 0.75
	player_model.player_controlled = true
	player.add_child(player_model)
	add_child(player)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	camera.near = 0.06
	camera.far = 185.0
	add_child(camera)
	camera.position = at + CAMERA_OFFSET
	camera.look_at(at)
	camera.make_current()


func _update_camera(delta: float, snap := false) -> void:
	var target := player.position + CAMERA_OFFSET
	camera.position = target if snap else camera.position.lerp(target, 1.0 - exp(-delta * 8.0))
	var point := Vector2(player.position.x, player.position.z)
	var zone := _zone(point)
	var levels := player.position.y < -1.15
	var open_zone := zone if levels else -1
	if open_zone != cutaway_zone:
		if cutaway_zone >= 0:
			bunkers[cutaway_zone].show_cutaway(false)
		cutaway_zone = open_zone
		if cutaway_zone >= 0:
			bunkers[cutaway_zone].show_cutaway(true)
	terrain.set_camera_cut(camera, player.position, bunkers[open_zone] if open_zone >= 0 else null)
	var near_portal := false
	for bunker in bunkers:
		var local := bunker.to_local(player.position)
		if absf(local.x) < 5.0 and local.z > -BUNKER_SCRIPT.RAMP_RUN - 1.5 and local.z < 5.0:
			near_portal = true
			break
	player_model.set_occlusion_silhouette(near_portal)
	garage.show_cutaway(levels and point.distance_to(Vector2(garage.position.x, garage.position.z)) < 16.0)

func _physics_process(delta: float) -> void:
	if departing:
		return
	var direction := Vector3.ZERO
	if not dialog.visible and not departing:
		var axes := Vector2(
				float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
		var right := camera.basis.x
		var back := Vector3(camera.basis.z.x, 0, camera.basis.z.z).normalized()
		direction = right * axes.x + back * axes.y
	player.velocity.x = direction.x * WALK_SPEED
	player.velocity.z = direction.z * WALK_SPEED
	player.velocity.y = maxf(player.velocity.y - 19.0 * delta, -22.0)
	player.move_and_slide()
	var horizontal := Vector2(player.position.x, player.position.z)
	var edge := horizontal.clamp(Vector2(-123, -123), Vector2(123, 123))
	if horizontal != edge:
		player.position.x = edge.x
		player.position.z = edge.y
	if player.position.y < -15:
		player.position = Vector3(edge.x, terrain.height_at(edge) + 0.5, edge.y)
	var moving := player.get_real_velocity().slide(Vector3.UP).length()
	player_model.walk_amount = clampf(moving / WALK_SPEED, 0.0, 1.0)
	if direction.length_squared() > 0.01:
		player_model.rotation.y = atan2(-direction.x, -direction.z)
	_update_camera(delta)
	var zone := _zone(horizontal)
	var underground := zone >= 0 and player.position.y < -1.35

	environment.ambient_light_energy = move_toward(environment.ambient_light_energy, 0.30 if underground else 0.38, delta * 0.4)
	sound.set_cover(underground, horizontal.distance_to(Vector2(garage.position.x, garage.position.z)) < 17.0)
	if player.is_on_floor():
		distance_walked += player.get_real_velocity().slide(Vector3.UP).length() * delta
		if distance_walked > 1.75:
			distance_walked = 0.0
			sound.step(underground)
	nearest = -1
	var distance := 2.0
	for index in range(stations.size()):
		var candidate := player.position.distance_to(stations[index])
		if candidate < distance:
			nearest = index
			distance = candidate
	zone_label.text = zones[zone] if zone >= 0 else ("Автопарк" if horizontal.distance_to(Vector2(garage.position.x, garage.position.z)) < 16 else "Лесная база")
	if nearest >= 0:
		prompt.text = "E   %s" % names[nearest]
	else:
		prompt.text = "WASD   Ходьба"


func _zone(at: Vector2) -> int:
	for i in range(bunkers.size()):
		var relative := bunkers[i].to_local(Vector3(at.x, 0, at.y))
		var local := Vector2(relative.x, relative.z)
		if absf(local.x) < 5.3 and local.y < 0 and local.y > BUNKER_SCRIPT.BACK_WALL_Z - 0.1:
			return i
	return -1


func _unhandled_key_input(event: InputEvent) -> void:
	if dialog.visible or departing or nearest < 0:
		return
	if event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_E:
		_interact(nearest)

func _build_rest_area() -> void:
	var kit := Details.new()
	kit.name = "RestArea"
	kit.position = _surface(REST_AREA)
	add_child(kit)
	kit.plank_floor(Vector3(0, 0.12, 0), 5.4, 3.8)
	kit.table(Vector3(0, 0.13, 0), 2.28, 1.09)
	for z in [-1.17, 1.17]:
		kit.table(Vector3(0, 0.13, z), 2.3, 0.4, 0.46)
		for x in [-2.4, 2.4]:
			kit.cylinder(Vector3(x, 1.39, z * 1.4), 0.09, 2.8, kit.BEAM)
	kit.canopy(Vector3(0, 2.72, 0), 5.5, 3.9)
	kit.cylinder(Vector3(-0.49, 1.1, 0.0), 0.09, 0.14, kit.METAL)
	kit.cylinder(Vector3(0.7, 1.1, 0.16), 0.075, 0.13, kit.METAL)
	_resident(Vector3(-1.78, 0.15, 0.32), kit, 0.62, -PI / 2.0)
	_resident(Vector3(1.75, 0.15, -0.21), kit, 0.46, PI / 2.0)
	var patrol := _resident(_surface(Vector2(3, 10)), self, 0.49, 0.0)
	patrol.route = _surface(Vector2(8, 14)) - patrol.position
	patrol.terrain = terrain


func _resident(at: Vector3, parent: Node3D, activity: float, heading: float) -> Node3D:
	var npc := Resident.instantiate()
	npc.position = at
	npc.rotation.y = heading
	npc.activity = activity
	parent.add_child(npc)
	return npc


func _build_blockout_routes() -> void:
	var kit := Details.new()
	kit.name = "RoadsAndYards"
	add_child(kit)
	for road: Rect2 in TERRAIN_SCRIPT.ROADS:
		var center := road.get_center()
		kit.box(Vector3(center.x, 0.001, center.y), Vector3(road.size.x, 0.022, road.size.y),
				Color(0.365, 0.335, 0.296))
	for x in range(-19, 18, 6):
		kit.box(Vector3(x, 0.016, 8.5), Vector3(2, 0.014, 0.17), Color(0.65, 0.65, 0.65))
	for z in range(26, 124, 6):
		kit.box(Vector3(32, 0.016, z), Vector3(0.17, 0.014, 2), Color(0.65, 0.65, 0.65))
	for yard in [
			[Vector2(-16, 3.5), Vector2(10, 5)], [Vector2(-1, -1), Vector2(11, 6)],
			[Vector2(14, 5), Vector2(8, 2)], [REST_AREA, Vector2(9, 7)],
			[Vector2(32, 22), Vector2(17, 6)]]:
		var center: Vector2 = yard[0]
		var size: Vector2 = yard[1]
		kit.box(Vector3(center.x, 0, center.y), Vector3(size.x, 0.01, size.y),
				Color(0.50, 0.475, 0.432))

func _surface(at: Vector2) -> Vector3:
	return Vector3(at.x, terrain.height_at(at), at.y)

func _interact(index: int) -> void:
	if index == 0:
		if not Campaign.report.is_empty():
			var progress := "Обезврежено %d из %d.\n\n" % [Campaign.report.cleared, Campaign.report.total]
			_say("Доклад командиру", progress + Campaign.accept_report())
		elif Campaign.order >= 0:
			_say("Командир", "Ваш приказ — «%s». На стоянке вас ждёт %s." % [Campaign.order_title(), VEHICLE_NAMES[Campaign.assigned_vehicle()]])
		else:
			_offer_orders()
	elif index == 1:
		var status := Campaign.save_progress()
		var message := "Вы отдохнули. Прогресс сохранён." if status == OK else "Вы отдохнули. Не удалось сохранить прогресс."
		_say("Жилой блиндаж", message)
	elif index == 2:
		var supplies := "Выдано: сапёрская кошка и трос."
		_say("Склад снаряжения", supplies)
	elif not Campaign.report.is_empty():
		_say(names[index], "Сначала доложите командиру о последнем выезде.")
	elif travel_order != null:
		var assigned := 0 if travel_order == BRIDGE_SCENE else 1
		if index == assigned + 3:
			_depart_with_vehicle(assigned, travel_order)
		else:
			_say(names[index], "Транспорт для этого задания — %s." % VEHICLE_NAMES[assigned])
	elif Campaign.order < 0:
		_say(names[index], "Получите приказ у командира.")
	elif Campaign.assigned_vehicle() != index - 3:
		_say(names[index], "Транспорт для этого задания — %s." % VEHICLE_NAMES[Campaign.assigned_vehicle()])
	else:
		_depart(index - 3)
	_update_objective()


func _offer_orders() -> void:
	_say("Задания командира", "", false)
	var choices := VBoxContainer.new()
	choices.name = "MissionChoices"
	choices.custom_minimum_size.x = 360
	choices.add_theme_constant_override("separation", 8)
	dialog.add_child(choices)

	var demining := Button.new()
	demining.text = "Разминирование растяжек"
	demining.custom_minimum_size.y = 42
	demining.pressed.connect(_accept_order)
	choices.add_child(demining)

	var local_aid := Button.new()
	local_aid.text = "Помощь местным жителям"
	local_aid.custom_minimum_size.y = 42
	local_aid.pressed.connect(_show_local_aid_briefing)
	choices.add_child(local_aid)

	var bridge := Button.new()
	bridge.text = "Строительство моста"
	bridge.custom_minimum_size.y = 42
	bridge.pressed.connect(_show_bridge_briefing)
	choices.add_child(bridge)

	dialog.popup_centered()
	demining.grab_focus()

func _show_local_aid_briefing() -> void:
	travel_order = VILLAGE_SCENE
	_update_objective()
	_say("Командир · Помощь местным жителям",
			"Отправляйся в деревню Васильевку. Там нужно помочь местным жителям с восстановлением домов.")


func _show_bridge_briefing() -> void:
	travel_order = BRIDGE_SCENE
	_update_objective()
	_say("Командир · Строительство моста",
			"Поступил приказ от генерала. Нужно восстановить транспортное сообщение с посёлком Зайцево. Времени мало, приступайте.")


func _say(title: String, text: String, show_now := true) -> void:
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	dialog = AcceptDialog.new()
	dialog.title = title
	dialog.dialog_text = text
	dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.get_label().custom_minimum_size.x = 490
	dialog.ok_button_text = "Закрыть"
	add_child(dialog)
	if show_now:
		dialog.popup_centered()


func _accept_order() -> void:
	if Campaign.order >= 0 or not Campaign.report.is_empty():
		return
	travel_order = null
	Campaign.order = Campaign.stage if Campaign.stage < Campaign.ORDERS.size() else 5
	var briefing := "Зачистите участок и вернитесь с докладом."
	if Campaign.order < Campaign.ORDERS.size():
		briefing = Campaign.ORDERS[Campaign.order][1]
	_say("Приказ получен", "«%s»\n%s\n\nВаш транспорт на стоянке — %s." % [
		Campaign.order_title(), briefing, VEHICLE_NAMES[Campaign.assigned_vehicle()]])
	_update_objective()


func _depart(vehicle: int) -> void:
	Campaign.vehicle = vehicle
	_depart_with_vehicle(vehicle, MISSION_SCENE)


func _depart_with_vehicle(index: int, destination: PackedScene) -> void:
	departing = true
	player.hide()
	prompt.hide()
	var vehicle: Node3D = garage.vehicles[index]
	var parked := vehicle.transform
	var length := DEPARTURE_FADE_DELAY + DEPARTURE_FADE_DURATION
	var drive := create_tween().set_parallel(true)
	drive.tween_method(_drive_vehicle.bind(vehicle, parked), 0.0, 1.0, length)
	overlay.show()
	drive.tween_property(overlay, "modulate:a", 1.0, DEPARTURE_FADE_DURATION).set_delay(DEPARTURE_FADE_DELAY)
	await drive.finished
	var error := get_tree().change_scene_to_packed(destination)
	if error != OK:
		vehicle.transform = parked
		player.show()
		prompt.show()
		departing = false
		Campaign.vehicle = -1
		overlay.hide()
		overlay.modulate.a = 0.0
		_update_camera(0.0, true)
		_say("Выезд", "Не удалось открыть сцену задания.")


func _drive_vehicle(progress: float, vehicle: Node3D, parked: Transform3D) -> void:
	var point := parked.origin
	point.z += 24.0 * progress * (0.32 + progress * 0.68)
	var ramp_start: float = garage.FLOOR
	point.y += _ramp_rise(point.z, ramp_start) - _ramp_rise(parked.origin.z, ramp_start)
	var incline := atan2(_ramp_rise(point.z + 1.5, ramp_start)
			- _ramp_rise(point.z - 1.5, ramp_start), 3.0)
	vehicle.position = point
	vehicle.basis = parked.basis.rotated(parked.basis.x.normalized(), incline)
	camera.position = camera.position.lerp(vehicle.global_position + CAMERA_OFFSET, 0.09)
	garage.show_cutaway(point.z < -5.0)

func _ramp_rise(z: float, floor_height: float) -> float:
	return -floor_height * clampf((z + 6.0) / 6.0, 0.0, 1.0)


func _update_objective() -> void:
	var text := "Получите приказ у командира"
	if not Campaign.report.is_empty():
		text = "Доложите командиру о выезде"
	elif travel_order == BRIDGE_SCENE:
		text = "Строительство моста  ·  УАЗ Патриот Пикап"
	elif travel_order == VILLAGE_SCENE:
		text = "Помощь местным жителям  ·  УАЗ 3151"
	elif Campaign.order >= 0:
		text = "%s  ·  %s" % [Campaign.order_title(), VEHICLE_NAMES[Campaign.assigned_vehicle()]]
	objective.text = "База   ·   " + text


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	objective = Label.new()
	objective.position = Vector2(24, 20)
	objective.add_theme_font_size_override("font_size", 22)
	objective.add_theme_constant_override("outline_size", 5)
	ui.add_child(objective)
	prompt = Label.new()
	ui.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	prompt.position += Vector2(24, -42)
	zone_label = Label.new()
	zone_label.position = Vector2(25, 53)
	zone_label.add_theme_constant_override("outline_size", 4)
	ui.add_child(zone_label)
	overlay = ColorRect.new()
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color("#171a18")
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.modulate.a = 0.0
	overlay.hide()
	dialog = AcceptDialog.new()
	add_child(dialog)





