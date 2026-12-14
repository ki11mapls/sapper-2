extends SceneTree
var game
var m
var capture=false
var failures=[]
var folder="res://dialogue_report/"

func _initialize():
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failures.append(msg)
		push_error(msg)

func key(k):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func wait_frames(n=4):
	for i in n:await process_frame

func click_at(pos):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=m.view.origin+pos*m.view.zoom
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func shot(id):
	if not capture:return
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	check(pic.save_png(folder+id+".png")==OK,id)
	print(id," ",pic.get_size())

func go(point):
	game.player.position=game.surface(point)+Vector3.UP*.04
	game.level.follow(true)

func run():
	capture=DisplayServer.get_name()!="headless"
	if capture:
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
		root.size=Vector2i(1920,1080)
	var level=load("res://station_sapper/game.tscn").instantiate()
	root.add_child(level)
	game=level.get_node("Gameplay/Ascent")
	while not game.ready_to_play:await physics_frame
	m=game.dialogue
	await wait_frames()
	check(m.library.size()==5,"library")
	if failures:
		quit(1)
		return
	m.current.time=.6
	await shot("01_van")
	game.paused=true
	await wait_frames()
	var frozen=m.current.time
	await wait_frames()
	check(m.current.time==frozen and not m.visible,"pause")
	game.paused=false
	await wait_frames()
	go([32,22])
	await wait_frames()
	check(m.current.id=="call" and game.active(),"incoming")
	m.current.time=5
	await wait_frames()
	key(KEY_R)
	await create_timer(.32).timeout
	check(m.interference and not game.active(),"delayed call")
	await shot("05_signal")
	click_at(Vector2(728,320))
	check(m.puzzle.waves[0]==[3,2,1],"fixed amplitude")
	key(KEY_R)
	check(game.active(),"close")
	key(KEY_R)
	m.confirm()
	check(m.interference,"reject")
	var p=m.puzzle
	await create_timer(.25).timeout
	click_at(Vector2(728,370))
	click_at(Vector2(800,370))
	check(p.waves[1]==[2,3,-1] and p.score>99.99,"three clicks")
	await wait_frames()
	click_at(Vector2(640,479))
	check(m.events.has("signal_restored"),"restored")
	for i in 3:key(KEY_SPACE)
	await wait_frames()
	await shot("04_link")
	key(KEY_SPACE)
	check(m.events.has("reach_station"),"mission")
	click_at(Vector2(740,120))
	check(m.page==2,"log tab")
	await wait_frames()
	await shot("06_log")
	click_at(Vector2(757,184))
	check(m.scroll==1,"scroll")
	key(KEY_R)
	go([45,42])
	await create_timer(.4).timeout
	check(m.current.id=="tea" and game.active(),"tea")
	if capture:root.size=Vector2i(1280,720)
	game.player.set_physics_process(false)
	for i in 12:
		await physics_frame
		game.player.velocity=Vector3(1.7,-.2,0)
		game.player.move_and_slide()
		game.player.animate_model(Vector3.RIGHT,1.7,1.0/60)
	await shot("03_hud")
	game.player.set_physics_process(true)
	go([143,93])
	if capture:root.size=Vector2i(1440,900)
	await wait_frames()
	for branch in 3:
		m.finished.erase("operator")
		await wait_frames()
		key(KEY_E)
		check(m.current.get("id")=="operator","E")
		for i in 6:key(KEY_SPACE)
		key(KEY_SPACE)
		check(m.current.index==6,"pause")
		m.current.time=m.current.delay
		await wait_frames()
		for i in 2:key(KEY_SPACE)
		key(KEY_SPACE)
		check(m.current.index==9,"choice required")
		if branch==0:
			await create_timer(.4).timeout
			await shot("02_operator")
		if branch==0:click_at(Vector2(640,740))
		else:key(KEY_1+branch)
		check(m.current.index==10+branch,"branch")
		key(KEY_SPACE)
		check(game.active() and m.events.has("operator_dialogue_completed"),"release")
	check(not m.valid({"mode":"hud","lines":[{"who":"missing","text":"x"}]}),"unknown speaker")
	check(not m.valid({"mode":"hud","lines":[{"who":"hero","text":"x","next":4}]}),"broken link")
	p.reset([[2,1,-1],[4,2,1],[1,5,1]])
	p.waves=[[4,2,1],[1,5,1],[2,1,-1]]
	p.update()
	check(p.score>99.99,"third generator")
	m.library.test={"mode":"radio","lines":[{"who":"watch","text":"Тест","choices":[
		{"text":"Нет","requires":"hidden","next":-1},
		{"text":"Да","requires":"reach_station","next":-1,"event":"answer"}]}]}
	m.request("test")
	key(KEY_R)
	key(KEY_SPACE)
	check(m.current.get("options",[]).size()==1,"filtered choices")
	key(KEY_R)
	key(KEY_R)
	key(KEY_1)
	check(m.events.has("answer") and m.journal.back().who=="hero","resume choice")
	key(KEY_ESCAPE)
	go([147,96])
	game.completed=true
	m.finished.erase("operator")
	await wait_frames()
	key(KEY_E)
	check(m.locked(),"operator after arrival")
	key(KEY_ESCAPE)
	check(not m.locked() and game.completed,"return to results")
	print("DIALOGUE CHECK ",failures)
	quit(0 if failures.is_empty() else 1)
