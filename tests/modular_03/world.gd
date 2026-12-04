extends FieldWorld
const Art=preload("res://tests/modular_03/art.gd")
func setup(game: WorldState, inside: bool, instrument: MetalDetector) -> void:
	super.setup(game,inside,instrument)
	light.shader=load("res://tests/modular_03/light.gdshader")
	player.set_script(load("res://tests/modular_03/player.gd"))
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
func stamp(sheet: String, cell: int, columns: int, index: int, point: Vector2, height: float) -> void:
	var image=Art.texture(sheet,cell,columns,index)
	var box=Art.bounds(image)
	var factor=height/maxf(box.size.y,1)
	draw_texture_rect(image,Rect2(point-Vector2(box.get_center().x,box.end.y)*factor,image.get_size()*factor),false)
func tile(index: int, rect: Rect2) -> void:
	draw_texture_rect(Art.texture("terrain",128,3,index),rect,false)
func _draw() -> void:
	if player==null:return
	if dugout:
		for y in range(2,10):
			for x in range(2,18):tile(3,Rect2(x*32,y*32,32,32))
		for x in range(2,18):tile(4,Rect2(x*32,53,32,40))
		for y in range(3,10):
			tile(4,Rect2(64,y*27,28,27));tile(4,Rect2(550,y*27,26,27))
		stamp("furniture",128,3,2,Vector2(310,139),48)
		stamp("furniture",128,3,0,Vector2(130,232),65)
		stamp("furniture",128,3,1,Vector2(477,148),67)
		stamp("furniture",128,3,3,Vector2(450,245),47)
		stamp("furniture",128,3,4,Vector2(510,272),30)
		stamp("furniture",128,3,5,Vector2(322,99),25)
		stamp("equipment",128,3,0,DUGOUT_OBJECTS.radio,26)
		stamp("equipment",128,3,1,DUGOUT_OBJECTS.map,22)
		stamp("equipment",128,3,5,DUGOUT_OBJECTS.test,16)
	else:
		var begin=Vector2i((camera.position-Vector2(352,220))/32)
		for y in range(maxi(0,begin.y),mini(42,begin.y+16)):
			for x in range(maxi(0,begin.x),mini(42,begin.x+24)):
				var p=Vector2(x*32,y*32)
				var kind=1
				if absf(p.x-(290+(1190-p.y)*0.82))<44 or absf(p.x-420)<24 or (absf(p.y-340)<24 and x>12):kind=5
				for pond in water:
					if pond.has_point(p+Vector2(16,16)):kind=2
				tile(kind,Rect2(p,Vector2(32,32)))
		for pond in water:
			for i in range(int(pond.size.x/48)+1):stamp("transitions",128,2,1,pond.position+Vector2(i*48,pond.size.y+8),32)
		for item in scenery:
			if item.position.distance_to(camera.position)>480:continue
			match item.kind:
				0,1:stamp("vegetation",256,2,item.kind,item.position,145 if item.kind==0 else 130)
				2:stamp("vegetation",256,2,3,item.position,55)
				3:stamp("outside",128,2,0,item.position,32)
				4:stamp("vegetation",256,2,2,item.position,33)
				5:stamp("outside",128,2,1,item.position,54)
				10:stamp("outside",128,2,3,item.position,22)
		stamp("pump",384,1,0,Vector2(1168,220),122)
		stamp("outside",128,2,2,Vector2(1100,242),29)
		if not state.data.document:stamp("equipment",128,3,1,MissionManager.STATION,12)
		for p in [MissionManager.START,MissionManager.STATION]:stamp("equipment",128,3,3,p,28)
		if is_instance_valid(flags):
			for flag in flags.get_children():
				if flag is PhysicalFlag:
					flag.visible=false
					stamp("equipment",128,3,3,flag.position,25)
