extends CanvasLayer

const FX = preload("res://addons/pp_magic/compositor_effects/fancy_kuwahara/fancy_kuwahara.gd")
const NAMES = ["00 Original","01 Subtle","02 Painterly","03 Oil Painting","04 Disco Inspired","05 Extreme"]
const KEYS = ["kuwahara_radius","sharpness","hardness","alpha","depth_scale","min_radius","sigma","blend"]
const VALUES = [
	[], [2,4,5,2,1,1,1,.55], [4,7,9,.55,1,2,1.5,.74], [6,6,8,.32,1,2,2.5,.76],
	[6,10,10,.19,1,2,1.5,.85], [10,5,6,.27,1,3,3,.86]
]
var fx = FX.new()
var index := 0
var last := 2
@onready var level = get_parent()

func _ready():
	start.call_deferred()

func start():
	if RenderingServer.get_rendering_device() == null:
		push_error("Visual Style Lab requires --rendering-method forward_plus")
		return
	var camera: Camera3D = level.camera
	var base: Compositor = camera.compositor
	if not base:
		base = level.get_node("WorldEnvironment").compositor
	var stack := Compositor.new()
	if base:
		stack.compositor_effects = base.compositor_effects.duplicate()
	fx.enabled = false
	var effects := stack.compositor_effects
	effects.append(fx)
	stack.compositor_effects = effects
	camera.compositor = stack
	build_panel()
	select(2)
	if OS.get_cmdline_user_args().size() and OS.get_cmdline_user_args()[0] in ["motion","capture","bench"]:
		var runner = preload("res://station_sapper/style_lab/test.gd").new()
		await runner.run(self)

func select(i):
	index = wrapi(i,0,NAMES.size())
	fx.enabled = index != 0
	if index:
		last = index
		for k in KEYS.size():
			fx.set(KEYS[k],VALUES[index][k])
	refresh()


const CUSTOM = "user://ppmagic.cfg"
const LIMITS = [[1,30,1],[1,15,.5],[0,10,.1],[.01,5,.01],[0,10,.01],[1,30,1],[.5,10,.1],[0,1,.01]]
var panel := PanelContainer.new()
var title := Label.new()
var stats := Label.new()
var note := Label.new()
var sliders := []
var numbers := []


func build_panel():
	add_child(panel)
	panel.hide()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -20
	panel.offset_left = -20
	panel.offset_top = 20
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101b20f7")
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel",style)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation",8)
	title.modulate = Color("f6cc85")
	box.add_child(title)
	box.add_child(stats)
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for i in KEYS.size():
		var label := Label.new()
		label.text = KEYS[i] if i != 7 else "blend (Lab)"
		if i == 3:
			label.text = "alpha · anisotropy"
		grid.add_child(label)
		var slider := HSlider.new()
		slider.custom_minimum_size = Vector2(136,26)
		slider.min_value = LIMITS[i][0]
		slider.max_value = LIMITS[i][1]
		slider.step = LIMITS[i][2]
		slider.value_changed.connect(change.bind(i))
		grid.add_child(slider)
		sliders.append(slider)
		var value := Label.new()
		value.custom_minimum_size.x = 52
		grid.add_child(value)
		numbers.append(value)
	var row := HBoxContainer.new()
	box.add_child(row)
	var actions := {"Сброс":reset,"Сохранить":save_custom,"Загрузить":load_custom}
	for action in actions:
		var button := Button.new()
		button.text = action
		button.pressed.connect(actions[action])
		row.add_child(button)
	box.add_child(note)
	var help := Label.new()
	help.text = "F6 эффект   F7 / F8 выбор   F9 панель   F11 PNG"
	help.add_theme_font_size_override("font_size",14)
	box.add_child(help)

func refresh():
	title.text = "Visual Style Lab    ·    " + NAMES[index] + ("   ON" if fx.enabled else "   OFF")
	for i in KEYS.size():
		sliders[i].editable = index != 0
		sliders[i].set_value_no_signal(fx.get(KEYS[i]))
		numbers[i].text = "%.2f" % fx.get(KEYS[i]) if index else "—"
	note.text = ""

func change(value,i):
	fx.set(KEYS[i],int(value) if i in [0,5] else value)
	numbers[i].text = "%.2f" % value
	note.text = "Изменено"

func reset():
	select(index)

func save_custom():
	if not index:
		note.text = "Сначала выберите эффект"
		return
	var cfg := ConfigFile.new()
	cfg.set_value("lab","base",index)
	for key in KEYS:
		cfg.set_value("lab",key,fx.get(key))
	note.text = "Сохранено в " + CUSTOM if cfg.save(CUSTOM) == OK else "Ошибка записи"

func load_custom():
	var cfg := ConfigFile.new()
	if cfg.load(CUSTOM) != OK:
		note.text = "Нет сохранённого пресета"
		return
	select(clampi(cfg.get_value("lab","base",2),1,5))
	for i in KEYS.size():
		sliders[i].value = cfg.get_value("lab",KEYS[i],fx.get(KEYS[i]))
	refresh()
	note.text = "Пользовательский пресет"

var frames := 0
var started := 0

func _process(_delta):
	if not panel.visible:
		frames = 0
		return
	var now := Time.get_ticks_usec()
	if frames == 0:
		started = now
	frames += 1
	var ms := (now-started)/1000.0
	if ms >= 250:
		var average := ms/(frames-1)
		stats.text = "%.1f FPS    ·    %.2f ms" % [1000.0/average,average]
		frames = 0

func _input(event):
	if not panel.is_inside_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode if event.keycode else event.physical_keycode:
		KEY_F6:
			index = 0 if index else last
			fx.enabled = index != 0
			refresh()
		KEY_F7: select(index+1)
		KEY_F8: select(index-1)
		KEY_F9:
			panel.visible = not panel.visible
			if not panel.visible:
				get_viewport().gui_release_focus()
		KEY_F11: screenshot()
		_: return
	get_viewport().set_input_as_handled()

func screenshot():
	await RenderingServer.frame_post_draw
	var path := "user://style_%d_%d.png" % [index,Time.get_ticks_usec()]
	var result := get_viewport().get_texture().get_image().save_png(path)
	note.text = path if result == OK else error_string(result)
	print(ProjectSettings.globalize_path(path)," ",error_string(result))
