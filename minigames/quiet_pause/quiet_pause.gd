extends Control

signal completed

const Board := preload("res://minigames/quiet_pause/board.gd")
const Sound := preload("res://minigames/quiet_pause/sound.gd")
const START := Vector2(5.5, 8.5)
const SOURCES := [Vector2(3.5, 2.5), Vector2(5.5, 1.5), Vector2(7.5, 3.5),
	Vector2(3.5, 5.5), Vector2(5.5, 5.5), Vector2(8.5, 8.5)]
const GOAL := 3
const HOLD := 0.72
const MARK_RADIUS := 0.95
const SPEED := 3.8
const PAPER := Color("#e8ecdF")
const MUTED := Color("#acbbb4")
const AMBER := Color("#e2ca85")

enum State { READY, SEARCHING, COMPLETE }

var _state := State.READY
var _player := START
var _source_order: Array[Vector2] = []
var _marks: Array[Vector2] = []
var _quiet := 0.0
var _pulse_timer := 0.0
var _visual_pulse := 0.0
var _feedback_time := 0.0
var _visual := false

var _board := Board.new()
var _sound := Sound.new()
var _counter: Label
var _status: Label
var _indicator: Label
var _action: Button
var _hint: Button


func _ready() -> void:
	clip_contents = true
	add_child(_sound)
	_build_ui()
	_status.text = "Остановитесь и прислушайтесь. Отметьте три источника сигнала."


func _process(delta: float) -> void:
	if _state != State.SEARCHING:
		return
	var screen := Vector2(
		float(_pressed(KEY_D, KEY_RIGHT)) - float(_pressed(KEY_A, KEY_LEFT)),
		float(_pressed(KEY_S, KEY_DOWN)) - float(_pressed(KEY_W, KEY_UP)))
	var travel := Vector2(screen.x + screen.y, screen.y - screen.x).normalized() * SPEED * delta
	var before := _player
	if screen != Vector2.ZERO:
		_move(travel)
		_quiet = 0.0
		_pulse_timer = 0.0
	else:
		_quiet = minf(_quiet + delta, HOLD)
	var listening := _quiet >= HOLD
	_feedback_time = maxf(0.0, _feedback_time - delta)
	_sound.mix(delta, listening)
	_visual_pulse = maxf(0.0, _visual_pulse - delta)
	_indicator.modulate.a = 0.55 + 0.45 * clampf(_visual_pulse / 0.25, 0.0, 1.0)
	if listening:
		_pulse_timer -= delta
		if _pulse_timer <= 0.0:
			_play_pulse()
	else:
		_indicator.text = ""
	if _feedback_time == 0.0:
		_status.text = "Слушайте и перемещайтесь. E — отметить участок." if listening else "Остановитесь, чтобы услышать сигнал."
	_board.player = _player
	_board.update_walk(_player - before, delta)
	_board.listening = _quiet / HOLD
	_board.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	match key:
		KEY_E:
			if _state == State.SEARCHING:
				_place_mark()
		KEY_H:
			_toggle_hint()
		KEY_R:
			_start_round()
		_:
			return
	get_viewport().set_input_as_handled()


func _pressed(physical: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(physical) or Input.is_physical_key_pressed(arrow)


func _move(travel: Vector2) -> void:
	var next := (_player + travel).clamp(Vector2(0.32, 0.32), Vector2(9.68, 9.68))
	var x_step := Vector2(next.x, _player.y)
	if not _board.blocked(x_step):
		_player.x = x_step.x
	var y_step := Vector2(_player.x, next.y)
	if not _board.blocked(y_step):
		_player.y = y_step.y


func _start_round() -> void:
	_source_order.assign(SOURCES)
	_source_order.shuffle()
	_player = START
	_marks.clear()
	_quiet = 0.0
	_pulse_timer = 0.0
	_feedback_time = 0.0
	_indicator.text = ""
	_state = State.SEARCHING
	_action.text = "Заново"
	_counter.text = "МЕТКИ   0 / %d" % GOAL
	_board.player = _player
	_board.update_walk(Vector2.ZERO, 0.0)
	_board.listening = 0.0
	_board.queue_redraw()
	_sound.stop()
	if not _visual:
		_sound.start()


func _play_pulse() -> void:
	var offset := _source_order[_marks.size()] - _player
	var strength := clampf(1.0 - offset.length() / 9.5, 0.0, 1.0)
	var pan := clampf((offset.x - offset.y) / 4.0, -1.0, 1.0)
	_pulse_timer = lerpf(1.65, 0.57, strength)
	_sound.pulse(pan, strength, _visual)
	if _visual:
		_visual_pulse = 0.25
		_indicator.modulate.a = 1.0
		var direction := "В центре"
		if pan < -0.15:
			direction = "Слева"
		elif pan > 0.15:
			direction = "Справа"
		_indicator.text = "%s   %d / 5" % [direction, ceili(maxf(0.01, strength) * 5.0)]


func _place_mark() -> void:
	if _feedback_time > 0.0:
		return
	if _quiet < HOLD:
		_feedback("Сначала остановитесь и прислушайтесь.", 0.9)
		return
	var target := _source_order[_marks.size()]
	if _player.distance_to(target) > MARK_RADIUS:
		_feedback("Сигнал идёт с другого участка. Пройдите немного и сравните громкость.", 1.25)
		return
	_marks.append(_player)
	_counter.text = "МЕТКИ   %d / %d" % [_marks.size(), GOAL]
	_quiet = 0.0
	_pulse_timer = 0.0
	_indicator.text = ""
	if _marks.size() == GOAL:
		_state = State.COMPLETE
		_sound.stop()
		_board.listening = 0.0
		_board.queue_redraw()
		_status.text = "Все три источника отмечены. Схема готова."
		_action.text = "Ещё раз"
		completed.emit()
	else:
		_feedback("Метка поставлена. Прислушайтесь к следующему сигналу.", 1.15)


func _feedback(message: String, seconds: float) -> void:
	_status.text = message
	_feedback_time = seconds


func _toggle_hint() -> void:
	_visual = not _visual
	_hint.text = "Режим: без звука" if _visual else "Режим: наушники"
	_indicator.text = ""
	if _visual:
		_sound.stop()
	elif _state == State.SEARCHING:
		_sound.start()
	_pulse_timer = 0.0


func _build_ui() -> void:
	var backing := ColorRect.new()
	backing.color = Color("#24241c")
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var inset := MarginContainer.new()
	add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 16)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	inset.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := _label("Пауза в шуме", 24, PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_counter = _label("МЕТКИ   0 / %d" % GOAL, 15, AMBER)
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_counter)

	column.add_child(_board)
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.marks = _marks

	var feedback := HBoxContainer.new()
	feedback.add_theme_constant_override("separation", 8)
	column.add_child(feedback)
	_status = _label("", 15, PAPER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.custom_minimum_size.y = 39
	feedback.add_child(_status)
	_indicator = _label("", 15, AMBER)
	_indicator.custom_minimum_size.x = 100
	_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	feedback.add_child(_indicator)

	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 9)
	column.add_child(bar)
	var controls := _label("WASD / стрелки — идти    E — метка", 13, MUTED)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(controls)
	_hint = _button("Режим: наушники", false)
	_hint.pressed.connect(_toggle_hint)
	bar.add_child(_hint)
	_action = _button("Начать", true)
	_action.pressed.connect(_start_round)
	bar.add_child(_action)


func _label(value: String, font_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	return item


func _button(value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(100, 34)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	var foreground := Color("#1b241e") if primary else PAPER
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, foreground)
	var colors := [AMBER, Color("#f0dc9d"), Color("#c5ad70")] if primary else [
		Color("#37382b"), Color("#4b4c37"), Color("#2d2e23")]
	var states := ["normal", "hover", "pressed"]
	for i in states.size():
		var box := StyleBoxFlat.new()
		box.bg_color = colors[i]
		box.set_corner_radius_all(3)
		box.content_margin_left = 12.0
		box.content_margin_right = 12.0
		button.add_theme_stylebox_override(states[i], box)
	return button
