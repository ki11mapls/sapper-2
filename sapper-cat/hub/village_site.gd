extends "res://hub/details.gd"

const DETAILS := preload("res://hub/details.gd")
const HOUSE := preload("res://hub/damaged_village_house.gd")
const RESIDENT := preload("res://hub/npc.tscn")
const YARD := preload("res://hub/village_yard.gd")
const CAMERA_OFFSET := Vector3(12, 12, 12)
const CAMERA_SIZE := 17.0
const MAIN_Z := 5.0
const SIDE_Z := -14.5
const SHORTCUT_X := 0.10
const ROWS := [13.7, -4.9, -23.2]
const LOT_EDGES := [-30.3, -20.6, -10.2, 0.1, 10.1, 20.5, 30.2]
const ACTIVITY_HOUSE := 9
const DAMAGED_HOUSES := {4: 2, 12: 3}
const DRIVE_GATES := [2, 5, 8, 11]
const REAR_ADDITIONS := {1: -1, 6: 1, 9: -1, 13: 1, 17: -1}
const DRIVE_SHOULDER := Color(0.462, 0.426, 0.387)
const GROUND := Color(0.462, 0.487, 0.426)
const LAWN := Color(0.493, 0.532, 0.457)
const TRACK := Color(0.34, 0.34, 0.34)
const DIRT := Color(0.429, 0.395, 0.355)
const PATH := Color(0.619, 0.592, 0.544)

var player: CharacterBody3D
var model: Node3D
var camera: Camera3D
var ready_to_walk := false
var houses: Node3D
var yard: Node3D
var aid_point: Marker3D
var aid_prompt: Button
var aid_dialog: AcceptDialog


func _ready() -> void:
	_build_environment()
	_build_street()
	_build_houses()
	_build_common_space()
	_build_player()
	_fade_in()


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.275, 0.285, 0.293)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.43
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -32, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 69
	add_child(sun)


func _build_street() -> void:
	box(Vector3(0, -0.5, -5.50), Vector3(74, 1.0, 63), GROUND, true)
	_strip(Vector2(-35.5, MAIN_Z), Vector2(35.5, MAIN_Z), 6.78, DRIVE_SHOULDER, 0.016)
	_road_ribbon(-35.6, 35.6, MAIN_Z, 2.56, TRACK, 0.032)
	_road_ribbon(-32.8, 31.32, SIDE_Z, 1.30, DIRT, 0.028)
	_strip(Vector2(-32.8, MAIN_Z), Vector2(-32.8, SIDE_Z), 2.78, DIRT, 0.022)
	_strip(Vector2(32.4, MAIN_Z + 2.4), Vector2(32.15, -3.2), 1.12, DRIVE_SHOULDER, 0.019)
	_strip(Vector2(32.15, -3.2), Vector2(32.4, SIDE_Z), 1.04, DRIVE_SHOULDER, 0.019)
	_strip(Vector2(30.65, SIDE_Z - 0.10), Vector2(32.4, SIDE_Z), 1.08, DRIVE_SHOULDER, 0.019)
	_strip(Vector2(-15.9, MAIN_Z + 2.65), Vector2(-9.45, MAIN_Z + 2.84), 1.85, DIRT, 0.023)
	_strip(Vector2(SHORTCUT_X, 2.68), Vector2(SHORTCUT_X - 0.16, -5.73), 1.07, DRIVE_SHOULDER, 0.018)
	_strip(Vector2(SHORTCUT_X - 0.16, -5.73), Vector2(SHORTCUT_X + 0.36, -13.49), 0.93, DRIVE_SHOULDER, 0.018)
	for x in [-23.0, -6.9, 9.2, 26.0]:
		_utility_pole(Vector3(x, 0, MAIN_Z + 3.05))
	var entrance := DETAILS.new()
	entrance.position = Vector3(-27.8, 0, 8.73)
	entrance.rotation.y = -PI * 0.45
	entrance.materials = materials
	entrance.box_meshes = box_meshes
	add_child(entrance)
	entrance.signpost(Vector3.UP * 1.55, "Васильевка")


func _road_ribbon(from: float, to: float, z: float, width: float, tint: Color, level: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SECTIONS := 34
	for i in range(SECTIONS):
		var x := lerpf(from, to, float(i) / SECTIONS)
		var next := lerpf(from, to, float(i + 1) / SECTIONS)
		var a := Vector3(x, level, z - _road_edge(width, i, 0.6))
		var b := Vector3(next, level, z - _road_edge(width, i + 1, 0.6))
		var c := Vector3(x, level, z + _road_edge(width, i, 2.3))
		var d := Vector3(next, level, z + _road_edge(width, i + 1, 2.3))
		for vertex in [a, b, c, b, d, c]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	prop(surface.commit(), Vector3.ZERO, tint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _road_edge(width: float, index: int, phase: float) -> float:
	return width + sin(index * 2.39 + phase) * 0.14 + sin(index * 0.69 + phase) * 0.16


func _utility_pole(at: Vector3) -> void:
	var concrete := Color(0.619, 0.592, 0.544)
	var cap := Color(0.33, 0.33, 0.33)
	box(at + Vector3.UP * 1.99, Vector3(0.145, 3.98, 0.15), concrete)
	box(at + Vector3.UP * 3.71, Vector3(0.84, 0.087, 0.105), concrete)
	for x in [-0.32, 0, 0.32]:
		cylinder(at + Vector3(x, 3.81, 0), 0.043, 0.15, cap)


func _strip(start: Vector2, finish: Vector2, width: float, tint: Color, level: float) -> void:
	var center := (start + finish) * 0.5
	var offset := finish - start
	var surface := box(Vector3(center.x, level, center.y), Vector3(width, 0.010, offset.length() + 0.04), tint)
	surface.rotation.y = atan2(offset.x, offset.y)


func _build_houses() -> void:
	houses = Node3D.new()
	houses.name = "VillageHouses"
	add_child(houses)
	yard = YARD.new()
	yard.name = "Yards"
	yard.materials = materials
	yard.box_meshes = box_meshes
	add_child(yard)
	var random := RandomNumberGenerator.new()
	random.seed = 31512105
	for row in range(ROWS.size()):
		var facing := -1.0 if row == 0 else 1.0
		var road_z := SIDE_Z if row == 2 else MAIN_Z
		var road_half := 1.35 if row == 2 else 2.77
		for column in range(6):
			var number := row * 6 + column + 1
			var lot_left: float = LOT_EDGES[column]
			var lot_right: float = LOT_EDGES[column + 1]
			var center := (lot_left + lot_right) * 0.5
			var house := HOUSE.new()
			house.name = "House%02d" % number
			house.house_seed = 1931 + number * 47
			house.variant = (column + row * 2) % 3
			house.ridge_parallel = house.variant == HOUSE.COTTAGE or (house.variant == HOUSE.PLASTER and row != 1)
			house.rear_addition_side = REAR_ADDITIONS.get(number, 0)
			house.damage = DAMAGED_HOUSES.get(number, 1 if number % 3 != 0 else 0)
			house.width = random.randf_range(5.25, 6.65) + (0.18 if house.variant == HOUSE.COTTAGE else 0.0)
			house.depth = random.randf_range(5.2, 6.2) + (0.19 if house.variant == HOUSE.BRICK else -0.10)
			house.position = Vector3(center + random.randf_range(-0.53, 0.53), 0,
					ROWS[row] + random.randf_range(-0.73, 0.73))
			house.rotation.y = (PI if row == 0 else 0.0) + random.randf_range(-0.070, 0.070)
			house.materials = materials
			house.box_meshes = box_meshes
			houses.add_child(house)
			var entry: Vector3 = house.to_global(Vector3(0, 0, house.depth * 0.5))
			var verge := road_z - facing * road_half
			var gate := verge - facing * 0.62
			var rear := house.position.z - facing * 6.9
			_strip(Vector2(center, verge - facing * 0.05), Vector2(center, rear),
					lot_right - lot_left - 0.27, LAWN, 0.008)
			_strip(Vector2(entry.x, verge + facing * 0.15), Vector2(entry.x, gate), 1.38, PATH, 0.019)
			_strip(Vector2(entry.x, gate), Vector2(entry.x, entry.z - facing * 0.10), 1.30, PATH, 0.019)
			var vehicle_gate := number in DRIVE_GATES
			var fence_style := YARD.WIRE if row == 2 and column % 2 == 0 else (
					YARD.CORRUGATED if vehicle_gate or number in [6, 14] else YARD.PICKETS)
			var left_margin := 0.76 if row == 1 and column == 3 else 0.26
			var right_margin := 0.76 if row == 1 and column == 2 else 0.26
			yard.fence(lot_left + left_margin, lot_right - right_margin, gate, entry.x, facing, fence_style,
					vehicle_gate, house.damage == 1)
			if vehicle_gate:
				var driveway := entry.x + 2.30
				_strip(Vector2(driveway, verge + facing * 0.69), Vector2(driveway, gate - facing * 1.26),
						2.74, DRIVE_SHOULDER, 0.025)
			if number in [3, 10, 15]:
				yard.bench(Vector3(entry.x - 1.88, 0, gate - facing * 0.54), facing)
			if house.damage < 2:
				yard.home_yard(house, facing, number)
			else:
				yard.shrubs(Vector3(lot_right - 1.0, 0, rear + facing * 1.15))
			if number == ACTIVITY_HOUSE:
				_build_aid_point(entry, gate)


func _build_aid_point(entry: Vector3, gate: float) -> void:
	aid_point = Marker3D.new()
	aid_point.name = "LocalAid"
	aid_point.position = Vector3(entry.x, 0, (entry.z + gate) * 0.5)
	add_child(aid_point)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.63
	ring.outer_radius = 0.76
	ring.rings = 24
	ring.ring_segments = 6
	var marker := prop(ring, aid_point.position + Vector3.UP * 0.032, PATH)
	marker.scale.y = 0.20
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := Label3D.new()
	label.text = "Пункт помощи"
	label.position = aid_point.position + Vector3.UP * 2.02
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.024
	label.font_size = 31
	label.outline_size = 7
	add_child(label)
	var helper := RESIDENT.instantiate()
	helper.position = Vector3(entry.x + 1.19, 0, gate - 0.49)
	helper.torso_gray = 0.58
	helper.rotation.y = PI * 0.80
	add_child(helper)
	for shift in [Vector3(-1.50, 0, -0.58), Vector3(-2.20, 0, -0.60), Vector3(-1.50, 0.44, -0.58)]:
		yard.supply_crate(aid_point.position + shift)


func _build_common_space() -> void:
	_strip(Vector2(30.56, -10.6), Vector2(32.37, -10.9), 1.03, DRIVE_SHOULDER, 0.021)
	yard.well(Vector3(30.24, 0, -10.6))
	yard.bench(Vector3(29.33, 0, -12.06))
	yard.tree(Vector3(29.7, 0, -8.97), 0.90)
	yard.shrubs(Vector3(28.3, 0, -9.46))
	for point in [Vector3(-30.8, 0, 19.7), Vector3(-27.9, 0, 21.0),
			Vector3(-11.0, 0, 21.8), Vector3(9.2, 0, 22.2), Vector3(11.9, 0, 22.0),
			Vector3(-26.1, 0, -32.1), Vector3(-23.7, 0, -33.2),
			Vector3(4.4, 0, -32.1), Vector3(23.2, 0, -32.1), Vector3(25.5, 0, -32.5)]:
		yard.tree(point, 0.76 + absf(cos(point.x)) * 0.23)
		yard.shrubs(point + Vector3(0.54, 0, 0.79))

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = $Arrival.position
	player.floor_snap_length = 0.38
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.75
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	player.add_child(collider)
	model = RESIDENT.instantiate()
	model.player_controlled = true
	model.torso_gray = 0.75
	player.add_child(model)
	add_child(player)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	camera.near = 0.06
	camera.far = 185.0
	add_child(camera)
	camera.position = player.position + CAMERA_OFFSET
	camera.look_at(player.position)
	camera.make_current()


func _fade_in() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Label.new()
	title.text = "Васильевка   ·   Помощь местным жителям"
	title.position = Vector2(24, 20)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_constant_override("outline_size", 5)
	ui.add_child(title)
	aid_prompt = Button.new()
	aid_prompt.text = "E   Поговорить с жителем"
	aid_prompt.position = Vector2(24, 59)
	aid_prompt.pressed.connect(_talk_at_aid_point)
	aid_prompt.hide()
	ui.add_child(aid_prompt)
	aid_dialog = AcceptDialog.new()
	aid_dialog.title = "Помощь местным жителям"
	aid_dialog.dialog_text = "Здесь мы собираем материалы для ремонта домов. Доски и инструменты оставляйте у ящиков, чтобы проход к дому оставался свободным."
	aid_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aid_dialog.get_label().custom_minimum_size.x = 340
	aid_dialog.ok_button_text = "Закрыть"
	add_child(aid_dialog)
	var overlay := ColorRect.new()
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color("#171a18")
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_property(overlay, "modulate:a", 0.0, 1.65)
	await fade.finished
	overlay.queue_free()
	ready_to_walk = true


func _physics_process(delta: float) -> void:
	var direction := Vector3.ZERO
	if ready_to_walk and not aid_dialog.visible:
		var axes := Vector2(
				float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
		var back := Vector3(camera.basis.z.x, 0, camera.basis.z.z).normalized()
		direction = camera.basis.x * axes.x + back * axes.y
	player.velocity.x = direction.x * 5.2
	player.velocity.z = direction.z * 5.2
	player.velocity.y = maxf(player.velocity.y - 19.0 * delta, -22.0)
	player.move_and_slide()
	player.position.x = clampf(player.position.x, -35.9, 35.9)
	player.position.z = clampf(player.position.z, -35.85, 24.9)
	aid_prompt.visible = _near_aid_point() and not aid_dialog.visible
	model.walk_amount = clampf(player.get_real_velocity().slide(Vector3.UP).length() / 5.2, 0.0, 1.0)
	if direction.length_squared() > 0.01:
		model.rotation.y = atan2(-direction.x, -direction.z)
	camera.position = camera.position.lerp(player.position + CAMERA_OFFSET, 1.0 - exp(-delta * 8.0))


func _near_aid_point() -> bool:
	return ready_to_walk and player.position.distance_to(aid_point.position) < 1.72


func _talk_at_aid_point() -> void:
	if _near_aid_point() and not aid_dialog.visible:
		aid_dialog.popup_centered()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_E:
		_talk_at_aid_point()






