class_name PaperMap
extends Control

var state: WorldState
var font: Font
func _ready() -> void:
	position=Vector2(99,28)
	size=Vector2(442,298)
	mouse_filter=Control.MOUSE_FILTER_STOP
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Consolas"])

func plot(p: Vector2) -> Vector2:
	return Vector2(64,22)+p/1344*Vector2(310,252)

func _draw() -> void:
	draw_rect(Rect2(4,5,442,298),Color(0,0,0,0.55))
	draw_rect(Rect2(0,0,442,298),Color("ada581"))
	for i in range(100):
		var p=Vector2((i*77)%440,(i*53)%296)
		draw_line(p,p+Vector2(7,1),Color("a59e7c"))
	for x in [146,294]: draw_line(Vector2(x,1),Vector2(x+2,296),Color("928d6e"))
	draw_string(font,Vector2(16,18),"РАЙОН НАСОСНОЙ / СХЕМА ПО ПАМЯТИ",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("373f32"))
	for pond in [Rect2(370,810,190,115),Rect2(540,570,180,90),Rect2(900,420,150,110),Rect2(190,350,240,135)]:
		draw_rect(Rect2(plot(pond.position),pond.size/1344*Vector2(310,252)),Color("798c83"))
	for i in range(40):
		var p=plot(Vector2(90+(i*151)%1150,80+(i*197)%1170))
		draw_line(p+Vector2(-3,4),p+Vector2(0,-3),Color("666f54"))
		draw_line(p+Vector2(0,-3),p+Vector2(3,4),Color("666f54"))
	draw_polyline(PackedVector2Array([plot(Vector2(288,1190)),plot(Vector2(530,940)),plot(Vector2(760,680)),plot(Vector2(980,430)),plot(Vector2(1140,240))]),Color("7d795e"),2)
	for p in [MissionManager.START,MissionManager.STATION]: draw_arc(plot(p),5,0,TAU,12,Color("854e3d"),1)
	draw_string(font,plot(MissionManager.START)+Vector2(-30,16),"лесная кромка",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("3a4434"))
	draw_string(font,plot(MissionManager.STATION)+Vector2(-30,-9),"насосная",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("3a4434"))
	for edge in state.data.connections:
		draw_line(plot(WorldState.point(state.data.flags[edge[0]].position)),plot(WorldState.point(state.data.flags[edge[1]].position)),Color("895c43"))
	for flag in state.data.flags:
		var pos=plot(WorldState.point(flag.position))
		draw_circle(pos,2,Color("ded7bc") if flag.type=="white" else Color("874935"))
	draw_string(font,Vector2(14,280),"Чужих отметок нет. Дорога на схеме приблизительная.",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("4f5542"))
	draw_string(font,Vector2(14,292),"4 / ПКМ / Esc — свернуть",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("4f5542"))
