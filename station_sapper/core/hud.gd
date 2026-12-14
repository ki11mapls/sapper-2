extends Control

var world: Node3D
var font: Font
const WHITE := Color(0.94, 0.94, 0.94)
const MUTED := Color(0.64, 0.64, 0.64)
const DIM := Color(0.34, 0.34, 0.34)
const INK := Color(0.075, 0.075, 0.075, 0.94)
const RED := Color(0.8, 0.35, 0.3)
var primary_rect := Rect2()
var restart_rect := Rect2()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font

func text_at(text: String, pos: Vector2, size := 16, color := WHITE) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func panel(rect: Rect2) -> void:
	draw_rect(rect, INK)
	draw_rect(rect, Color(0.4, 0.4, 0.4, 0.4), false, 1)

func paragraph(value: String, pos: Vector2, width: float, size := 15, color := MUTED, spacing := 23) -> float:
	var current := ""
	var y := pos.y
	for word in value.split(" "):
		var candidate := word if current.is_empty() else current + " " + word
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and not current.is_empty():
			text_at(current, Vector2(pos.x, y), size, color)
			y += spacing
			current = word
		else: current = candidate
	if not current.is_empty():
		text_at(current, Vector2(pos.x, y), size, color)
		y += spacing
	return y

func _draw() -> void:
	if world == null: return
	var view := get_viewport_rect().size
	var w := view.x
	var h := view.y
	panel(Rect2(24, 24, 376, 105))
	text_at("ТИХАЯ ЗЕМЛЯ", Vector2(42, 55), 24)
	text_at("ОБСЛЕДОВАНИЕ ПРОХОДА", Vector2(43, 79), 12, MUTED)
	text_at("Разметьте путь к северной радиоточке" if world.route_verification_required else "Найдите щит управления насосной", Vector2(43, 108), 15)
	panel(Rect2(w - 244, 24, 220, 67))
	text_at("ТОЧКА СБОРА  ↑" if world.route_verification_required else "ЩИТ УПРАВЛЕНИЯ", Vector2(w - 226, 51), 14)
	text_at("%d м  /  M — схема" % int(world.player.position.distance_to(world.objective_position)), Vector2(w - 226, 76), 13, MUTED)
	if world.message_time > 0:
		var notice := Rect2(24, 145, 376, 105)
		panel(notice)
		paragraph(world.message, notice.position + Vector2(16, 25), 344, 14, WHITE, 21)
	draw_tools(h)
	var context := ""
	if world.at_base(): context = "E — отдых и сохранение в опорном пункте"
	elif world.at_radio():
		context = "Удерживайте E — доложить и запросить проверку" if world.route_verification_required else "Удерживайте E — проверить щит управления"
	elif world.route_connected and world.route_verification_required: context = "Разметка дошла до точки сбора. Нужна проверка группы."
	if not context.is_empty():
		var rect := Rect2((w - 570) / 2, h - 140, 570, 56)
		panel(rect)
		text_at(context, rect.position + Vector2(18, 30), 14)
		if world.report_progress > 0: draw_rect(Rect2(rect.position + Vector2(18, 43), Vector2(534 * world.report_progress, 4)), WHITE)
	draw_rect(Rect2(0, h - 48, w, 48), INK)
	text_at("WASD  движение   SHIFT  бег   1  детектор   2  маршрут   3  опасность   ЛКМ  метка   X  убрать", Vector2(24, h - 19), 13, MUTED)
	text_at("M  схема    Q / C  поворот    Колесо  масштаб    ESC  пауза", Vector2(w - 440, h - 19), 12, MUTED)
	if world.map_open: draw_full_map(view)
	if world.briefing or world.paused or world.failed or world.completed: draw_modal(view)
	if world.flash > 0: draw_rect(Rect2(Vector2.ZERO, view), Color(1, 1, 1, world.flash))

func draw_tools(h: float) -> void:
	# Character and probe indicators only represent what the player controls.
	if not world.briefing:
		var marker: Vector2 = world.camera.unproject_position(world.player.global_position + Vector3(0, 2.3, 0))
		draw_line(marker - Vector2(5, 6), marker, WHITE, 2, true)
		draw_line(marker + Vector2(5, -6), marker, WHITE, 2, true)
		if world.probe_valid and world.active():
			var probe: Vector2 = world.camera.unproject_position(world.probe_pos + Vector3.UP * 0.1)
			draw_arc(probe, 7, 0, TAU, 24, WHITE if world.tool != 3 else RED, 1, true)
			if world.scan_on and world.signal_strength > 0.05:
				draw_arc(probe, 11, -PI / 2, -PI / 2 + TAU * world.signal_strength, 32, WHITE, 2, true)
	draw_tool_panel(h)

func draw_tool_panel(h: float) -> void:
	var p := Vector2(24, h - 182)
	panel(Rect2(p, Vector2(330, 112)))
	var title := "1 / ДЕТЕКТОР"
	if world.tool == 2: title = "2 / БЕЛАЯ МЕТКА — МАРШРУТ"
	if world.tool == 3: title = "3 / КРАСНАЯ МЕТКА — ОПАСНОСТЬ"
	text_at(title, p + Vector2(16, 26), 13, RED if world.tool == 3 else WHITE)
	if world.scan_on:
		for i in range(32):
			var lit: bool = float(i) / 32 < world.signal_strength
			draw_rect(Rect2(p + Vector2(16 + i * 9.2, 41), Vector2(6.2, 22)), WHITE if lit else Color(0.23, 0.23, 0.23))
		text_at("СИГНАЛ %03d%%" % int(world.signal_strength * 100), p + Vector2(16, 85), 14)
		text_at("Мышь — головка", p + Vector2(166, 85), 12, MUTED)
	else:
		text_at("ЛКМ — поставить   /   X — убрать", p + Vector2(16, 58), 14, MUTED)
		text_at("ПРОБЕЛ / ПКМ — временно обследовать", p + Vector2(16, 84), 12, MUTED)

func map_pos(pos: Vector3, rect: Rect2) -> Vector2:
	return rect.position + (Vector2(pos.x,pos.z)-map_bounds.position) / map_bounds.size * rect.size

func map_rect(area: Rect2, rect: Rect2) -> Rect2:
	return Rect2(map_pos(Vector3(area.position.x, 0, area.position.y), rect), area.size / map_bounds.size * rect.size)

var map_bounds := Rect2(-90,-82,180,164)
var map_paths: Array[PackedVector3Array] = []
var map_water := PackedVector3Array()

func draw_map(rect: Rect2, destination_label := "", show_goal := true) -> void:
	draw_rect(rect, Color(0.13, 0.13, 0.13))
	for sector in world.sectors:
		var area := map_rect(sector.rect, rect)
		draw_rect(area, Color(0.18, 0.18, 0.18))
		draw_rect(area, DIM, false, 1)
	if not map_water.is_empty():
		var shore := PackedVector2Array()
		for p in map_water: shore.append(map_pos(p,rect))
		draw_colored_polygon(shore,Color("#263638"))
	for i in map_paths.size():
		var path := PackedVector2Array()
		for p in map_paths[i]:
			path.append(map_pos(Vector3(p.x,0,clampf(p.z,map_bounds.position.y,map_bounds.end.y)),rect))
		draw_polyline(path,Color("#756e5b"),2.0 if i==3 else 3.5,true)
	for footprint in world.footprints: draw_rect(map_rect(footprint.rect, rect), Color(0.36, 0.36, 0.36))
	for cell: Vector2i in world.surveyed:
		var value: Vector2 = world.surveyed[cell]
		if value.y < 0.8: continue
		var pos := map_pos(Vector3(cell.x - 0.5, 0, cell.y - 0.5), rect)
		draw_rect(Rect2(pos, rect.size / map_bounds.size), Color(0.48, 0.48, 0.48))
	for link in world.links:
		draw_line(map_pos(world.markers[link.a].pos, rect), map_pos(world.markers[link.b].pos, rect), WHITE, 1, true)
	for marker in world.markers:
		var p := map_pos(marker.pos, rect)
		if marker.kind == "route": draw_circle(p, 3, WHITE)
		else:
			draw_line(p - Vector2(3, 3), p + Vector2(3, 3), RED, 2, true)
			draw_line(p - Vector2(-3, 3), p + Vector2(-3, 3), RED, 2, true)
	if world.show_automatic_target_markers:
		for target in world.targets:
			if target.found:
				var p := map_pos(target.pos, rect)
				draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), MUTED, false, 1)
	for sector in world.sectors:
		var p := map_pos(Vector3(sector.center.x, 0, sector.center.y), rect)
		text_at(sector.id + " / " + sector.title, p + Vector2(-40, 4), 11, MUTED)
	var start := map_pos(world.spawn_position, rect)
	draw_rect(Rect2(start - Vector2(6, 4), Vector2(12, 8)), WHITE, false, 1)
	text_at("ОПОРНЫЙ ПУНКТ", start + Vector2(-42, 21), 10)
	if show_goal:
		var destination := map_pos(world.objective_position, rect)
		draw_rect(Rect2(destination - Vector2(6, 4), Vector2(12, 8)), WHITE, false, 2)
		text_at(destination_label if destination_label else ("РАДИО / СБОР" if world.route_verification_required else "ЩИТ"), destination + Vector2(12, 5), 11)
	var player := map_pos(world.player.position, rect)
	draw_circle(player, 4, WHITE)
	draw_arc(player, 7, 0, TAU, 24, WHITE, 1, true)

func draw_full_map(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, 0.72))
	var size := Vector2(minf(1120, view.x - 60), minf(760, view.y - 60))
	var p := (view - size) / 2
	panel(Rect2(p, size))
	text_at("СХЕМА ОБСЛЕДОВАНИЯ", p + Vector2(28, 42), 25)
	text_at("СЕВЕР ↑", p + Vector2(size.x - 125, 40), 13, MUTED)
	draw_map(Rect2(p + Vector2(28, 65), Vector2(size.x - 335, size.y - 106)))
	var side := p + Vector2(size.x - 280, 90)
	text_at("ЗАДАНИЕ", side, 14)
	var objective_text := "Обследуйте и обозначьте пеший проход от опорного пункта до северной точки сбора. У радио доложите группе и запросите проверку."
	if not world.route_verification_required: objective_text = "Осмотрите территорию и подойдите к щиту во дворе насосной. Удерживайте E у щита."
	paragraph(objective_text, side + Vector2(0, 30), 250, 14)
	text_at("УСЛОВНЫЕ ОБОЗНАЧЕНИЯ", side + Vector2(0, 180), 12)
	var instructions := ["Белые точки и трос — маршрут", "Красный крест — опасность", "Серый квадрат — найденный сигнал", "Светлая полоса — след обследования", "", "Сигнал не определяет тип предмета.", "Тишина не гарантирует безопасность.", "Трос показывает связь меток.", "Проход подтверждается после доклада."]
	if not world.show_automatic_target_markers: instructions.remove_at(2)
	if not world.route_verification_required: instructions.pop_back()
	for i in range(instructions.size()): text_at(instructions[i], side + Vector2(0, 207 + i * 25), 12, RED if i == 1 else MUTED)
	text_at("Маршрутных меток: %d" % world.marker_count("route"), side + Vector2(0, size.y - 200), 15)
	text_at("Метки опасности: %d" % world.marker_count("danger"), side + Vector2(0, size.y - 174), 15)
	text_at("M / TAB / ESC — закрыть", p + Vector2(28, size.y - 18), 13, MUTED)

func draw_modal(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, 0.76))
	var size := Vector2(660, 570 if world.briefing else 460)
	var rect := Rect2((view - size) / 2, size)
	panel(rect)
	var p := rect.position + Vector2(32, 46)
	var title := "ПАУЗА"
	var body := "Обследуйте местность, обозначьте проход и доложите у северной радиоточки. Отдых в опорном пункте сохраняет результаты."
	if not world.route_verification_required: body = "Осмотрите насосную и проверьте щит управления. Отдых в опорном пункте сохраняет результаты."
	var button := "ПРОДОЛЖИТЬ / ESC"
	if world.briefing:
		title = "ТИХАЯ ЗЕМЛЯ"
		body = "Первое обследование. Нужно подготовить пеший проход к северной точке сбора. Самостоятельное обезвреживание в этом выезде не предусмотрено. После доклада группа проверит обозначенный маршрут."
		button = "ПРИНЯТЬ ЗАДАНИЕ / ENTER" if world.route_verification_required else "НАЧАТЬ ОБСЛЕДОВАНИЕ / ENTER"
		if not world.route_verification_required: body = "Насосная станция. До щита управления во дворе можно добраться по подъездной дороге. Для обследования используйте детектор и метки."
	elif world.failed:
		title = "ПРОБУЖДЕНИЕ В ОПОРНОМ ПУНКТЕ"
		body = "Короткий хлопок. Белая вспышка. Вы просыпаетесь в опорном пункте. Результаты после последнего отдыха будут потеряны; сохранённая разметка и обследование останутся."
		if not world.route_verification_required:
			title = "СРАБОТАЛА МИНА"
			body = "Вы погибли и вернётесь к опорному пункту. Сохранённая разметка и результаты обследования восстановятся."
		button = "ПРОСНУТЬСЯ / ENTER / R"
	elif world.completed:
		title = "ПРОХОД ПОДТВЕРЖДЁН"
		body = "Группа проверила обозначенный маршрут к точке сбора. Проход принят, эвакуация разрешена. Опасности за пределами прохода остаются на местности."
		if not world.route_verification_required:
			title = "ЩИТ ПРОВЕРЕН"
			body = "Щит управления насосной проверен. Результат сохранён."
		button = "НОВОЕ ОБСЛЕДОВАНИЕ"
	elif not world.report_result.is_empty():
		title = "ОТВЕТ ГРУППЫ"
		body = world.report_result
	text_at(title, p, 24 if world.failed else 29)
	paragraph(body, p + Vector2(0, 40), 595, 15, MUTED, 24)
	if world.briefing:
		var rows := ["WASD — движение. Мышь — направление и вынос головки.", "1 — детектор. Прислушивайтесь и обследуйте землю впереди.", "2 — белая метка маршрута. 3 — красная метка опасности.", "ЛКМ — поставить выбранную метку. X — убрать метку.", "Метки маршрута соединяются до 8 м, если нет препятствия.", "ПРОБЕЛ / ПКМ — обследовать при выбранной метке.", "E — отдых на базе; удерживать E — доклад у северного радио.", "Металлический мусор тоже даёт сигнал. Осматривайте грунт."]
		if not world.route_verification_required: rows[6] = "E — отдых на базе. Удерживайте E у щита для проверки."
		for i in range(rows.size()): text_at(rows[i], p + Vector2(0, 170 + i * 26), 14, WHITE if i < 4 else MUTED)
	else:
		text_at("Маршрут: %d меток  /  Опасность: %d меток" % [world.marker_count("route"), world.marker_count("danger")], p + Vector2(0, 165), 15)
		text_at("Время обследования: %02d:%02d" % [int(world.elapsed) / 60, int(world.elapsed) % 60], p + Vector2(0, 195), 14, MUTED)
	primary_rect = Rect2(rect.position + Vector2(32, size.y - 128), Vector2(596, 48))
	restart_rect = Rect2(rect.position + Vector2(32, size.y - 64), Vector2(596, 36))
	draw_rect(primary_rect, WHITE)
	text_at(button, primary_rect.position + Vector2(18, 31), 14, Color(0.1, 0.1, 0.1))
	if not world.briefing and not world.completed:
		draw_rect(restart_rect, DIM, false, 1)
		text_at("НОВОЕ ОБСЛЕДОВАНИЕ С НАЧАЛА", restart_rect.position + Vector2(18, 25), 12, MUTED)

func _input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	if not (world.briefing or world.paused or world.failed or world.completed): return
	if primary_rect.has_point(event.position):
		if world.failed:
			if world.wake_delay <= 0: world.wake_from_nightmare()
		elif world.completed: world.new_mission()
		elif world.briefing: world.briefing = false
		else:
			world.paused = false
			world.report_result = ""
		get_viewport().set_input_as_handled()
	elif restart_rect.has_point(event.position) and not world.briefing and not world.completed:
		world.new_mission()
		get_viewport().set_input_as_handled()
