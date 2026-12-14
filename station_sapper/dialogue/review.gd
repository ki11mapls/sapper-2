extends SceneTree
var game
var m
var capture=false
var failures=[]
var folder="res://build/"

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

func drag_to(start,end):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=m.view.origin+start*m.view.zoom
	e.pressed=true
	root.push_input(e,true)
	var motion=InputEventMouseMotion.new()
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	motion.position=m.view.origin+end*m.view.zoom
	root.push_input(motion,true)
	e.position=motion.position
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

const Steps=preload("test_steps.gd")

func at_zone(point,id):
	go(point)
	await create_timer(.8).timeout
	check(m.current.get("id")==id,"expected "+id+" got "+str(m.current.get("id")))

func answer(branch):
	for i in 60:
		if not m.current or m.current.options:break
		key(KEY_SPACE)
	if not m.current or m.current.options.size()!=3:
		check(false,"missing choice")
		return
	var next=m.current.options[branch].next
	key(KEY_SPACE)
	check(not m.current.options.is_empty(),"choice required")
	key(KEY_1+branch)
	check(m.current.get("index")==next,"branch "+str(branch))

func play(branch):
	game=current_scene.get_node("Gameplay/Ascent")
	while not game.ready_to_play:await physics_frame
	m=game.dialogue
	await wait_frames()
	check(m.library.size()==12 and m.current.get("id")=="van","library/intro")
	check(not game.active() and not m.started.has("call"),"intro lock")
	if capture:await create_timer(.95).timeout
	await shot("van")
	answer(branch)
	check(Steps.through(m,"van"),"intro")
	await create_timer(.8).timeout
	check(m.current.get("id")=="call" and game.active(),"incoming")
	if branch==2:
		var before=game.snapshot()
		var start=game.player.position
		game.cat.finds.complete(game.cat.finds.passages[1].items[1])
		go([143.5,94.25])
		await wait_frames()
		check(not m.events.has("yard_reached") and not game.completed,"no yard before assignment")
		game.restore(before)
		game.player.position=start
		await wait_frames()
	key(KEY_R)
	await create_timer(.32).timeout
	check(m.interference and not game.active(),"delayed call")
	await shot("signal")
	click_at(Vector2(68,372))
	check(m.page==2,"Orion journal key")
	await wait_frames()
	click_at(Vector2(1050,182))
	check(m.page==1,"Orion previous tab")
	await wait_frames()
	drag_to(Vector2(715,321),Vector2(678,321))
	check(absf(m.puzzle.waves[0][0])<.01 and m.view.drag==-1,"drag and release")
	key(KEY_R)
	check(game.active(),"close")
	key(KEY_R)
	m.confirm()
	check(m.interference and not m.events.has("mission_received"),"reject")
	var p=m.puzzle
	await create_timer(.3).timeout
	check(absf(p.waves[0][0])<.01,"preserved level")
	click_at(Vector2(740,359))
	click_at(Vector2(625,397))
	check(not p.matched(),"outside tolerance")
	m.confirm()
	check(m.interference,"reject poor match")
	drag_to(Vector2(740,359),Vector2(760,359))
	check(p.matched() and p.score<99.99,"close enough")
	await wait_frames()
	await shot("signal_matched")
	click_at(Vector2(640,479))
	check(m.events.has("signal_restored"),"restored")
	if failures:return
	key(KEY_R)
	check(not m.opened and m.current.index==2,"close with restored signal")
	key(KEY_R)
	if capture:
		await create_timer(.3).timeout
		await shot("radio_link")
	answer(branch)
	check(Steps.through(m,"call") and m.events.has("mission_received"),"mission")
	if branch==0:
		m.library.test={"mode":"radio","lines":[{"who":"watch","text":"Тест","choices":[
			{"text":"Нет","requires":"hidden","next":-1},
			{"text":"Да","requires":"mission_received","next":-1,"event":"answer"}]}]}
		m.request("test")
		key(KEY_R)
		key(KEY_SPACE)
		check(m.current.get("options",[]).size()==1,"filtered choices")
		key(KEY_R)
		key(KEY_R)
		key(KEY_1)
		check(m.events.has("answer") and m.journal.back().who=="hero","resume choice")
		await at_zone([31,22],"mine_warning")
		key(KEY_M)
		await wait_frames()
		await shot("scheme")
		var frozen=m.current.time
		await wait_frames()
		check(game.map_open and m.current.time==frozen and not m.visible,"map")
		key(KEY_M)
		await wait_frames()
		key(KEY_R)
		await create_timer(.35).timeout
		click_at(Vector2(740,120))
		check(m.page==2,"log tab")
		await wait_frames()
		click_at(Vector2(757,184))
		check(m.scroll==1,"scroll")
		key(KEY_R)
		check(Steps.through(m,"mine_warning"),"warning")
		await at_zone([45,42],"tea")
		for i in 4:m.advance()
		var tool=game.tool
		await wait_frames()
		await shot("tea")
		key(KEY_I)
		check(m.current.index==6 and game.tool==tool and game.active(),"background choice")
		check(Steps.through(m,"tea"),"tea")
		game.trigger_danger()
		await wait_frames()
		check(game.failed,"failure")
		game.wake_from_nightmare()
		await create_timer(.8).timeout
		check(m.events.has_all(["mission_received","tea_completed"]) and not m.current,"memory")
		await at_zone([94,51],"east_bend_dialogue")
		check(Steps.through(m,"east_bend_dialogue"),"east bend")
		check(not m.started.has("east_clear"),"no false success")
		game.cat.finds.complete(game.cat.finds.passages[0].items[1])
		await create_timer(1.3).timeout
		await shot("east_clear")
		check(Steps.through(m,"east_clear"),"success")
		await at_zone([79,79],"middle_ascent_dialogue")
		check(Steps.through(m,"middle_ascent_dialogue"),"middle")
		await at_zone([94,102],"station_visible")
		check(Steps.through(m,"station_visible"),"upper")
	elif branch==2:
		await at_zone([31,22],"mine_warning")
		go([45,42])
		await wait_frames()
		go([94,102])
	var rear=branch==1
	await at_zone([141,128] if rear else [143.5,85],"yard_approach")
	check(Steps.through(m,"yard_approach"),"gate")
	var gate=game.cat.finds.passages[2 if rear else 1]
	if branch==0:
		game.cat.finds.complete(gate.items[gate.items.size()/2])
		go([143.5,94.25])
		await create_timer(1.).timeout
		check(m.events.has("yard_reached"),"arrival before failure")
		game.trigger_danger()
		await wait_frames()
		game.wake_from_nightmare()
		await wait_frames()
		check(not m.events.has("yard_reached") and not m.entry and not game.cat.finds.is_open(gate),"yard rollback")
	game.cat.finds.complete(gate.items[gate.items.size()/2])
	if rear:
		go([141,121])
		await wait_frames()
	await at_zone([143.5,94.25],"hello")
	check(m.entry==gate.id and not game.completed,"yard "+gate.id)
	check(Steps.through(m,"hello"),"hello")
	await wait_frames()
	key(KEY_E)
	check(m.current.get("id")=="operator","E")
	if failures:return
	for i in 7:key(KEY_SPACE)
	check(m.current.index==6 and m.current.delay>=1.5,"pause")
	await create_timer(1.85).timeout
	check(m.current.index==7,"glance")
	answer(branch)
	if capture:await create_timer(1.).timeout
	await shot("operator"+str(branch))
	check(Steps.through(m,"operator") and m.events.has("door_learned"),"door")
	check(m.current.get("id")=="report" and not game.completed,"report")
	for i in 2:
		m.current.time=m.current.duration+.1
		await wait_frames()
	check(m.events.has("station_incident_reported") and not game.completed,"fade")
	await create_timer(4.8).timeout
	check(game.completed and m.events.has("mission_completed"),"end")
	await shot("end")
	check(not m.valid({"mode":"hud","lines":[{"who":"missing","text":"x"}]}),"unknown speaker")
	check(not m.valid({"mode":"hud","lines":[{"who":"hero","text":"x","next":4}]}),"broken link")
	p.reset([[2,1,-1],[4,2,1],[1,5,1]])
	p.waves=[[4,2,1],[1,5,1],[2,1,-1]]
	p.update()
	check(p.score>99.99,"third generator")

func run():
	capture=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://station_sapper/game.tscn")
	await scene_changed
	for branch in 3:
		await play(branch)
		print("Branch ",branch," ",failures)
		if failures or not game.completed:
			check(game.completed,"incomplete run")
			break
		key(KEY_ENTER)
		await scene_changed
		await create_timer(.5).timeout
		check(current_scene.get_node("Gameplay/Ascent").dialogue.current.get("id")=="van","restart")
	current_scene.queue_free()
	# Fixed FPS can run faster than audio teardown on the mix thread.
	var until=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	print("DIALOGUE CHECK ",failures)
	quit(0 if failures.is_empty() else 1)
