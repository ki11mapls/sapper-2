class_name WorldView
extends Node2D

var grid: WorldGrid
var state: GameState
var measurements: MeasurementSystem
var annotations: AnnotationSystem
var player: PlayerController
var camera: Camera2D
var is_base = false
var analytical = false
var atlas: Texture2D = preload("res://assets/atlas.png")
var font: Font
var time = 0.0
var shake = 0.0
var pulse_cell = Vector2i(-1,-1)
var pulse_time = 0.0
var explosion = Vector2.ZERO
var explosion_time = 0.0
var light_material: ShaderMaterial
const STATIONS = {"command":Vector2i(10,7),"store":Vector2i(18,7),"workshop":Vector2i(18,16),"deploy":Vector2i(5,3)}

func setup(game: GameState, field: WorldGrid, scans: MeasurementSystem, notes: AnnotationSystem, base: bool) -> void:
	state=game
	grid=field
	measurements=scans
	annotations=notes
	is_base=base
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Consolas","DejaVu Sans Mono"])
	for y in range(grid.size.y):
		for x in range(grid.size.x):
			if not grid.walkable(Vector2i(x,y)):
				var body = StaticBody2D.new()
				body.position=Vector2(x*32+16,y*32+16)
				var collision=CollisionShape2D.new()
				var shape=RectangleShape2D.new()
				shape.size=Vector2(32,32)
				collision.shape=shape
				body.add_child(collision)
				add_child(body)
	player=PlayerController.new()
	player.grid=grid
	player.speed=float(state.config.player.speed)
	player.position=Vector2(grid.spawn)*32+Vector2(16,16)
	add_child(player)
	camera=Camera2D.new()
	camera.position=player.position
	camera.position_smoothing_enabled=false
	camera.limit_left=0
	camera.limit_top=0
	camera.limit_right=grid.size.x*32
	camera.limit_bottom=grid.size.y*32
	add_child(camera)
	var light_layer=CanvasLayer.new()
	light_layer.layer=2
	add_child(light_layer)
	var light=ColorRect.new()
	light.size=Vector2(640,360)
	light.mouse_filter=Control.MOUSE_FILTER_IGNORE
	light_material=ShaderMaterial.new()
	light_material.shader=preload("res://assets/field_light.gdshader")
	light.material=light_material
	light_layer.add_child(light)

func _process(delta: float) -> void:
	if grid==null:
		return
	time+=delta
	pulse_time=maxf(0,pulse_time-delta)
	explosion_time=maxf(0,explosion_time-delta)
	shake=maxf(0,shake-delta)
	camera.position=player.position.round()
	camera.offset=Vector2(randf_range(-4,4),randf_range(-4,4)) if shake>0 else Vector2.ZERO
	var screen_position=get_viewport_transform()*player.global_position
	light_material.set_shader_parameter("operator_position",screen_position/Vector2(640,360))
	light_material.set_shader_parameter("direction",player.heading)
	light_material.set_shader_parameter("clock",time)
	queue_redraw()

func cell_at_mouse() -> Vector2i:
	return Vector2i((get_global_mouse_position()/32).floor())

func _draw() -> void:
	if grid==null:
		return
	var visible=Rect2i(Vector2i((camera.position-Vector2(350,220))/32),Vector2i(24,16))
	for y in range(maxi(0,visible.position.y),mini(grid.size.y,visible.end.y)):
		for x in range(maxi(0,visible.position.x),mini(grid.size.x,visible.end.x)):
			var p=Vector2i(x,y)
			var tile=grid.terrain[grid.index(p)]
			if tile==0:
				if (x*37+y*13)%31==0: tile=4
				elif (x*17+y*7)%29==0: tile=5
				elif (x+y)%11==0: tile=6
			var pos=Vector2(p)*32
			draw_texture_rect_region(atlas,Rect2(pos,Vector2(32,32)),Rect2(tile*32,0,32,32))
			if tile==3:
				var sway=round(sin(time*1.5+x)*2)
				draw_line(pos+Vector2(14,26),pos+Vector2(14+sway,19),Color("758151"))
			var surveyed=grid.survey[grid.index(p)]
			if surveyed>=WorldGrid.Survey.NEUTRALIZED:
				draw_arc(pos+Vector2(16,16),8,0,TAU,12,Color("83baa0") if surveyed==WorldGrid.Survey.NEUTRALIZED else Color("c07d54"),1)
				draw_line(pos+Vector2(12,16),pos+Vector2(16,20),Color("83baa0"))
				draw_line(pos+Vector2(16,20),pos+Vector2(22,11),Color("83baa0"))
			if analytical or state.debug_enabled:
				draw_rect(Rect2(pos,Vector2(32,32)),Color(0.65,0.72,0.52,0.15),false)
				if surveyed==WorldGrid.Survey.EXPLORED: draw_circle(pos+Vector2(16,16),2,Color("7fae98"))
				if annotations.route.has(p): draw_rect(Rect2(pos+Vector2(4,4),Vector2(24,24)),Color(0.3,0.75,0.85,0.3))
				if annotations.marks.has(p):
					var mark=int(annotations.marks[p])
					var color=[Color.WHITE,Color("78c6a0"),Color("da9771"),Color("d4bd7e")][mark]
					draw_string(font,pos+Vector2(21,29),["","+","!","?"][mark],HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
			if state.debug_enabled and grid.active(p)!=0:
				draw_circle(pos+Vector2(16,16),5,Color("d16b56") if grid.active(p)==2 else Color("6fcab0"))
	if not is_base:
		draw_rect(Rect2(Vector2(grid.sector.position)*32,Vector2(grid.sector.size)*32),Color("b8a373"),false,2)
		label_at(Vector2(grid.sector.position)*32+Vector2(0,-6),"СЕКТОР / 6×6",Color("d2bd8c"))
		beacon(grid.spawn,"A / ЭВАКУАЦИЯ",Color("84b99b"))
		beacon(grid.goal,"B / КОРИДОР",Color("b8c5a0"))
	else:
		for id in STATIONS:
			var pos=Vector2(STATIONS[id])*32+Vector2(16,16)
			draw_texture_rect_region(atlas,Rect2(pos+Vector2(-32,20),Vector2(64,32)),Rect2(224,0,32,32))
			draw_rect(Rect2(pos+Vector2(-12,-18),Vector2(24,30)),Color("272f2b"))
			draw_rect(Rect2(pos+Vector2(-9,-15),Vector2(18,12)),Color("60816c"))
			for k in range(3): draw_line(pos+Vector2(-7,-12+k*3),pos+Vector2(5,-12+k*3),Color("a6bc85"))
			var names={"command":"КОМАНДНЫЙ ПУНКТ","store":"СКЛАД","workshop":"МАСТЕРСКАЯ","deploy":"ОТПРАВЛЕНИЕ"}
			label_at(pos+Vector2(-48,-24),names[id],Color("c3c4a0"))
			if player.position.distance_to(pos)<62: label_at(pos+Vector2(-15,8),"[E]",Color("dbbc70"))
	if analytical:
		var latest: Dictionary={}
		for record in measurements.records:
			if not latest.has(record.cell): latest[record.cell]={}
			latest[record.cell][record.device]=record
		for p in latest:
			var pos=Vector2(p)*32
			var line=0
			for id in ["pulse","distance","classify"]:
				if not latest[p].has(id): continue
				var r: Dictionary=latest[p][id]
				draw_rect(Rect2(pos+Vector2(1,1+line*10),Vector2(30,10)),Color(0.05,0.1,0.09,0.94))
				var prefix={"pulse":"М","distance":"Д","classify":"К"}[id]
				draw_string(font,pos+Vector2(2,9+line*10),prefix+MeasurementSystem.reading(r),HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("c0d7a5"))
				line+=1
		var hover=cell_at_mouse()
		if grid.inside(hover):
			draw_rect(Rect2(Vector2(hover-Vector2i.ONE)*32,Vector2(96,96)),Color(0.7,0.8,0.55,0.28),false)
	if pulse_time>0:
		draw_arc(Vector2(pulse_cell)*32+Vector2(16,16),(1-pulse_time/0.55)*65,0,TAU,32,Color(0.6,0.85,0.65,pulse_time),1)
	if explosion_time>0:
		for i in range(16):
			var offset=Vector2.from_angle(i*2.4)*(1-explosion_time)*42
			draw_rect(Rect2(explosion+offset,Vector2(3,3)),Color(0.9,0.63,0.32,explosion_time))
	# Sparse dust and translucent drifting strips, all aligned to pixels.
	for i in range(20):
		var pos=camera.position-Vector2(320,180)+Vector2(fmod(i*113+time*4,640),fmod(i*71+time*2,360))
		draw_rect(Rect2(pos.round(),Vector2(1,1)),Color(0.8,0.77,0.6,0.18))
	var mouse=cell_at_mouse()
	if grid.inside(mouse): draw_rect(Rect2(Vector2(mouse)*32+Vector2(1,1),Vector2(30,30)),Color(0.9,0.88,0.63,0.5),false)

func label_at(pos: Vector2, text: String, color: Color) -> void:
	draw_string(font,pos+Vector2(1,1),text,HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("101b17"))
	draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,9,color)

func beacon(cell: Vector2i, title: String, color: Color) -> void:
	var pos=Vector2(cell)*32
	draw_rect(Rect2(pos,Vector2(32,32)),color,false,2)
	draw_line(pos+Vector2(16,4),pos+Vector2(16,27),color)
	draw_line(pos+Vector2(4,16),pos+Vector2(27,16),color)
	label_at(pos+Vector2(-4,-6),title,color)
