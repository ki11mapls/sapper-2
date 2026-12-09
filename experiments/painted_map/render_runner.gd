extends SceneTree
## GPU verification in a SubViewport, without opening an interactive preview.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.mode = Window.MODE_MINIMIZED
	var viewport = SubViewport.new()
	viewport.size = Vector2i(1280,720)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var app = preload("res://experiments/painted_map/render_checks.gd").new()
	app.capturing = true
	viewport.add_child(app)

func _process(_delta: float) -> bool:
	RenderingServer.force_draw(false)
	return false
