extends Node2D
## Isolated art review. Uses the existing swamp renderer and lighting unchanged.
const OUT = "res://art/production/direction_002/screenshots/"
const BASE = "res://assets/art_tests/direction_002/"
const VARIANTS = ["original_359", "adaptive_16", "adaptive_24", "directed_16"]
const NAMES = ["Original / 359 RGB", "Adaptive / 16 RGB", "Adaptive / 24 RGB", "Directed / 14 RGB"]
const SCALES = [0.75, 1.0, 1.25, 1.5]
const ANCHOR = Vector2(420, 1000)
const FOOT_OFFSET = Vector2(0, 5) # Legacy atlas bbox ends 5 px below collision origin.
var world: FieldWorld
var candidate: Sprite2D
var variant = 0
var scale_index = 1
var current = false
var layout = 0 # single / scale lineup / palette lineup
var lineup: Array[Node2D] = []
var hud: Label
var tags: Array[Label] = []
var capturing = false
var capture_mode = false
var textures: Array[Texture2D] = []

func _ready() -> void:
	capture_mode = "--capture-review" in OS.get_cmdline_user_args()
	WorldState.SAVE_PATH = "user://art_review_never_saved.json"
	var state = WorldState.new()
	state.reset(false)
	var detector = MetalDetector.new()
	detector.state = state
	add_child(detector)
	detector.set_process(false)
	world = load("res://scenes/swamp_operation.tscn").instantiate()
	add_child(world)
	world.setup(state, false, detector)
	world.set_process(false)
	world.time = 5.0
	world.player.set_physics_process(false)
	world.player.frozen = true
	world.player.heading = Vector2.DOWN
	world.player.elapsed = 0.0
	world.player.position = ANCHOR
	world.player.held_item = -1
	for key in VARIANTS:
		textures.append(load(BASE + key + ".png"))
	candidate = make_sprite(textures[0], ANCHOR, 1.0)
	var overlay = CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	var top = ColorRect.new()
	top.color = Color(0.035, 0.055, 0.04, 0.92)
	top.size = Vector2(640, 42)
	overlay.add_child(top)
	hud = make_label(overlay, Vector2(10, 5), 11)
	var help = make_label(overlay, Vector2(10, 330), 10)
	help.text = "1 current | 2 candidate | Tab switch | V palette | +/- scale | G lineup\nL flashlight | WASD move | R reset | C screenshot | Esc quit (review only)"
	for i in range(5):
		tags.append(make_label(overlay, Vector2.ZERO, 10))
	apply_view()
	if capture_mode:
		capture_all.call_deferred()

func make_label(parent: Node, pos: Vector2, size: int) -> Label:
	var result = Label.new()
	result.position = pos
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", Color("e0dfba"))
	result.add_theme_color_override("font_shadow_color", Color.BLACK)
	result.add_theme_constant_override("shadow_offset_x", 1)
	result.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(result)
	return result

func make_sprite(texture: Texture2D, pos: Vector2, factor: float) -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.offset = Vector2(-24, -39)
	sprite.position = pos + FOOT_OFFSET
	sprite.scale = Vector2.ONE * factor
	sprite.z_index = 5
	world.add_child(sprite)
	return sprite

func apply_view() -> void:
	for node in lineup:
		node.free()
	lineup.clear()
	for tag in tags:
		tag.visible = false
	world.player.visible = current and layout == 0
	candidate.visible = not current and layout == 0
	candidate.position = world.player.position + FOOT_OFFSET
	candidate.texture = textures[variant]
	candidate.scale = Vector2.ONE * SCALES[scale_index]
	world.camera.position = world.player.position.round()
	world.camera.reset_smoothing()
	if layout > 0:
		world.player.position = ANCHOR
		world.camera.position = ANCHOR
		var legacy = PlayerController.new()
		world.add_child(legacy)
		legacy.position = ANCHOR + Vector2(-200, 0)
		legacy.set_physics_process(false)
		legacy.heading = Vector2.DOWN
		lineup.append(legacy)
		tags[0].text = "CURRENT"
		tags[0].position = Vector2(94, 194)
		tags[0].visible = true
		for i in range(4):
			var factor: float = SCALES[i] if layout == 1 else 1.0
			var tex: Texture2D = textures[variant] if layout == 1 else textures[i]
			lineup.append(make_sprite(tex, ANCHOR + Vector2(-100 + i * 100, 0), factor))
			tags[i+1].text = ("%.2fx" % factor) if layout == 1 else ["359 RGB", "16 RGB", "24 RGB", "14 RGB"][i]
			tags[i+1].position = Vector2(194 + i * 100, 194)
			tags[i+1].visible = true
	update_light()
	var mode = "CURRENT prototype" if current else "001 / %s / %.2fx" % [NAMES[variant], SCALES[scale_index]]
	if layout == 1:
		mode = "SCALE LINEUP / " + NAMES[variant]
	elif layout == 2:
		mode = "PALETTE LINEUP / candidate 001 at 1.00x"
	hud.text = "BUSHWHACKER / top-down 3/4 / ART REVIEW ONLY\n" + mode + (" / lamp ON" if world.state.data.lamp else " / lamp OFF")

func update_light() -> void:
	# Existing world method updates the original shader and camera. dt=0 fixes weather time.
	world._process(0.0)
	if layout > 0:
		world.light.set_shader_parameter("operator_position", Vector2(0.5, 0.5))
	world.queue_redraw()

func _process(delta: float) -> void:
	if capturing or layout != 0:
		return
	var direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	direction += Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if direction != Vector2.ZERO:
		var target = world.player.position + direction.normalized() * 80.0 * delta
		if world.traversable(target):
			world.player.position = target
			candidate.position = world.player.position.round() + FOOT_OFFSET
			world.camera.position = world.player.position.round()
			update_light()

func _unhandled_key_input(event: InputEvent) -> void:
	if capturing or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1: current = true; layout = 0
		KEY_2: current = false; layout = 0
		KEY_TAB: current = not current; layout = 0
		KEY_V: variant = (variant + 1) % textures.size()
		KEY_EQUAL, KEY_KP_ADD: scale_index = mini(scale_index+1, 3)
		KEY_MINUS, KEY_KP_SUBTRACT: scale_index = maxi(scale_index-1, 0)
		KEY_G: layout = (layout + 1) % 3
		KEY_L: world.state.data.lamp = not world.state.data.lamp
		KEY_R: world.player.position = ANCHOR
		KEY_C: capture("manual_%d" % Time.get_ticks_msec()); return
		KEY_ESCAPE: get_tree().quit(); return
	apply_view()

func capture(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var error = image.save_png(OUT + filename + ".png")
	assert(error == OK, "Screenshot save failed")
	print("ART_CAPTURE ", filename, " ", image.get_size())

func capture_all() -> void:
	capturing = true
	current = true
	apply_view()
	await capture("01_current_native")
	current = false
	for i in range(4):
		scale_index = i
		apply_view()
		await capture("02_candidate_scale_%d" % i)
	scale_index = 1
	for i in range(4):
		variant = i
		apply_view()
		await capture("03_palette_%s" % VARIANTS[i])
	variant = 0
	layout = 1
	apply_view()
	await capture("04_scale_lineup")
	layout = 2
	apply_view()
	await capture("05_palette_lineup")
	world.state.data.lamp = false
	apply_view()
	await capture("06_palette_lineup_lamp_off")
	# Godot composes comparison sheets from its captured framebuffers; no external image edits.
	make_sheet(["01_current_native", "02_candidate_scale_0", "02_candidate_scale_1", "02_candidate_scale_2"], "07_same_position_scales")
	make_sheet(["03_palette_original_359", "03_palette_adaptive_16", "03_palette_adaptive_24", "03_palette_directed_16"], "08_same_position_palettes")
	make_details(["03_palette_original_359", "03_palette_adaptive_16", "03_palette_adaptive_24", "03_palette_directed_16"], "09_palette_details_4x")
	capturing = false
	check_controls()
	print("ART_REVIEW_CAPTURE_COMPLETE")
	get_tree().quit()

func make_sheet(names: Array, output: String) -> void:
	var image = Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	for i in range(names.size()):
		var frame = Image.load_from_file(OUT + names[i] + ".png")
		image.blit_rect(frame, Rect2i(0, 0, 640, 360), Vector2i((i % 2)*640, (i / 2 as int)*360))
	assert(image.save_png(OUT + output + ".png") == OK)

func make_details(names: Array, output: String) -> void:
	# Nearest enlargement of real lit framebuffer crops, not raw sprite previews.
	var image = Image.create(1024, 288, false, Image.FORMAT_RGBA8)
	image.fill(Color("101710"))
	for i in range(names.size()):
		var frame = Image.load_from_file(OUT + names[i] + ".png")
		var crop = frame.get_region(Rect2i(288, 128, 64, 64))
		crop.resize(256, 256, Image.INTERPOLATE_NEAREST)
		image.blit_rect(crop, Rect2i(0, 0, 256, 256), Vector2i(i*256, 32))
		image.blit_rect(frame, Rect2i(0, 20, 256, 18), Vector2i(i*256, 4))
	assert(image.save_png(OUT + output + ".png") == OK)

func check_controls() -> void:
	var key = InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_1
	_unhandled_key_input(key)
	assert(current and world.player.visible and not candidate.visible)
	key.physical_keycode = KEY_TAB
	_unhandled_key_input(key)
	assert(not current and candidate.visible and not world.player.visible)
	variant = 0
	key.physical_keycode = KEY_V
	_unhandled_key_input(key)
	assert(variant == 1 and candidate.texture == textures[1])
	scale_index = 1
	key.physical_keycode = KEY_EQUAL
	_unhandled_key_input(key)
	assert(candidate.scale == Vector2.ONE * 1.25)
	print("ART_REVIEW_CONTROLS_OK: current/candidate switch, palette, scale")
