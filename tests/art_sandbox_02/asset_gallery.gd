extends Control
const BASE = "res://assets/art_tests/sandbox_02/environment_001/"
const OUT = "res://art/production/sandbox_02/run_001/screenshots/"

func _ready() -> void:
	get_window().content_scale_size = Vector2i(1280,960)
	get_window().size = Vector2i(1280,960)
	var background = ColorRect.new()
	background.color = Color("151d19")
	background.size = Vector2(1280,960)
	add_child(background)
	label_at("BUSHWHACKER / ENVIRONMENT PACK 001 / CANDIDATES - NOT APPROVED",Vector2(18,9),22)
	label_at("Normalized Pixel Studio images. Card previews use different fit scales; assess world scale in the assembled scene.",Vector2(18,39),15)
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(BASE+"environment-index.json"))
	assert(entries.size() == 11, "Expected the complete eleven-asset pack")
	entries.append({"key":"candidate_001_context","pixels":[128,128],"path":"res://assets/art_tests/sandbox_02/character_128.png"})
	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		var origin = Vector2((i%4)*320,70+(i/4 as int)*292)
		var card = ColorRect.new()
		card.color = Color("333d35")
		card.position = origin+Vector2(8,3)
		card.size = Vector2(304,230)
		add_child(card)
		var picture = TextureRect.new()
		picture.texture = load(entry.path)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.position = origin+Vector2(14,9)
		picture.size = Vector2(292,218)
		add_child(picture)
		label_at(entry.key,origin+Vector2(12,239),18)
		label_at("%d x %d px" % [entry.pixels[0],entry.pixels[1]],origin+Vector2(12,263),15)
	if "--capture-gallery" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		assert(get_viewport().get_texture().get_image().save_png(OUT+"asset_gallery.png") == OK)
		print("ENVIRONMENT_GALLERY_CAPTURED")
		get_tree().quit()

func label_at(text: String, pos: Vector2, font_size: int) -> void:
	var label = Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("d9dec8"))
	add_child(label)
