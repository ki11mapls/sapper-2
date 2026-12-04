extends "res://tests/art_sandbox_02/sandbox.gd"
const GENERATED_OUT = "res://art/production/sandbox_02/run_001/screenshots/"

func world_scene_path() -> String:
	return "res://tests/art_sandbox_02/generated_world.tscn"

func _ready() -> void:
	super._ready()
	density = 2
	variant_index = 3
	set_preset("Readable")
	ambient = 0.93
	contrast = 1.03
	local_light = 0.35
	sliders.Ambient.set_value_no_signal(ambient)
	sliders.Contrast.set_value_no_signal(contrast)
	sliders["Character light"].set_value_no_signal(local_light)
	apply_settings()
	if "--capture-generated" in OS.get_cmdline_user_args():
		capture_generated.call_deferred()

func apply_settings() -> void:
	super.apply_settings()
	if is_instance_valid(caption):
		caption.text = caption.text.replace("PROTOTYPE ENVIRONMENT", "GENERATED ART / CANDIDATE PACK 001")

func save_frame(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GENERATED_OUT))
	assert(viewport.get_texture().get_image().save_png(GENERATED_OUT+name+".png") == OK)
	print("GENERATED_ART_CAPTURE ",name)

func capture_generated() -> void:
	capturing = true
	panel.visible = false
	await save_frame("assembled_1280")
	caption.visible = false
	await save_frame("art_screen_clean")
	caption.visible = true
	for name in ["Prototype","Moody","Readable"]:
		set_preset(name)
		await save_frame("lighting_"+name.to_lower())
	set_preset("Readable")
	density = 1
	apply_settings()
	await save_frame("assembled_640")
	density = 2
	zoom_index = 1
	apply_settings()
	await save_frame("camera_125")
	caption.visible = false
	await save_frame("camera_125_clean")
	caption.visible = true
	zoom_index = 0
	apply_settings()
	panel.visible = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(GENERATED_OUT+"controls.png") == OK)
	print("GENERATED_ART_ASSEMBLY_COMPLETE")
	get_tree().quit()
