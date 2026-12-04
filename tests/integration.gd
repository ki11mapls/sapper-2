extends SceneTree

var app: Node
var failures=0
var checks=0
func verify(ok: bool, description: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL integration: "+description)

func _initialize() -> void:
	SaveManager.PATH="user://integration_progress.json"
	call_deferred("run")

func run() -> void:
	app=load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.state.new_game()
	app.gear=EquipmentSystem.new(app.state)
	app.load_world(true)
	# Drive the actual CharacterBody using physical keyboard input into a wall.
	app.world.player.position=Vector2(7*32+16,4*32+16)
	var key=InputEventKey.new()
	key.physical_keycode=KEY_D
	key.pressed=true
	Input.parse_input_event(key)
	for i in range(24): await physics_frame
	key.pressed=false
	Input.parse_input_event(key)
	verify(app.world.player.position.x>240 and app.world.player.position.x<252,"WASD movement + wall collision")
	app.contracts()
	app.ui.box.get_child(2).pressed.emit()
	verify(app.contract_selected,"contract accepted via UI")
	app.store()
	app.workshop()
	app.departure()
	app.deploy(1701)
	await process_frame
	verify(app.world.grid.size==Vector2i(48,48),"operation scene")
	# Complete a real corridor, validate through E, extract through E, collect reward.
	app.state.contract_id="corridor"
	for y in range(8,41): app.notes.route[Vector2i(5,y)]=true
	for x in range(5,39): app.notes.route[Vector2i(x,8)]=true
	app.interact()
	verify(app.state.mode=="result" and app.state.progress.credits==800,"corridor + extraction + reward")
	app.ui.box.get_child(app.ui.box.get_child_count()-1).pressed.emit()
	verify(app.state.mode=="base","return base via result UI")
	verify(InventorySystem.buy(app.state,"classify",350),"upgrade after success")
	app.state.contract_id="clearance"
	app.deploy(1702)
	var grid: WorldGrid=app.world.grid
	for y in range(grid.sector.position.y,grid.sector.end.y):
		for x in range(grid.sector.position.x,grid.sector.end.x):
			var cell=Vector2i(x,y)
			if grid.active(cell)==2: AnomalySystem.neutralize(grid,app.state,cell)
	await process_frame
	verify(app.state.task_complete,"clearance completion signal in game loop")
	app.interact()
	verify(app.state.mode=="result" and app.state.progress.credits==800,"clearance extraction reward")
	app.load_world(true)
	app.deploy(1703)
	app.state.health=1
	var target=Vector2i.ZERO
	for y in range(48):
		for x in range(48):
			if app.world.grid.active(Vector2i(x,y))==2: target=Vector2i(x,y)
	app.world.player.position=Vector2(target)*32+Vector2(16,16)
	await process_frame
	await process_frame
	verify(app.state.mode=="result" and app.state.progress.failed==1,"death returns failure result")
	verify(app.state.progress.credits==750,"death penalty / no reward")
	app.load_world(true)
	app.store()
	app.workshop()
	app.pause_menu()
	app.help_screen()
	app.confirm_new()
	app.main_menu()
	print("INTEGRATION: %d checks, %d failures"%[checks,failures])
	app.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	quit(0 if failures==0 else 1)
