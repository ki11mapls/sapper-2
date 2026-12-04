class_name RadioFace
extends Control
var radio: RadioController
var font: Font
func _ready() -> void:
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Consolas"])
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void: queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0,0,510,260),Color("3d4c38"))
	draw_rect(Rect2(4,4,502,252),Color("7b8060"),false,2)
	for i in range(50):
		var p=Vector2(7+(i*79)%490,8+(i*47)%242)
		draw_line(p,p+Vector2(5,1),Color("596246"))
	var receiver=GameArt.texture("equipment",0,0,0)
	var bounds=GameArt.bounds(receiver)
	var scale_factor=minf(112/bounds.size.x,90/bounds.size.y)
	draw_texture_rect(receiver,Rect2(Vector2(18,16)-bounds.position*scale_factor,receiver.get_size()*scale_factor),false)
	for p in [Vector2(10,10),Vector2(500,10),Vector2(10,249),Vector2(500,249)]: draw_circle(p,3,Color("1e2b21"))
	draw_rect(Rect2(143,17,347,22),Color("202e24"))
	draw_string(font,Vector2(153,32),"СЕВЕР / ПОЛЕВОЙ ПРИЁМНИК Р-12",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("b3b283"))
	for i in range(12): draw_rect(Rect2(149+i*9,88,6,9),Color("b1b580") if radio.quality>float(i)/12 and radio.powered else Color("293a2b"))
	draw_string(font,Vector2(271,97),"ПРИЁМ" if radio.receiving else "ЭФИР",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("bab58b"))
