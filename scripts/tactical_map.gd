class_name TacticalMap
extends Control

signal cell_action(cell: Vector2i, alternate: bool)
var world: WorldView
var equipment: EquipmentSystem
var last_painted = Vector2i(-1,-1)
const SCALE = 5

func _ready() -> void:
	custom_minimum_size=Vector2(240,240)
	mouse_filter=Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)

func _on_input(event: InputEvent) -> void:
	var p=Vector2i((get_local_mouse_position()/SCALE).floor())
	if not world.grid.inside(p): return
	if event is InputEventMouseButton and event.pressed:
		cell_action.emit(p,event.button_index==MOUSE_BUTTON_RIGHT)
		last_painted=p
	if event is InputEventMouseMotion and equipment.selected==4 and p!=last_painted:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			world.state.task_complete=false
			world.annotations.route[p]=true
			last_painted=p
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			world.state.task_complete=false
			world.annotations.route.erase(p)
			last_painted=p
	queue_redraw()

func _draw() -> void:
	if world==null: return
	var grid=world.grid
	for y in range(grid.size.y):
		for x in range(grid.size.x):
			var p=Vector2i(x,y)
			var pos=Vector2(p)*SCALE
			var color=Color("343f31") if grid.walkable(p) else Color("131d19")
			draw_rect(Rect2(pos,Vector2(4,4)),color)
			if world.annotations.route.has(p): draw_rect(Rect2(pos,Vector2(4,4)),Color("558f9c"))
			if world.annotations.marks.has(p):
				draw_rect(Rect2(pos+Vector2.ONE,Vector2(2,2)),[Color.WHITE,Color("87bf9a"),Color("d38968"),Color("d5c083")][int(world.annotations.marks[p])])
			if grid.survey[grid.index(p)]!=0: draw_circle(pos+Vector2(2,2),1,Color("93b598"))
			if world.state.debug_enabled and grid.active(p)>0: draw_rect(Rect2(pos,Vector2(4,4)),Color.RED if grid.active(p)==2 else Color.CYAN)
	for record in world.measurements.records:
		draw_circle(Vector2(record.cell)*SCALE+Vector2(2,2),1,Color("e0d393"))
	draw_rect(Rect2(Vector2(grid.sector.position)*SCALE,Vector2(grid.sector.size)*SCALE),Color("c3b27e"),false)
	for cell in [grid.spawn,grid.goal]:
		draw_rect(Rect2(Vector2(cell)*SCALE,Vector2(5,5)),Color("bdcfa2"),false)
	draw_circle(world.player.position/32*SCALE,2,Color.WHITE)
