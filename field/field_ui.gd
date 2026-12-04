class_name FieldUI
extends CanvasLayer

var root: Control
var prompt: Label
var subtitle: Label
var modal: Control
var body: VBoxContainer
var detector_face: DetectorInterface
var paper: PaperMap
var radio_text: RichTextLabel
var radio_power: Button
var toast_time=0.0
var radio: RadioController
var theme: Theme
var status: Label

func _ready() -> void:
	layer=10
	theme=Theme.new()
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["Consolas","DejaVu Sans Mono"])
	theme.default_font=font
	theme.default_font_size=11
	for kind in ["normal","hover","pressed","focus"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("34432f") if kind=="hover" else Color("222f24")
		style.border_color=Color("84866a")
		style.set_border_width_all(1)
		style.set_content_margin_all(5)
		theme.set_stylebox(kind,"Button",style)
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color("1b281f")
	panel.border_color=Color("697257")
	panel.set_border_width_all(2)
	panel.set_content_margin_all(14)
	theme.set_stylebox("panel","PanelContainer",panel)
	root=Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.theme=theme
	add_child(root)
	prompt=make_label(root,Vector2(12,338),Vector2(610,18),"",10)
	subtitle=make_label(root,Vector2(12,292),Vector2(278,42),"",10)
	subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status=make_label(root,Vector2(8,4),Vector2(624,26),"",9)

func make_label(parent: Node, pos: Vector2, dimensions: Vector2, value: String, font_size: int = 11) -> Label:
	var label=Label.new()
	label.position=pos
	label.size=dimensions
	label.text=value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("d2ceb1"))
	label.add_theme_color_override("font_shadow_color",Color("101b14"))
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",1)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func toast(value: String, seconds: float = 6) -> void:
	subtitle.text=value
	toast_time=seconds

func tick(delta: float) -> void:
	toast_time=maxf(0,toast_time-delta)
	if toast_time==0: subtitle.text=""
	if is_instance_valid(radio_text):
		radio_text.text=radio.visible_text
		radio_power.text="ПИТАНИЕ: ВКЛ" if radio.powered else "ПИТАНИЕ: ВЫКЛ"

func update_status(state: WorldState, detector: MetalDetector, selected: String) -> void:
	var hours=float(state.data.hours)
	status.text="МД %s %d%% %s | БЕЛ %d КР %d [%s] | ЕДА %d / %d%% | БОДР %d%% | %02d:%02d" % ["ВКЛ" if detector.powered else "ВЫКЛ",roundi(state.data.battery*100),"НИЗКИЙ" if state.data.battery<0.15 else "",state.data.stock_white,state.data.stock_red,"Б" if selected=="white" else "К",state.data.food,roundi(state.data.hunger),roundi(state.data.energy),int(hours)%24,int(fmod(hours,1)*60)]

func close() -> void:
	if is_instance_valid(modal): modal.queue_free()
	modal=null
	paper=null
	radio_text=null
	radio_power=null

func device(detector: MetalDetector, show: bool) -> void:
	if is_instance_valid(detector_face):
		detector_face.visible=show
		return
	detector_face=DetectorInterface.new()
	detector_face.detector=detector
	root.add_child(detector_face)
	detector_face.visible=show

func open(title: String) -> void:
	close()
	var panel=PanelContainer.new()
	panel.position=Vector2(105,65)
	panel.size=Vector2(430,230)
	root.add_child(panel)
	modal=panel
	body=VBoxContainer.new()
	body.add_theme_constant_override("separation",7)
	panel.add_child(body)
	text(title,15)

func text(value: String, font_size: int = 11) -> void:
	var label=Label.new()
	label.text=value
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=398
	label.add_theme_font_size_override("font_size",font_size)
	body.add_child(label)

func button(value: String, action: Callable) -> Button:
	var button_value=Button.new()
	button_value.text=value
	button_value.pressed.connect(action)
	body.add_child(button_value)
	return button_value

func map_view(state: WorldState) -> void:
	close()
	paper=PaperMap.new()
	paper.state=state
	root.add_child(paper)
	modal=paper

func radio_view(controller: RadioController) -> void:
	close()
	radio=controller
	var face=RadioFace.new()
	face.position=Vector2(65,40)
	face.size=Vector2(510,260)
	face.radio=radio
	face.mouse_filter=Control.MOUSE_FILTER_STOP
	root.add_child(face)
	modal=face
	radio_power=Button.new()
	radio_power.position=Vector2(145,48)
	radio_power.size=Vector2(131,25)
	radio_power.pressed.connect(func(): radio.powered=not radio.powered)
	face.add_child(radio_power)
	var channel=OptionButton.new()
	channel.position=Vector2(284,48)
	channel.size=Vector2(100,25)
	for name_value in ["ПУСТО","СЕВЕР","МЕСТНЫЙ"]: channel.add_item(name_value)
	channel.selected=radio.channel
	channel.item_selected.connect(func(index): radio.channel=index)
	face.add_child(channel)
	make_label(face,Vector2(398,40),Vector2(85,15),"ГРОМКОСТЬ",8)
	var volume=HSlider.new()
	volume.position=Vector2(398,57)
	volume.size=Vector2(84,18)
	volume.max_value=1
	volume.step=0.01
	volume.value=radio.volume
	volume.value_changed.connect(func(value): radio.volume=value; radio.state.data.radio_volume=value)
	face.add_child(volume)
	radio_text=RichTextLabel.new()
	radio_text.position=Vector2(18,115)
	radio_text.size=Vector2(474,94)
	radio_text.add_theme_font_size_override("normal_font_size",10)
	face.add_child(radio_text)
	var titles=["ПРИЁМ / ПОВТОР","ЗАПИСЬ","ЗАКРЫТЬ"]
	for i in range(3):
		var item=Button.new()
		item.position=Vector2(18+i*160,222)
		item.size=Vector2(153,24)
		item.text=titles[i]
		item.add_theme_font_size_override("font_size",10)
		var index=i
		item.pressed.connect(func():
			if index==0:
				if not radio.listen("ending" if radio.state.data.mission=="completed" else "first"): toast("Включите питание. Найдите канал «Север».")
			elif index==1:
				radio.receiving=false
				radio.visible_text=radio.archive()
			else: radio.state.save(); close())
		face.add_child(item)
