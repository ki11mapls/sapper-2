class_name FieldWorld
extends Node2D

var state: WorldState
var dugout=true
var player: PlayerController
var camera: Camera2D
var detector: MetalDetector
var flags: FlagSystem
var route: RouteMarkerSystem
var objects: Array[Dictionary]=[]
var interactables: Dictionary={}
var obstacles: Array[Rect2]=[]
var scenery: Array[Dictionary]=[]
var water: Array[Rect2]=[]
var time=0.0
var shake=0.0
var flash=0.0
var atlas: Texture2D=preload("res://assets/field_atlas.png")
var font: Font
var light: ShaderMaterial
const DUGOUT_OBJECTS={"radio":Vector2(260,132),"map":Vector2(355,133),"cabinet":Vector2(476,141),"bed":Vector2(136,210),"bench":Vector2(448,245),"exit":Vector2(319,278),"test":Vector2(365,225)}

func setup(game: WorldState, inside: bool, instrument: MetalDetector) -> void:
	state=game
	dugout=inside
	detector=instrument
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Consolas","DejaVu Sans Mono"])
	if dugout: build_dugout()
	else: build_swamp()
	for rect in obstacles:
		var body=StaticBody2D.new()
		body.position=rect.get_center()
		body.collision_layer=1
		body.collision_mask=0
		var collider=CollisionShape2D.new()
		var shape=RectangleShape2D.new()
		shape.size=rect.size
		collider.shape=shape
		body.add_child(collider)
		add_child(body)
	player=create_player()
	player.position=Vector2(310,220) if dugout else MissionManager.START
	player.speed=float(state.config.movement.walking)
	add_child(player)
	camera=Camera2D.new()
	camera.position=Vector2(320,180) if dugout else player.position
	camera.limit_left=0
	camera.limit_top=0
	camera.limit_right=640 if dugout else 1344
	camera.limit_bottom=360 if dugout else 1344
	add_child(camera)
	if not dugout:
		flags=FlagSystem.new()
		flags.state=state
		flags.geometry=self
		add_child(flags)
		flags.restore()
		route=RouteMarkerSystem.new()
		route.state=state
		route.geometry=self
		add_child(route)
		flags.changed.connect(route.restore)
	var layer=CanvasLayer.new()
	layer.layer=2
	add_child(layer)
	var shade=ColorRect.new()
	shade.size=Vector2(640,360)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	light=ShaderMaterial.new()
	light.shader=preload("res://assets/shelter_light.gdshader")
	shade.material=light
	layer.add_child(shade)
	var sensed: Array[Dictionary]=[]
	if dugout:
		sensed.append({"position":DUGOUT_OBJECTS.test,"SignalProfile":"mixed","AnomalyCategory":"scrap","SignalStrength":0.9,"SignalStability":0.8})
	else:
		sensed.assign(objects)
	detector.objects=sensed

func add_prop(kind: int, pos: Vector2, solid: bool = false) -> void:
	scenery.append({"kind":kind,"position":pos})
	if solid or (not dugout and kind in [3,4,5,10]):
		var footprint=Rect2(-5,-6,10,12) if kind in [0,1] else Rect2(-25,-14,50,21)
		obstacles.append(Rect2(pos+footprint.position,footprint.size))

func create_player() -> PlayerController:
	return PlayerController.new()

func build_dugout() -> void:
	interactables=DUGOUT_OBJECTS.duplicate()
	obstacles=[Rect2(64,53,512,40),Rect2(64,53,28,246),Rect2(550,53,26,246),Rect2(64,290,226,20),Rect2(349,290,227,20),Rect2(232,108,52,24),Rect2(326,108,52,24),Rect2(105,167,42,65),Rect2(452,118,48,22),Rect2(424,211,52,20),Rect2(0,320,640,40),Rect2(484,241,43,23),Rect2(222,153,29,25)]
	for row in [[8,Vector2(258,126)],[8,Vector2(352,126)],[12,Vector2(258,115)],[13,Vector2(352,116)],[6,Vector2(477,133)],[7,Vector2(127,221)],[9,Vector2(450,225)],[11,Vector2(407,146)],[10,Vector2(505,257)],[15,Vector2(236,177)],[14,Vector2(320,287)]]: add_prop(row[0],row[1])

func build_swamp() -> void:
	interactables={"entry":MissionManager.START,"document":MissionManager.STATION,"relay":MissionManager.STATION+Vector2(-52,22)}
	objects=[]
	obstacles=[Rect2(-32,-32,1408,64),Rect2(-32,1312,1408,64),Rect2(-32,0,64,1344),Rect2(1312,0,64,1344)]
	for x in range(520,940,32):
		if x>700 and x<800: continue
		obstacles.append(Rect2(x-2,914,4,8))
		obstacles.append(Rect2(x,916,28,5))
	water=[Rect2(370,810,190,115),Rect2(540,570,180,90),Rect2(900,420,150,110),Rect2(190,350,240,135),Rect2(1070,920,180,160)]
	# Two authored dry ways, a western causeway and an eastern wreck trail.
	for y in range(100,1250,73):
		for x in range(100,1270,85):
			var p=Vector2(x+(y%31),y+(x%29))
			if p.distance_to(MissionManager.START)<90 or p.distance_to(MissionManager.STATION)<130: continue
			if absf(p.x-(290+(1190-p.y)*0.82))<100: continue
			if absf(p.x-420)<55 or absf(p.y-340)<55 or absf(p.y-270)<45: continue
			add_prop(0 if (x+y)%3!=0 else 1,p,true)
	for pond in water:
		for i in range(5): add_prop(2,pond.position+Vector2(i*35,pond.size.y+10))
	for row in [[3,Vector2(970,810)],[3,Vector2(605,730)],[4,Vector2(710,405)],[4,Vector2(1020,310)],[5,Vector2(1115,200)],[5,Vector2(1179,200)],[4,Vector2(1243,200)],[10,Vector2(1168,270)],[1,Vector2(215,1100)]]: add_prop(row[0],row[1])
	scenery.sort_custom(func(a,b): return a.position.y<b.position.y)
	finalize_geometry()
	objects=HazardGeneration.generate(state,self)
	for id in ["cache_west","cache_east"]:
		if not id in state.data.loot: interactables[id]=Vector2(450,1030) if id=="cache_west" else Vector2(1020,350)

func traversable(point_value: Vector2) -> bool:
	for rect in obstacles:
		if rect.grow(7).has_point(point_value): return false
	return true

func finalize_geometry() -> void:
	pass

func surface(pos: Vector2) -> String:
	if dugout: return "wood"
	for pond in water:
		if pond.has_point(pos): return "water"
	return "mud" if int(pos.x+pos.y)%3==0 else "grass"

func _process(delta: float) -> void:
	if player==null: return
	time+=delta
	shake=maxf(0,shake-delta)
	flash=maxf(0,flash-delta)
	if not dugout: camera.position=player.position.round()
	camera.offset=Vector2(randf_range(-3,3),randf_range(-3,3)) if shake>0 else Vector2.ZERO
	detector.coil=player.position+player.heading.rotated(sin(detector.clock*3)*0.28)*30
	player.tool_coil=detector.coil-player.position
	light.set_shader_parameter("shelter",dugout)
	light.set_shader_parameter("clock",time)
	light.set_shader_parameter("lamp",bool(state.data.lamp))
	light.set_shader_parameter("flash",flash)
	light.set_shader_parameter("operator_position",(get_viewport_transform()*player.position)/Vector2(640,360))
	light.set_shader_parameter("direction",player.heading)
	queue_redraw()

func prop(kind: int, pos: Vector2) -> void:
	draw_texture_rect_region(atlas,Rect2(pos+Vector2(-32,-54),Vector2(64,64)),Rect2((kind%8)*64,64+(kind/8 as int)*64,64,64))

func _draw() -> void:
	if player==null: return
	if dugout:
		draw_rect(Rect2(0,0,640,360),Color("101713"))
		for y in range(2,10):
			for x in range(2,18):
				draw_texture_rect_region(atlas,Rect2(x*32,y*32,32,32),Rect2((5 if y<3 else 6)*32,0,32,32))
		for x in range(70,575,37):
			draw_rect(Rect2(x,55,8,36),Color("343829"))
			draw_line(Vector2(x+2,56),Vector2(x+2,90),Color("87734b"),2)
		for x in [80,554]:
			draw_rect(Rect2(x,75,9,218),Color("292f23"))
			draw_line(Vector2(x+2,75),Vector2(x+2,290),Color("6e603e"),2)
		for item in scenery: prop(item.kind,item.position)
		# Cable, tin cup, discarded gloves, boots, test fixture.
		draw_polyline(PackedVector2Array([Vector2(259,140),Vector2(253,154),Vector2(281,159),Vector2(294,137)]),Color("252d25"),2)
		draw_rect(Rect2(384,113,6,7),Color("929379"))
		draw_circle(DUGOUT_OBJECTS.test,7,Color("636b53"))
		draw_arc(DUGOUT_OBJECTS.test,9,0,TAU,12,Color("373f32"),2)
		draw_string(font,Vector2(292,317),"НАРУЖУ",HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("8c8966"))
	else:
		var visible=Rect2i(Vector2i((camera.position-Vector2(352,220))/32),Vector2i(24,16))
		for y in range(maxi(0,visible.position.y),mini(42,visible.end.y)):
			for x in range(maxi(0,visible.position.x),mini(42,visible.end.x)):
				var p=Vector2(x*32,y*32)
				var tile=0 if (x*7+y*13)%5!=0 else 3
				if absf((x*32)-(290+(1190-y*32)*0.82))<44: tile=1
				if absf(x*32-420)<24 or (absf(y*32-340)<24 and x>12): tile=4
				for pond in water:
					if pond.has_point(p+Vector2(16,16)): tile=2
				draw_texture_rect_region(atlas,Rect2(p,Vector2(32,32)),Rect2((tile+((x+y)%2)*8)*32,0,32,32))
				if tile==2:
					var offset=round(sin(time*1.7+x+y)*3)
					draw_line(p+Vector2(7,12+offset),p+Vector2(18,12+offset),Color(0.5,0.6,0.5,0.24))
		for id in ["cache_west","cache_east"]:
			if interactables.has(id): prop(10,interactables[id])
		# Broken fence, culvert, evidence of people.
		for x in range(520,940,32):
			if x>700 and x<800: continue
			draw_line(Vector2(x,920),Vector2(x,901),Color("5d6651"),2)
			draw_line(Vector2(x,906),Vector2(x+28,910),Color("65705a"))
		for item in scenery:
			if item.position.distance_to(camera.position)<470:
				var offset=Vector2(round(sin(time*2+item.position.x)),0) if item.kind==2 else Vector2.ZERO
				prop(item.kind,item.position+offset)
		for p in [MissionManager.START,MissionManager.STATION]:
			draw_line(p+Vector2(-13,10),p+Vector2(-13,-18),Color("7d7959"),2)
			draw_rect(Rect2(p+Vector2(-19,-18),Vector2(13,8)),Color("b0a27a"))
		if not state.data.document:
			draw_rect(Rect2(MissionManager.STATION+Vector2(-5,-6),Vector2(11,8)),Color("aaa381"))
		# Pipes, old tank and faded station sign.
		draw_line(Vector2(1114,211),Vector2(1114,230),Color("727563"),6)
		draw_line(Vector2(1114,230),Vector2(1072,230),Color("727563"),6)
		draw_line(Vector2(1114,228),Vector2(1072,228),Color("96957a"),1)
		draw_rect(Rect2(1192,147,37,42),Color("4d5b50"))
		draw_arc(Vector2(1210,148),18,PI,TAU,16,Color("818975"),2)
		for y in [157,174,188]: draw_line(Vector2(1192,y),Vector2(1229,y),Color("293b32"),2)
		draw_rect(Rect2(1096,162,100,12),Color("343f32"))
		draw_string(font,Vector2(1100,171),"НАСОСНАЯ / 04",HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("b0ab83"))
		for i in range(65):
			var p=camera.position-Vector2(350,210)+Vector2(fmod(i*113-time*36,720),fmod(i*71+time*125,430))
			draw_line(p.round(),(p+Vector2(-2,6)).round(),Color(0.6,0.68,0.62,0.12))

func segment_clear(a: Vector2,b: Vector2) -> bool:
	for rect in obstacles:
		var r=rect.grow(7)
		if r.has_point(a) or r.has_point(b): return false
		var corners=[r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
		for i in range(4):
			if Geometry2D.segment_intersects_segment(a,b,corners[i],corners[(i+1)%4])!=null: return false
	return true
