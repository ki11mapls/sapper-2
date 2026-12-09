extends "res://experiments/painted_map/main.gd"
const MODEL_WORLD = preload("res://experiments/modelled_map/blender_world.gd")
const MODEL_BAKER = preload("res://experiments/modelled_map/baker.gd")

func create_map_world() -> Node3D:
	return MODEL_WORLD.new()

func create_map_baker() -> RefCounted:
	return MODEL_BAKER.new()

func _ready() -> void:
	super._ready()
	DisplayServer.window_set_title("BUSHWHACKER — модели и нарисованная карта")

func initialize_backdrop() -> void:
	if "--prepare-model-map" in OS.get_cmdline_user_args():
		player.input_enabled = false
		var ok = await baker.prepare_reference(self)
		print("MODEL_REFERENCE_READY" if ok else "MODEL_REFERENCE_FAILED")
		get_tree().quit(0 if ok else 1)
		return
	await super.initialize_backdrop()
