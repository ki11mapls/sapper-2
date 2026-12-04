class_name DeviceReadout
extends Control

var gear: EquipmentSystem
var scans: MeasurementSystem
var font: Font

func _draw() -> void:
	if gear==null or gear.selected>2: return
	var id: String=gear.ids[gear.selected]
	var definition=gear.definition(id)
	var colors=[Color("9fbc84"),Color("80b7bc"),Color("d4b377")]
	var color: Color=colors[gear.selected]
	draw_rect(Rect2(0,0,162,43),Color(0.04,0.07,0.06,0.94))
	draw_rect(Rect2(0,0,162,43),color*Color(1,1,1,0.55),false)
	draw_string(font,Vector2(7,11),definition.name,HORIZONTAL_ALIGNMENT_LEFT,-1,9,color)
	var values: Array=[]
	for i in range(scans.records.size()-1,-1,-1):
		if scans.records[i].device==id:
			values=scans.records[i].values
			break
	if values.is_empty():
		draw_string(font,Vector2(7,25),"ОЖИДАНИЕ ИЗМЕРЕНИЯ",HORIZONTAL_ALIGNMENT_LEFT,-1,9,color)
	elif id=="pulse":
		for i in range(9): draw_rect(Rect2(7+i*10,17,7,8),color if i<int(values[0]) else Color("2d3b2e"))
		draw_string(font,Vector2(106,25),"Σ %d"%values[0],HORIZONTAL_ALIGNMENT_LEFT,-1,10,color)
	elif id=="distance":
		draw_line(Vector2(7,26),Vector2(94,26),color)
		for i in range(10): draw_line(Vector2(7+i*9,21),Vector2(7+i*9,26),color)
		var distance=int(values[0])
		if distance>=0: draw_circle(Vector2(7+mini(distance,9)*9,20),2,color)
		draw_string(font,Vector2(103,25),"d="+(str(distance) if distance>=0 else "∞"),HORIZONTAL_ALIGNMENT_LEFT,-1,10,color)
	else:
		draw_string(font,Vector2(7,26),"О:%d"%values[0],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("d18a69"))
		draw_string(font,Vector2(77,26),"Б:%d"%values[1],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("8cbea2"))
	var fill=float(gear.charge[id])/float(definition.capacity)
	draw_rect(Rect2(7,34,148,3),Color("2a392e"))
	draw_rect(Rect2(7,34,148*fill,3),color)
