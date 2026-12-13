extends "res://hub/details.gd"

signal closed(success: bool)

const COUNT := 4
const STEP := 3.0
const WIDTH := 2.75
const HALF_SIZE := Vector2(WIDTH * 0.5, STEP * 0.5)
const LANE := 6.7
const WATER_Y := -0.10
const TIME_LIMIT := 22.0
const CURRENT := Vector2(0.55, 0)
const ISLAND := Vector2(13.3, -5.5)
const ISLAND_HALF := Vector2(1.55, 1.27)
const STEEL_TINT := Color(0.48, 0.48, 0.48)
const NEUTRAL := Color(0.92, 0.76, 0.34)
const GOOD := Color(0.28, 0.89, 0.48)
const HIT := Color(0.98, 0.30, 0.26)

var camera: Camera3D
var truck: Node3D
var truck_start: Transform3D
var exists := false
var playing := false
var reviewing := false
var successful := false
var secured: Array[Node3D] = []
var errors: Array[float] = []
var piece: Node3D
var connector: MeshInstance3D
var impact_marker: MeshInstance3D
var impact_time := 0.0
var control_point := Vector2.ZERO
var pointer_last := Vector2.ZERO
var velocity := Vector2.ZERO
var drag_id := -2
var cleared_end := false
var remaining := TIME_LIMIT
var status: Label
var clock: Label
var exit_button: Button
var retry_button: Button
var board: Node3D
var review_tween: Tween


func _ready() -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)
	_build_island()


func start(pickup_camera: Camera3D, test_truck: Node3D) -> void:
	if exists:
		return
	camera = pickup_camera
	truck = test_truck
	truck_start = truck.global_transform
	exists = true
	_build_hud()
	_reset_bridge()
	set_physics_process(true)
	set_process_unhandled_input(true)


func _build_island() -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = 1.0
	shape.bottom_radius = 1.12
	shape.height = 0.65
	shape.radial_segments = 8
	var island := prop(shape, Vector3(ISLAND.x, -0.25, ISLAND.y), Color(0.52, 0.52, 0.52))
	island.scale = Vector3(ISLAND_HALF.x, 1.0, ISLAND_HALF.y)
	var rock := BoxMesh.new()
	rock.size = Vector3(0.64, 0.26, 0.49)
	prop(rock, Vector3(ISLAND.x - 0.35, 0.13, ISLAND.y + 0.30), BEAM).rotation.y = 0.35


func _reset_bridge() -> void:
	if is_instance_valid(review_tween):
		review_tween.kill()
	truck.global_transform = truck_start
	if is_instance_valid(board):
		remove_child(board)
		board.queue_free()
	board = Node3D.new()
	add_child(board)
	secured.clear()
	errors.clear()
	piece = null
	var initial := _make_section()
	initial.position = Vector3(LANE, WATER_Y, -1.5)
	secured.append(initial)
	_ramp_end(0.50)
	_ramp_end(-12.50)
	connector = _glow_box(Vector3(2.45, 0.035, 0.22))
	impact_marker = _glow_box(Vector3(0.42, 0.10, 0.42))
	impact_marker.hide()
	reviewing = false
	successful = false
	exit_button.text = "Выйти"
	exit_button.disabled = false
	retry_button.hide()
	_spawn_piece("Обведите секцию вокруг свободного торца и отпустите её на зелёной отметке.")


func _ramp_end(z: float) -> void:
	var deck := BoxMesh.new()
	deck.size = Vector3(WIDTH + 0.12, 0.24, 1.0)
	var segment := prop(deck, Vector3(LANE, WATER_Y, z), STEEL_TINT)
	segment.reparent(board)


func _make_section() -> Node3D:
	var section := Node3D.new()
	board.add_child(section)
	var kit := preload("res://hub/details.gd").new()
	section.add_child(kit)
	kit.box(Vector3.ZERO, Vector3(WIDTH, 0.33, STEP - 0.055), STEEL_TINT)
	for side in [-1, 1]:
		kit.box(Vector3(side * 1.09, -0.15, 0), Vector3(0.54, 0.39, STEP - 0.08), Color(0.39, 0.39, 0.39))
		for z in [-1.17, 1.17]:
			kit.box(Vector3(side * 0.51, 0.17, z), Vector3(0.30, 0.045, 0.30), METAL)
	for z in [-0.73, 0.0, 0.73]:
		kit.box(Vector3(0, 0.17, z), Vector3(WIDTH - 0.12, 0.019, 0.045), BEAM)
	return section


func _glow_box(size: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	instance.mesh = shape
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.material_override = finish
	board.add_child(instance)
	return instance


func _paint(instance: MeshInstance3D, tint: Color) -> void:
	(instance.material_override as StandardMaterial3D).albedo_color = tint


func _spawn_piece(message: String) -> void:
	if not is_instance_valid(piece):
		piece = _make_section()
	var start := Vector2(10.2, -0.62)
	piece.position = _world(start)
	piece.rotation.y = 0.0
	control_point = start
	velocity = Vector2.ZERO
	drag_id = -2
	cleared_end = false
	remaining = TIME_LIMIT
	playing = true
	status.text = message
	_place_connector(false)


func _physics_process(delta: float) -> void:
	if not playing:
		return
	remaining -= delta
	if remaining <= 0.0:
		_spawn_piece("Время вышло. Секция снова на воде.")
		return
	impact_time = maxf(impact_time - delta, 0.0)
	impact_marker.visible = impact_time > 0.0
	var old := _flat(piece.position)
	control_point += CURRENT * delta
	control_point = control_point.clamp(Vector2(2.9, -15.1), Vector2(15.4, 0.3))
	velocity = velocity.lerp(((control_point - old) * 3.3).limit_length(5.1), 1.0 - exp(-delta * 5.5))
	var next := old + (velocity + CURRENT * 0.22) * delta
	var last := secured.back() as Node3D
	var forward := _forward(last)
	var offset := next - _flat(last.position)
	var progress := offset.dot(forward)
	if progress > STEP * 0.65:
		cleared_end = true

	if drag_id != -2 and velocity.length() > 0.48:
		var target := atan2(-velocity.x, -velocity.y)
		# Either end can lead. Choose the shorter turn of the hull.
		if absf(angle_difference(piece.rotation.y, target)) > PI * 0.5:
			target = wrapf(target + PI, -PI, PI)
		var damping := 3.8
		if _in_socket_lane(next) and cleared_end:
			target = last.rotation.y
			damping = 6.0
		piece.rotation.y = lerp_angle(piece.rotation.y, target, 1.0 - exp(-delta * damping))

	var push := _overlap(next, piece.rotation.y, HALF_SIZE, ISLAND, 0.0, ISLAND_HALF)
	if push.is_zero_approx():
		for fixed in secured:
			var contact := _overlap(next, piece.rotation.y, HALF_SIZE, _flat(fixed.position), fixed.rotation.y, HALF_SIZE)
			if not contact.is_zero_approx() and not (fixed == last and cleared_end
					and _in_socket_lane(next) and contact.length() < 0.18):
				push = contact
				break
	if not push.is_zero_approx():
		_on_impact(next, push)
	else:
		piece.position = _world(next)
	_place_connector(_can_dock())
	clock.text = "%02d с  ·  Секции %d/%d" % [ceili(remaining), secured.size(), COUNT]


func _in_socket_lane(point: Vector2) -> bool:
	var last := secured.back() as Node3D
	var relative := point - _flat(last.position)
	var forward := _forward(last)
	return (relative.dot(forward) >= STEP - 0.30 and relative.dot(forward) <= STEP + 1.05
			and absf(relative.cross(forward)) <= 0.63)


func _can_dock() -> bool:
	if not cleared_end or not _in_socket_lane(_flat(piece.position)):
		return false
	var last := secured.back() as Node3D
	var forward := _forward(last)
	var relative := _flat(piece.position - last.position)
	var yaw_error := absf(_forward(piece).cross(forward))
	return absf(relative.dot(forward) - STEP) <= 0.43 and yaw_error <= 0.35 and velocity.length() <= 2.0


func _place_connector(green: bool) -> void:
	var last := secured.back() as Node3D
	connector.position = _world(_flat(last.position) + _forward(last) * STEP * 0.5, 0.10)
	connector.rotation.y = last.rotation.y
	_paint(connector, GOOD if green else NEUTRAL)


func _on_impact(point: Vector2, separation: Vector2) -> void:
	var normal := separation.normalized()
	var speed := maxf(-velocity.dot(normal), 0.0)
	impact_marker.position = _world(point - normal * 1.30, 0.20)
	_paint(impact_marker, HIT)
	impact_time = 0.35
	if speed >= 3.8:
		_spawn_piece("Сильный удар. Спустили секцию заново.")
		return
	piece.position = _world(point + separation + normal * 0.04)
	velocity = velocity.bounce(normal) * 0.52
	control_point = _flat(piece.position) + normal * 0.18
	status.text = "Касание. Отведите секцию и зайдите с торца."


func _overlap(a: Vector2, yaw_a: float, size_a: Vector2, b: Vector2, yaw_b: float, size_b: Vector2) -> Vector2:
	var ax := Vector2.RIGHT.rotated(-yaw_a)
	var az := Vector2.DOWN.rotated(-yaw_a)
	var bx := Vector2.RIGHT.rotated(-yaw_b)
	var bz := Vector2.DOWN.rotated(-yaw_b)
	var shortest := INF
	var separation := Vector2.ZERO
	for axis in [ax, az, bx, bz]:
		var projection: float = (a - b).dot(axis)
		var radius_a := absf(ax.dot(axis)) * size_a.x + absf(az.dot(axis)) * size_a.y
		var radius_b := absf(bx.dot(axis)) * size_b.x + absf(bz.dot(axis)) * size_b.y
		var depth := radius_a + radius_b - absf(projection)
		if depth <= 0.0:
			return Vector2.ZERO
		if depth < shortest:
			shortest = depth
			separation = axis * depth * (-1.0 if projection < 0.0 else 1.0)
	return separation


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not reviewing:
		_close()
		get_viewport().set_input_as_handled()
		return
	if not playing:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_grab(-1, event.position)
		elif drag_id == -1:
			_release()
	elif event is InputEventMouseMotion and drag_id == -1:
		_move_pointer(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_grab(event.index, event.position)
		elif drag_id == event.index:
			_release()
	elif event is InputEventScreenDrag and drag_id == event.index:
		_move_pointer(event.position)


func _grab(index: int, screen: Vector2) -> void:
	if drag_id != -2:
		return
	var point := _pointer_world(screen)
	if point.distance_to(_flat(piece.position)) > 2.3:
		return
	drag_id = index
	pointer_last = point
	control_point = _flat(piece.position)
	if index >= 0:
		control_point += (_pointer_world(screen - Vector2(0, 28)) - point) * 0.6
	get_viewport().set_input_as_handled()


func _move_pointer(screen: Vector2) -> void:
	var point := _pointer_world(screen)
	control_point += point - pointer_last
	pointer_last = point
	get_viewport().set_input_as_handled()


func _pointer_world(screen: Vector2) -> Vector2:
	var ray := camera.project_ray_normal(screen)
	var origin := camera.project_ray_origin(screen)
	return _flat(origin + ray * ((WATER_Y - origin.y) / ray.y))


func _release() -> void:
	drag_id = -2
	get_viewport().set_input_as_handled()
	if not _can_dock():
		return
	var last := secured.back() as Node3D
	var forward := _forward(last)
	var goal := _flat(last.position) + forward * STEP
	var error := _flat(piece.position) - goal
	var yaw := angle_difference(last.rotation.y, piece.rotation.y)
	if absf(yaw) > PI * 0.5:
		yaw = wrapf(yaw + PI, -PI, PI)
	errors.append(absf(error.cross(forward)) * 0.70 + absf(error.dot(forward)) * 0.52 + absf(yaw) * 0.53)
	# Retain part of a bad approach instead of putting every deck in the same perfect spot.
	piece.position = _world(goal + error * 0.63)
	piece.rotation.y = last.rotation.y + yaw * 0.43
	secured.append(piece)
	piece = null
	if secured.size() >= COUNT:
		_check_crossing()
	else:
		_spawn_piece("Секция закреплена. Следующую ведите вокруг нового свободного торца.")


func _check_crossing() -> void:
	playing = false
	reviewing = true
	connector.hide()
	impact_marker.hide()
	exit_button.disabled = true
	clock.text = "Секции %d/%d" % [COUNT, COUNT]
	status.text = "Проверка переправы. «Урал» выезжает на настил."
	var total := 0.0
	var weakest := 0
	for i in range(errors.size()):
		total += errors[i]
		if errors[i] > errors[weakest]:
			weakest = i
	var last := secured.back() as Node3D
	var failed := total > 0.88 or absf(last.position.x - LANE) > 0.96
	truck.position = Vector3(LANE, 0.09, 8.5)
	truck.rotation = Vector3.ZERO
	review_tween = create_tween()
	review_tween.tween_property(truck, "position:z", 2.65, 1.54)
	for i in range(secured.size()):
		var section := secured[i]
		var point := section.position + Vector3(0, 0.19, 2.6)
		review_tween.tween_property(truck, "position", point, 0.86)
		if failed and i == weakest + 1:
			review_tween.parallel().tween_property(section, "rotation:z", -0.21, 0.55).set_delay(0.48)
			review_tween.tween_property(truck, "position", point + Vector3(1.28, -1.64, -1.0), 1.05)
			review_tween.parallel().tween_property(truck, "rotation", Vector3(-0.15, 0.0, -0.48), 1.05)
			break
	if not failed:
		review_tween.tween_property(truck, "position", Vector3(LANE, 0.07, -17.8), 2.0)
	await review_tween.finished
	reviewing = false
	successful = not failed
	exit_button.disabled = false
	exit_button.text = "Завершить" if successful else "Выйти"
	if successful:
		_make_crossing_walkable()
		status.text = "Переправа выдержала. «Урал» на другом берегу."
	else:
		status.text = "Грузовик провалился на слабом стыке. Попробуйте состыковать секции точнее."
		retry_button.show()


func _make_crossing_walkable() -> void:
	for section in secured:
		_add_deck_collision(section, Vector3.ZERO, Vector3(WIDTH, 0.20, STEP + 0.23))
	for z in [0.50, -12.50]:
		_add_deck_collision(board, Vector3(LANE, WATER_Y, z), Vector3(WIDTH, 0.20, 1.14))


func _add_deck_collision(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)


func _close() -> void:
	playing = false
	exists = false
	set_physics_process(false)
	set_process_unhandled_input(false)
	if not successful:
		truck.global_transform = truck_start
		board.queue_free()
	var ui := get_node_or_null("CrossingHUD")
	if ui != null:
		remove_child(ui)
		ui.queue_free()
	closed.emit(successful)


func _build_hud() -> void:
	var ui := CanvasLayer.new()
	ui.name = "CrossingHUD"
	ui.layer = 5
	add_child(ui)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 14)
	var padding := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		padding.add_theme_constant_override("margin_" + side, 11)
	var stack := VBoxContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	var heading := Label.new()
	heading.text = "Строительство переправы"
	heading.add_theme_font_size_override("font_size", 20)
	stack.add_child(heading)
	clock = Label.new()
	row.add_child(clock)
	retry_button = Button.new()
	retry_button.text = "Собрать заново"
	retry_button.pressed.connect(_reset_bridge)
	retry_button.hide()
	row.add_child(retry_button)
	exit_button = Button.new()
	exit_button.text = "Выйти"
	exit_button.pressed.connect(_close)
	row.add_child(exit_button)
	stack.add_child(row)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = clampf(get_viewport().get_visible_rect().size.x - 55.0, 245.0, 400.0)
	stack.add_child(status)
	var help := Label.new()
	help.text = "Перетащите секцию мышью или пальцем   ·   Течение →"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(help)
	padding.add_child(stack)
	panel.add_child(padding)
	ui.add_child(panel)


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _world(point: Vector2, height: float = WATER_Y) -> Vector3:
	return Vector3(point.x, height, point.y)


func _forward(section: Node3D) -> Vector2:
	return Vector2(-sin(section.rotation.y), -cos(section.rotation.y))



