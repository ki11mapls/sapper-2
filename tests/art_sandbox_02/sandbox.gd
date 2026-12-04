extends Control
## Test harness only. Production game files are neither patched nor saved.
const OUT = "res://art/production/sandbox_02/screenshots/"
const SOURCE_DATA = "res://assets/art_tests/sandbox_02/character-metadata.json"
const ZOOMS = [1.0, 1.25, 1.5, 2.0]
const FOOT_OFFSET = Vector2(0, 5)
const START = Vector2(420, 1000)
var viewport: SubViewport
var world: FieldWorld
var actor: Sprite2D
var display: TextureRect
var panel: PanelContainer
var info: Label
var caption: Label
var variants: Array
var variant_index = 0
var density = 1
var zoom_index = 0
var ambient = 1.0
var contrast = 1.0
var local_light = 0.0
var capturing = false
var legacy = false
var sliders: Dictionary = {}
var selectors: Dictionary = {}
var captures: Array = []

func _ready() -> void:
	get_window().content_scale_size = Vector2i(1280, 720)
	get_window().size = Vector2i(1280, 720)
	variants = JSON.parse_string(FileAccess.get_file_as_string(SOURCE_DATA)).variants
	viewport = SubViewport.new()
	viewport.size = Vector2i(640, 360)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(viewport)
	WorldState.SAVE_PATH = "user://sandbox02_never_saved.json"
	var state = WorldState.new()
	state.reset(false)
	var detector = MetalDetector.new()
	detector.state = state
	viewport.add_child(detector)
	detector.set_process(false)
	world = load(world_scene_path()).instantiate()
	viewport.add_child(world)
	world.setup(state, false, detector)
	world.set_process(false)
	world.time = 5.0
	world.player.set_physics_process(false)
	world.player.heading = Vector2.DOWN
	world.player.position = START
	world.player.frozen = true
	world.light.shader = load("res://tests/art_sandbox_02/lighting.gdshader")
	actor = Sprite2D.new()
	actor.centered = false
	actor.z_index = 5
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material = ShaderMaterial.new()
	material.shader = load("res://tests/art_sandbox_02/character.gdshader")
	actor.material = material
	world.add_child(actor)
	var overlay = CanvasLayer.new()
	overlay.layer = 10
	viewport.add_child(overlay)
	caption = Label.new()
	caption.position = Vector2(5, 5)
	caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	caption.add_theme_constant_override("shadow_offset_x", 1)
	caption.add_theme_constant_override("shadow_offset_y", 1)
	overlay.add_child(caption)
	display = TextureRect.new()
	display.texture = viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(display)
	build_ui()
	apply_settings()
	if "--capture-sandbox" in OS.get_cmdline_user_args():
		capture_all.call_deferred()

func world_scene_path() -> String:
	return "res://scenes/swamp_operation.tscn"

func build_ui() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(12, 104)
	panel.custom_minimum_size = Vector2(278, 0)
	panel.size = Vector2(282, 600)
	add_child(panel)
	var margin = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 9)
	scroll.add_child(box)
	var title = Label.new()
	title.text = "ART SANDBOX 02 / EXPERIMENT"
	box.add_child(title)
	add_select(box, "Source canvas (equal body size)", ["48 x 48", "64 x 64", "96 x 96", "128 x 128"], func(i): variant_index = i; apply_settings())
	add_select(box, "Internal resolution / same coverage", ["640 x 360", "1280 x 720"], func(i): density = i + 1; apply_settings())
	add_select(box, "Camera zoom", ["1.00x", "1.25x", "1.50x", "2.00x"], func(i): zoom_index = i; apply_settings())
	add_slider(box, "Ambient", 0.2, 1.8, ambient, func(v): ambient = v; apply_settings())
	add_slider(box, "Contrast", 0.6, 1.6, contrast, func(v): contrast = v; apply_settings())
	add_slider(box, "Character light", 0.0, 1.5, local_light, func(v): local_light = v; apply_settings())
	var row = HBoxContainer.new()
	box.add_child(row)
	for name in ["Prototype", "Moody", "Readable"]:
		var button = Button.new()
		button.text = name
		button.pressed.connect(func(): set_preset(name))
		row.add_child(button)
	var alpha_toggle = CheckButton.new()
	alpha_toggle.text = "Binary alpha (display only)"
	alpha_toggle.button_pressed = true
	alpha_toggle.toggled.connect(func(on): actor.material.set_shader_parameter("binary_alpha", on))
	box.add_child(alpha_toggle)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 13)
	box.add_child(info)
	var help = Label.new()
	help.text = "1-4 canvas | F internal | Z zoom\nTab current/candidate | L flashlight\nWASD move | R reset | H hide panel\nC capture | Esc exit\nPrototype environment; final art pending"
	help.add_theme_font_size_override("font_size", 13)
	box.add_child(help)

func add_select(box: VBoxContainer, title: String, choices: Array, callback: Callable) -> void:
	var label = Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 13)
	box.add_child(label)
	var choice = OptionButton.new()
	for item in choices:
		choice.add_item(item)
	choice.item_selected.connect(callback)
	box.add_child(choice)
	selectors[title] = choice

func add_slider(box: VBoxContainer, title: String, low: float, high: float, value: float, callback: Callable) -> void:
	var label = Label.new()
	label.text = title
	box.add_child(label)
	var slider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	slider.value_changed.connect(callback)
	box.add_child(slider)
	sliders[title] = slider

func set_preset(name: String) -> void:
	var values: Vector3 = {"Prototype": Vector3(1.0, 1.0, 0.0), "Moody": Vector3(0.75, 1.12, 0.25), "Readable": Vector3(1.15, 1.03, 0.5)}[name]
	ambient = values.x
	contrast = values.y
	local_light = values.z
	sliders.Ambient.set_value_no_signal(ambient)
	sliders.Contrast.set_value_no_signal(contrast)
	sliders["Character light"].set_value_no_signal(local_light)
	apply_settings()

func apply_settings() -> void:
	if not is_instance_valid(world):
		return
	viewport.size = Vector2i(640, 360) * density
	world.camera.zoom = Vector2.ONE * float(density) * ZOOMS[zoom_index]
	world.camera.position = world.player.position.round()
	world.camera.reset_smoothing()
	var data: Dictionary = variants[variant_index]
	actor.texture = load(data.path)
	actor.offset = -Vector2(data.pivot[0], data.pivot[1])
	actor.scale = Vector2(data.scale_xy_for_equal_body[0], data.scale_xy_for_equal_body[1])
	actor.position = world.player.position.round() + FOOT_OFFSET
	actor.visible = not legacy
	world.player.visible = legacy
	world._process(0.0)
	for child in world.get_children():
		if child is CanvasLayer:
			for overlay in child.get_children():
				if overlay is ColorRect:
					overlay.size = Vector2(viewport.size)
	world.camera.force_update_scroll()
	world.light.set_shader_parameter("ambient_gain", ambient)
	world.light.set_shader_parameter("contrast_gain", contrast)
	world.light.set_shader_parameter("character_gain", local_light)
	world.light.set_shader_parameter("world_extent", Vector2(640, 360) / ZOOMS[zoom_index])
	# FieldWorld's original method assumes 640x360; use actual screen coordinates here.
	world.light.set_shader_parameter("operator_position", (world.get_viewport_transform() * world.player.position) / Vector2(viewport.size))
	caption.scale = Vector2.ONE * density
	caption.position = Vector2(5, 5) * density
	caption.add_theme_font_size_override("font_size", 10)
	caption.text = "ART SANDBOX 02 / PROTOTYPE ENVIRONMENT / NOT APPROVED\n%s | source %dpx | internal %dx%d | zoom %.2fx\nbody 33 x 46.5 world | ambient %.2f | contrast %.2f | local %.2f" % ["CURRENT" if legacy else "CANDIDATE 001", data.size, viewport.size.x, viewport.size.y, ZOOMS[zoom_index], ambient, contrast, local_light]
	if is_instance_valid(info):
		selectors["Source canvas (equal body size)"].select(variant_index)
		selectors["Internal resolution / same coverage"].select(density-1)
		selectors["Camera zoom"].select(zoom_index)
		info.text = "Body: 33 x 46.5 world units\nScreen height at 720p: %.1f px\nWorld coverage: %.0f x %.0f\nNo fixed color-count limit" % [93.0*ZOOMS[zoom_index], 640.0/ZOOMS[zoom_index], 360.0/ZOOMS[zoom_index]]

func _process(delta: float) -> void:
	if capturing or not is_instance_valid(world):
		return
	var motion = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if motion != Vector2.ZERO:
		var target = world.player.position + motion.normalized() * delta * 80
		if world.traversable(target):
			world.player.position = target
			apply_settings()

func _unhandled_key_input(event: InputEvent) -> void:
	if capturing or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1, KEY_2, KEY_3, KEY_4: variant_index = event.physical_keycode - KEY_1
		KEY_F: density = 3 - density
		KEY_Z: zoom_index = (zoom_index + 1) % ZOOMS.size()
		KEY_TAB: legacy = not legacy
		KEY_L: world.state.data.lamp = not world.state.data.lamp
		KEY_R: world.player.position = START
		KEY_H: panel.visible = not panel.visible
		KEY_C: capture_frame("manual_%d" % Time.get_ticks_msec()); return
		KEY_ESCAPE: get_tree().quit(); return
	apply_settings()

func capture_frame(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = viewport.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	assert(image.save_png(OUT + name + ".png") == OK)
	var data: Dictionary = variants[variant_index]
	captures.append({"file": name+".png", "source": data.size, "internal": [viewport.size.x, viewport.size.y], "zoom": ZOOMS[zoom_index], "body_world": [33.0,46.5], "coverage_world": [640.0/ZOOMS[zoom_index],360.0/ZOOMS[zoom_index]], "ambient": ambient,"contrast":contrast,"local":local_light})
	print("SANDBOX_CAPTURE ", name, " ", image.get_size())

func capture_all() -> void:
	capturing = true
	panel.visible = false
	for d in [1, 2]:
		density = d
		for i in range(4):
			variant_index = i
			apply_settings()
			await capture_frame("body_%d_internal_%d" % [variants[i].size, d*640])
	variant_index = 3
	for i in range(4):
		zoom_index = i
		apply_settings()
		await capture_frame("camera_%d" % i)
	zoom_index = 0
	for name in ["Prototype", "Moody", "Readable"]:
		set_preset(name)
		await capture_frame("light_" + name.to_lower())
	set_preset("Readable")
	panel.visible = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(OUT + "sandbox_controls.png") == OK)
	# Godot assembles true render crops at the same final display size (1280x720).
	await detail_sheet(1, "comparison_640_detail")
	await detail_sheet(2, "comparison_1280_detail")
	await resolution_sheet()
	var file = FileAccess.open(OUT + "capture-settings.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(captures, "\t"))
	check_settings()
	print("ART_SANDBOX_02_COMPLETE")
	get_tree().quit()

func detail_sheet(d: int, name: String) -> void:
	var sheet = Image.create(1280, 360, false, Image.FORMAT_RGBA8)
	for i in range(4):
		var image = Image.load_from_file(OUT + "body_%d_internal_%d.png" % [variants[i].size, d*640])
		if d == 1:
			image.resize(1280,720,Image.INTERPOLATE_NEAREST)
		# 160x160 display pixels around body, enlarged 2x only for inspection.
		var crop = image.get_region(Rect2i(560,256,160,160))
		crop.resize(320,320,Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(crop,Rect2i(0,0,320,320),Vector2i(i*320,40))
	await labeled_sheet(sheet, ["48px source", "64px source", "96px source", "128px source"], 320, name)

func resolution_sheet() -> void:
	var sheet = Image.create(1280,720,false,Image.FORMAT_RGBA8)
	for i in range(2):
		var image = Image.load_from_file(OUT+"body_128_internal_%d.png" % ((i+1)*640))
		if i == 0:
			image.resize(1280,720,Image.INTERPOLATE_NEAREST)
		var crop = image.get_region(Rect2i(480,160,320,320))
		crop.resize(640,640,Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(crop,Rect2i(0,0,640,640),Vector2i(i*640,80))
	await labeled_sheet(sheet, ["640x360 internal / displayed 2x", "1280x720 internal / displayed 1x"], 640, "comparison_internal_detail")

func labeled_sheet(image: Image, names: Array, step: int, name: String) -> void:
	var overlay = Control.new()
	overlay.z_index = 100
	add_child(overlay)
	var backdrop = ColorRect.new()
	backdrop.color = Color("111911")
	backdrop.size = Vector2(1280,720)
	overlay.add_child(backdrop)
	var picture = TextureRect.new()
	picture.texture = ImageTexture.create_from_image(image)
	picture.size = Vector2(image.get_size())
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.add_child(picture)
	for i in range(names.size()):
		var text = Label.new()
		text.text = names[i]
		text.position = Vector2(i*step+10,8)
		text.add_theme_font_size_override("font_size",18)
		overlay.add_child(text)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame = get_viewport().get_texture().get_image().get_region(Rect2i(Vector2i.ZERO,image.get_size()))
	assert(frame.save_png(OUT+name+".png") == OK)
	overlay.free()

func check_settings() -> void:
	for data in variants:
		var box: Array = data.opaque_bbox_exclusive
		assert(is_equal_approx((box[2]-box[0])*data.scale_xy_for_equal_body[0], 33.0))
		assert(is_equal_approx((box[3]-box[1])*data.scale_xy_for_equal_body[1], 46.5))
	for d in [1,2]:
		density = d
		apply_settings()
		assert(viewport.size == Vector2i(640,360)*d)
		assert(world.camera.zoom == Vector2.ONE*d)
	var value: float = sliders.Ambient.value
	sliders.Ambient.value = 0.9
	assert(is_equal_approx(ambient, 0.9))
	sliders.Ambient.value = value
	assert(world.light.get_shader_parameter("contrast_gain") == contrast)
	assert(world.light.get_shader_parameter("character_gain") == local_light)
	print("SANDBOX_CHECKS_OK: equal body, equal coverage, internal resolutions, lighting sliders")
