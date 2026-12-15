extends SceneTree

func _initialize():
    run.call_deferred()

func run():
    root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
    root.size=Vector2i(1920,1080)
    var scene=load("res://station_sapper/game.tscn").instantiate()
    root.add_child(scene)
    for i in 45:await physics_frame
    scene.process_mode=Node.PROCESS_MODE_DISABLED
    var camera: Camera3D=scene.camera
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    var target=Vector3(26.55,1.86,-17.65)
    var eye=Vector3(29.8,3.54,-14.5)
    camera.look_at_from_position(target+(eye-target).normalized()*17.0,target)
    camera.keep_aspect=Camera3D.KEEP_HEIGHT
    camera.size=5.1
    for i in 3:await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://station_sapper_ue/Reference/GodotMatched.png")
    quit()
