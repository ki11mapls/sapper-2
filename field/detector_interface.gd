class_name DetectorInterface
extends Control

var detector: MetalDetector
var power: Button
var volume: HSlider
var font: Font

func _ready() -> void:
	position=Vector2(300,259)
	size=Vector2(330,93)
	mouse_filter=Control.MOUSE_FILTER_STOP
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Consolas"])
	power=Button.new()
	power.position=Vector2(185,31)
	power.size=Vector2(55,23)
	power.add_theme_font_size_override("font_size",10)
	power.pressed.connect(func(): detector.state.data.detector_power=not detector.state.data.detector_power; detector.state.save())
	add_child(power)
	volume=HSlider.new()
	volume.position=Vector2(250,35)
	volume.size=Vector2(65,18)
	volume.min_value=0
	volume.max_value=1
	volume.step=0.01
	volume.value=float(detector.state.data.detector_volume)
	volume.value_changed.connect(func(value): detector.state.data.detector_volume=value)
	add_child(volume)

func _process(_delta: float) -> void:
	power.text="ВКЛ" if detector.state.data.detector_power else "ВЫКЛ"
	queue_redraw()

func _draw() -> void:
	if detector==null: return
	draw_rect(Rect2(2,3,326,89),Color("101b15"))
	draw_rect(Rect2(0,0,326,88),Color("46523b"))
	draw_rect(Rect2(3,3,320,82),Color("515b40"),false,2)
	for i in range(34):
		var p=Vector2(10+(i*73)%306,5+(i*37)%77)
		draw_line(p,p+Vector2(3+(i%6),1),Color("697054") if i%2==0 else Color("303f2d"))
	for p in [Vector2(7,7),Vector2(318,7),Vector2(7,79),Vector2(318,79)]:
		draw_circle(p,2,Color("232f25")); draw_line(p-Vector2(1,0),p+Vector2(1,0),Color("949779"))
	draw_rect(Rect2(15,14,151,62),Color("242f25"))
	draw_rect(Rect2(19,18,143,54),Color("c2b992"))
	var center=Vector2(90,69)
	for i in range(13):
		var angle=PI+float(i)/12*PI
		draw_line(center+Vector2.from_angle(angle)*48,center+Vector2.from_angle(angle)*(42 if i%3==0 else 45),Color("4d5140"))
	var needle_angle=PI+clampf(detector.needle,0,1)*PI
	draw_line(center,center+Vector2.from_angle(needle_angle)*45,Color("813f32"),1)
	draw_circle(center,3,Color("464936"))
	draw_string(font,Vector2(187,16),"МД-01 / ПОЛЕВОЙ",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("c0b58a"))
	draw_string(font,Vector2(252,29),"ЗВУК",HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("b8af88"))
	for i in range(4): draw_rect(Rect2(188+i*10,66,7,5),Color("a4b67c") if float(detector.state.data.battery)>i*0.25 else Color("2b392a"))
	draw_circle(Vector2(240,68),2,Color("b5bc7b") if detector.powered else Color("273329"))
	draw_string(font,Vector2(252,73),"ПКМ убрать",HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("bbb08a"))
