extends SceneTree

var game
var menu
var errors := 0

func _initialize():
	run.call_deferred()

func check(ok,what):
	if not ok:
		push_error(what)
		errors+=1

func key(k):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func click(x,y):
	var e=InputEventMouseButton.new()
	e.position=menu.corner()+Vector2(x,y)
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func shot(id):
	for i in 4:await process_frame
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	root.get_texture().get_image().save_png("res://build/view_"+id+".png")

func run():
	var level=load("res://station_sapper/game.tscn").instantiate()
	var original=level.get_node("Camera").basis
	root.add_child(level)
	game=level.get_node("Gameplay/Ascent")
	while not game.ready_to_play:await physics_frame
	if not preload("res://station_sapper/dialogue/test_steps.gd").start(game):
		push_error("Briefing failed")
		quit(1)
		return
	menu=game.view_menu
	var camera=level.camera
	menu.preset(true)
	await shot("perspective")
	key(KEY_K)
	await shot("menu")
	check(menu.visible and not game.active() and not game.player.enabled,"menu lock")
	check(camera.fov==90 and camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"perspective")
	click(300,94)
	await shot("ortho")
	check(camera.projection==Camera3D.PROJECTION_ORTHOGONAL and is_equal_approx(camera.size,10.) and original.is_equal_approx(camera.basis),"classic")
	click(100,94)
	click(26,174)
	click(366,236)
	check(camera.fov==45 and level.view_distance==14.,"sliders")
	key(KEY_ESCAPE)
	check(camera.fov==90 and level.view_distance==5. and game.active(),"rollback")
	key(KEY_K)
	click(200,174)
	click(190,236)
	var expected=menu.values.duplicate()
	menu.settings_path="user://view_test_"+str(Time.get_ticks_usec())+".cfg"
	key(KEY_ENTER)
	check(game.active() and not menu.visible,"save")
	menu.preset(false)
	menu.load_view()
	check(menu.perspective and menu.values==expected,"reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menu.settings_path))
	key(KEY_ESCAPE)
	await shot("pause")
	var button=menu.pause_button().get_center()-menu.corner()
	click(button.x,button.y)
	check(menu.visible and game.paused,"pause shortcut")
	key(KEY_ESCAPE)
	check(not menu.visible and game.paused,"back to pause")
	key(KEY_ESCAPE)
	check(game.active(),"resume")
	menu.preset(true)
	game.player.position=game.anchor("MARKER_PUMP_HALL")
	level.follow(true)
	await shot("hall")
	check(game.cursor_ground(Vector2.ZERO).is_finite(),"horizon")
	print("VIEW_TEST failures=",errors)
	quit(1 if errors else 0)
