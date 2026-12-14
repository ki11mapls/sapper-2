extends SceneTree

var game
var app
var cat
var target: Dictionary
var mouse: Vector2
var faults := 0
var images := DisplayServer.get_name()!="headless"

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, what:String) -> void:
	print("OK " if ok else "FAIL ",what)
	if not ok:faults+=1

func shot(label:String) -> void:
	if not images:return
	var folder:="res://level_pipeline/dusk/"+("current" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0])+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for f in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+label+".png")

func key(code: Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func click(down:bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=mouse
	e.pressed=down
	e.button_index=button
	root.push_input(e,true)

func tick(seconds:float) -> void:
	game.scan_on=game.tool==1
	game.pointer_pos=game.cursor_ground(mouse)
	game.aim_at(game.pointer_pos)
	cat.finds.advance(seconds)
	cat.tick(seconds,mouse)

func select_passage(index:int,standing:Array) -> void:
	game.message_time=0
	var items:Array=cat.finds.passages[index].items
	target=items[items.size()/2]
	game.player.position=game.surface(standing)
	game.player.velocity=Vector3.ZERO
	app.follow(true)
	mouse=game.camera.unproject_position(target.pos)
	key(KEY_4)
	tick(.016)
	check(target.node.is_visible_in_tree() and not target.open and not target.collision.disabled,"closed "+target.id)
	check(not game.targets.has(target) and not target.has("area"),"separate entity")
	check(blocked(target),"active contact area")
	check(cat.head.visible and game.tool==4,"equipped")

func blocked(t:Dictionary) -> bool:
	var q:=PhysicsRayQueryParameters3D.create(t.pos+Vector3.UP*2,t.pos-Vector3.UP,cat.finds.PROP_LAYER)
	q.collide_with_areas=true
	q.collide_with_bodies=false
	return game.get_world_3d().direct_space_state.intersect_ray(q).get("collider")==t.mount

func cast() -> void:
	click(true)
	tick(cat.sweep_seconds*inverse_lerp(.65,cat.reach,Vector2(target.pos.x-game.player.position.x,target.pos.z-game.player.position.z).length()))
	click(false)
	tick(cat.flight_seconds*.58)
	check(cat.phase==cat.Phase.FLIGHT,"flight")

func finish() -> void:
	tick(cat.flight_seconds)
	tick(.016)
	check(cat.phase==cat.Phase.PULL,"series")
	for j in cat.pulses:
		var button:=MOUSE_BUTTON_LEFT if j%2 else MOUSE_BUTTON_WHEEL_DOWN
		click(true,button)
		click(false,button)
	tick(cat.return_seconds+.01)
	tick(.016)
	check(target.open and not target.node.visible and target.scar.visible,"committed")
	check(game.marker_count("danger")==0 and cat.phase==cat.Phase.READY,"ready, flag retired")
	key(KEY_1)
	tick(.016)
	game.update_detection(.016)
	check(game.signal_strength<.01 and not cat.head.visible,"detector and switch")

func run() -> void:
	app=load("res://station_sapper/game.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	game=app.get_node("Gameplay/Ascent")
	while not game.ready_to_play:await physics_frame
	if not preload("res://station_sapper/dialogue/test_steps.gd").start(game):
		push_error("Briefing failed")
		quit(1)
		return
	cat=game.cat
	check(game.active() and game.tool==4,"no tutorial")
	key(KEY_4)
	for i in 3:await physics_frame
	check(cat.head.visible and not game.scan_on and game.player.enabled,"live equip")
	await shot("live")
	key(KEY_L)
	check(app.evening.torch.visible,"light with grapple")
	for i in 4:key(KEY_V)
	check(app.evening.preset==app.lighting_preset,"light preset cycle")
	key(KEY_L)
	check(not app.evening.torch.visible,"light off")
	key(KEY_1)
	for i in 2:await physics_frame
	check(not cat.head.visible and game.scan_on,"live switch")
	check(not game.detector_panel and game.probe_outline==null,"sound only")
	await shot("detector_hidden")
	key(KEY_H)
	check(game.detector_panel and game.scan_on,"detector panel")
	await shot("detector_panel")
	key(KEY_H)
	check(not game.detector_panel,"hide panel")
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	if images:
		key(KEY_L)
		game.aim_at(game.player.position+Vector3(1,0,1))
		game.player.set_probe(game.probe_pos,true)
		app.set_process(false)
		app.camera.size=4
		game.place_marker_at(game.player.position+Vector3(-1,0,0),"route",false)
		game.place_marker_at(game.player.position+Vector3(1,0,-.8),"danger",false)
		await shot("equipment")
		for flag in game.markers.duplicate():
			game.remove_marker_at(flag.pos)
		check(game.markers.is_empty(),"fixture cleanup")
		game.player.set_probe(game.player.position,false)
		app.set_process(true)
		app.follow(true)
	mouse=game.camera.unproject_position(game.surface([33,23]))
	key(KEY_4)
	tick(.016)
	click(true)
	tick(cat.sweep_seconds*.5)
	var half:Vector3=cat.end
	await shot("00_free")
	tick(9)
	check(cat.phase==cat.Phase.CHARGE and cat.charge==1 and cat.end.distance_to(half)>2,"hold at maximum")
	click(false)
	check(cat.phase==cat.Phase.FLIGHT and cat.locked.is_empty(),"free cast")
	tick(cat.flight_seconds+.01)
	tick(cat.return_seconds+.01)
	check(cat.phase==cat.Phase.READY,"empty return")
	check(game.targets.all(func(t):return t.node==null),"buried targets have no surface mesh")
	check(cat.finds.objects.all(func(t):return t.node.is_visible_in_tree()),"all visible from start")
	select_passage(0,[94,51])
	check(target.variant==0,"A")
	await shot("01_ready")
	game.map_open=true
	await shot("14_map_closed")
	game.map_open=false
	click(true)
	tick(.01)
	click(false)
	check(cat.phase==cat.Phase.FLIGHT and cat.locked.is_empty(),"short cast")
	tick(cat.flight_seconds+.01)
	tick(cat.return_seconds+.01)
	tick(.016)
	click(true)
	tick(.3)
	click(true,MOUSE_BUTTON_RIGHT)
	click(false,MOUSE_BUTTON_RIGHT)
	click(false)
	check(cat.phase==cat.Phase.READY,"cancel")
	tick(.016)
	click(true)
	tick(.2)
	key(KEY_ESCAPE)
	click(false)
	check(game.paused and cat.phase==cat.Phase.READY,"pause interrupts")
	key(KEY_ESCAPE)
	tick(.016)
	cast()
	key(KEY_2)
	check(cat.phase==cat.Phase.READY and not cat.head.visible,"switch during flight")
	key(KEY_4)
	tick(.016)
	cast()
	tick(cat.flight_seconds)
	tick(cat.pulse_seconds+.1)
	tick(cat.return_seconds+.1)
	check(not target.open and cat.phase==cat.Phase.READY,"timeout")
	tick(.016)
	click(true)
	tick(cat.sweep_seconds*inverse_lerp(.65,cat.reach,Vector2(target.pos.x-game.player.position.x,target.pos.z-game.player.position.z).length()))
	await shot("02_charge")
	click(false)
	tick(cat.flight_seconds*.52)
	await shot("03_flight")
	tick(cat.flight_seconds)
	tick(.016)
	await shot("04_pulse")
	for i in cat.pulses:
		click(true)
		click(false)
		tick(.11)
		if i==0:
			check(target.node.position.y>0 and game.player.model.rotation.x>0,"recoil")
			await shot("08_recoil")
	tick(cat.return_seconds+.01)
	tick(.063)
	check(target.open,"no flag")
	check(not target.node.visible and target.scar.visible and not cat.finds.effects.is_empty(),"flash and scar")
	await shot("05_success")
	tick(.28)
	await shot("09_dust")
	tick(2)
	check(cat.finds.effects.is_empty() and target.scar.visible,"persistent scar")
	await shot("10_scar")
	var saved: Dictionary=game.snapshot()
	select_passage(1,[143.5,84.6])
	check(target.variant==1,"B")
	await shot("11_drum")
	cast()
	finish()
	var resolved:Dictionary=game.snapshot()
	await process_frame
	await physics_frame
	check(not blocked(target) and target.collision.disabled,"front open")
	check(cat.finds.passages[1].items.all(func(t):return t==target or (blocked(t) and t.node.visible)),"neighbors intact")
	game.restore(saved)
	await process_frame
	await physics_frame
	check(not target.open and blocked(target) and not target.scar.visible and target.node.visible,"rollback")
	game.restore(resolved)
	await process_frame
	await physics_frame
	check(target.open and not blocked(target) and target.scar.visible and not target.node.visible,"restore")
	select_passage(2,[141,128])
	check(target.variant==2,"C")
	await shot("12_slanted")
	cast()
	await shot("06_service")
	finish()
	await physics_frame
	await physics_frame
	check(not blocked(target),"rear open")
	check(game.targets.all(func(t):return not t.found and not t.get("spent",false)),"buried states unchanged")
	key(KEY_4)
	tick(2)
	await shot("07_open")
	game.map_open=true
	await shot("13_map")
	game.map_open=false
	check(not cat.clear_path(Vector3(152,31,-102),Vector3(152,31,-106)),"wall obstruction")
	game.new_mission()
	await scene_changed
	var fresh=current_scene.get_node("Gameplay/Ascent")
	while not fresh.ready_to_play:await physics_frame
	check(fresh.dialogue.current.get("id")=="van" and fresh.cat.finds.open_ids().is_empty() and fresh.tool==4 and fresh.markers.is_empty() and not fresh.targets[0].found and fresh.cat.phase==fresh.cat.Phase.READY,"restart")
	await create_timer(.3).timeout
	print("CAT_TEST failures=",faults)
	quit(1 if faults else 0)
