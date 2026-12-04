extends FieldWorld
## Production visual layer; world rules and save state remain in FieldWorld.
const Art=preload("res://field/art_catalog.gd")
var art_props: Array[Sprite2D]=[]

func build_dugout() -> void:
	super.build_dugout()
	obstacles.erase(Rect2(222,153,29,25)) # no matching stool in the new furniture kit

func add_prop(kind: int, pos: Vector2, solid: bool = false) -> void:
	super.add_prop(kind,pos,solid)
	if solid and kind in [0,1]:
		obstacles.erase(Rect2(pos+Vector2(-5,-6),Vector2(10,12)))
		obstacles.append(Rect2(pos+Vector2(-9,-7),Vector2(18,12)))

func finalize_geometry() -> void:
	# Remove footprints for the old three-block station and its invisible crate.
	for anchor in [Vector2(1115,200),Vector2(1179,200),Vector2(1243,200),Vector2(1168,270)]:
		obstacles.erase(Rect2(anchor+Vector2(-25,-14),Vector2(50,21)))
	obstacles.append(Rect2(1086,185,158,29))
	obstacles.append(Rect2(1087,229,26,8))
	for anchor in [Vector2(450,1030),Vector2(1020,350)]:
		obstacles.append(Rect2(anchor+Vector2(-15,-12),Vector2(30,14)))

func create_player() -> PlayerController:
	return preload("res://field/visual_player.gd").new()

func setup(game: WorldState, inside: bool, instrument: MetalDetector) -> void:
	super.setup(game,inside,instrument)
	y_sort_enabled=true
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	light.shader=preload("res://assets/game_light.gdshader")
	if is_instance_valid(route): route.z_index=1
	if is_instance_valid(flags):
		flags.z_index=5
		flags.y_sort_enabled=true
	if dugout:
		place("furniture",2,Vector2(258,139),39)
		place("furniture",2,Vector2(352,139),39)
		place("furniture",0,Vector2(127,232),65)
		place("furniture",1,Vector2(477,148),67)
		place("furniture",3,Vector2(450,245),47)
		place("furniture",4,Vector2(505,272),30)
		place("furniture",5,Vector2(407,136),25)
		# Items on tables share the table's sort origin, with a local visual offset.
		var receiver=place("equipment",0,Vector2(258,139),26)
		receiver.offset+=Vector2(0,-7)/receiver.scale
		var chart=place("equipment",1,Vector2(352,139),22)
		chart.offset+=Vector2(3,-6)/chart.scale
		place("equipment",5,DUGOUT_OBJECTS.test,16)
	else:
		for item in scenery:
			match item.kind:
				0,1: place("vegetation",item.kind,item.position,145 if item.kind==0 else 130)
				2: place("vegetation",3,item.position,55)
				3: place("outside",0,item.position,32)
				4:
					if item.position.x<1100: place("vegetation",2,item.position,33)
				5: pass # the complete station replaces the three prototype blocks
				10: pass # interactive supplies are drawn from their persistent state
		place("pump",0,Vector2(1168,220),122)
		place("outside",2,Vector2(1100,237),29)
		for p in [MissionManager.START,MissionManager.STATION]: place("equipment",3,p,28)
		for pond in water:
			for i in range(ceili(pond.size.x/48)):
				var sprite=place("transitions",1,pond.position+Vector2(i*48,pond.size.y+8),32)
				sprite.z_index=-3
	queue_redraw()

func place(sheet: String, index: int, anchor: Vector2, height: float) -> Sprite2D:
	var image=Art.texture(sheet,0,0,index)
	var box=Art.bounds(image)
	var scale_factor=height/maxf(1,box.size.y)
	var sprite=Sprite2D.new()
	sprite.texture=image
	sprite.centered=false
	sprite.offset=-Vector2(box.get_center().x,box.end.y)
	sprite.position=anchor
	sprite.scale=Vector2.ONE*scale_factor
	sprite.z_index=5
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	art_props.append(sprite)
	return sprite

func stamp(sheet: String, index: int, point: Vector2, height: float) -> void:
	var image=Art.texture(sheet,0,0,index)
	var box=Art.bounds(image)
	var factor=height/maxf(1,box.size.y)
	draw_texture_rect(image,Rect2(point-Vector2(box.get_center().x,box.end.y)*factor,image.get_size()*factor),false)

func tile(index: int, rect: Rect2) -> void:
	draw_texture_rect(Art.texture("terrain",0,0,index),rect,false)

func _draw() -> void:
	if player==null: return
	if dugout:
		for y in range(2,10):
			for x in range(2,18): tile(3,Rect2(x*32,y*32,32,32))
		for x in range(2,18): tile(4,Rect2(x*32,53,32,40))
		for y in range(3,11):
			tile(4,Rect2(64,y*27,28,27))
			tile(4,Rect2(550,y*27,26,27))
		for x in range(2,9): tile(4,Rect2(x*32,290,32,23))
		for x in range(11,18): tile(4,Rect2(x*32,290,32,23))
		draw_string(font,Vector2(293,309),"ВЫХОД / E",HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("b8aa7b"))
	else:
		var begin=Vector2i((camera.position-Vector2(352,220))/32)
		for y in range(maxi(0,begin.y),mini(42,begin.y+16)):
			for x in range(maxi(0,begin.x),mini(42,begin.x+24)):
				var p=Vector2(x*32,y*32)
				var kind=1
				if absf(p.x-(290+(1190-p.y)*0.82))<44 or absf(p.x-420)<24 or (absf(p.y-340)<24 and x>12): kind=5
				for pond in water:
					if pond.has_point(p+Vector2(16,16)): kind=2
				tile(kind,Rect2(p,Vector2(32,32)))
		for anchor in [Vector2(450,1030),Vector2(1020,350)]:
			stamp("furniture",4,anchor,30)
		if not state.data.document: stamp("equipment",1,MissionManager.STATION,12)
		# Fence boards retain their existing geometry and ground-aligned collision.
		for x in range(520,940,32):
			if x>700 and x<800: continue
			stamp("outside",0,Vector2(x+12,920),15)
		for i in range(65):
			var p=camera.position-Vector2(350,210)+Vector2(fmod(i*113-time*36,720),fmod(i*71+time*125,430))
			draw_line(p.round(),(p+Vector2(-2,6)).round(),Color(0.6,0.68,0.62,0.12))
