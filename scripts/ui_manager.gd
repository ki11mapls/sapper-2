class_name UIManager
extends CanvasLayer

var root: Control
var hud: Label
var tools_label: Label
var status: Label
var prompt: Label
var modal: PanelContainer
var box: VBoxContainer
var map_panel: PanelContainer
var map_view: TacticalMap
var journal: RichTextLabel
var theme: Theme
var message = ""
var message_time = 0.0
var readout: DeviceReadout

func _ready() -> void:
	layer=10
	theme=Theme.new()
	var mono=SystemFont.new()
	mono.font_names=PackedStringArray(["Consolas","DejaVu Sans Mono"])
	theme.default_font=mono
	theme.default_font_size=11
	for kind in ["normal","hover","pressed","focus","disabled"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("273c30") if kind=="hover" else Color("182720")
		style.border_color=Color("7d9067") if kind=="focus" else Color("4d604c")
		style.set_border_width_all(1)
		style.content_margin_left=8
		style.content_margin_right=8
		style.content_margin_top=5
		style.content_margin_bottom=5
		theme.set_stylebox(kind,"Button",style)
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color(0.055,0.09,0.075,0.97)
	panel.border_color=Color("5e6f53")
	panel.set_border_width_all(1)
	panel.set_content_margin_all(12)
	theme.set_stylebox("panel","PanelContainer",panel)
	theme.set_color("font_color","Label",Color("c3cdb3"))
	theme.set_color("font_color","Button",Color("d0d5b9"))
	root=Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.theme=theme
	add_child(root)
	var top=ColorRect.new()
	top.color=Color(0.035,0.065,0.055,0.95)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom=39
	top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	hud=label(root,Vector2(12,5),Vector2(620,32),"")
	var bottom=ColorRect.new()
	bottom.color=top.color
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top=-63
	bottom.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	tools_label=label(root,Vector2(12,302),Vector2(620,17),"")
	status=label(root,Vector2(12,322),Vector2(620,30),"")
	prompt=label(root,Vector2(12,278),Vector2(620,18),"")
	readout=DeviceReadout.new()
	readout.position=Vector2(466,44)
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	readout.font=mono
	root.add_child(readout)

func label(parent: Node, pos: Vector2, dimensions: Vector2, text: String, size: int = 11) -> Label:
	var item=Label.new()
	item.position=pos
	item.size=dimensions
	item.text=text
	item.add_theme_font_size_override("font_size",size)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func open(title: String) -> void:
	close_map()
	close()
	modal=PanelContainer.new()
	modal.position=Vector2(54,42)
	modal.size=Vector2(532,274)
	root.add_child(modal)
	box=VBoxContainer.new()
	box.add_theme_constant_override("separation",6)
	modal.add_child(box)
	text(title,16)

func text(value: String, size: int = 11) -> Label:
	var item=Label.new()
	item.text=value
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size.x=495
	item.add_theme_font_size_override("font_size",size)
	box.add_child(item)
	return item

func button(value: String, action: Callable) -> Button:
	var item=Button.new()
	item.text=value
	item.alignment=HORIZONTAL_ALIGNMENT_LEFT
	item.pressed.connect(action)
	box.add_child(item)
	return item

func close() -> void:
	if is_instance_valid(modal):
		modal.queue_free()
	modal=null

func notify(value: String) -> void:
	message=value
	message_time=6

func update(delta: float, state: GameState, gear: EquipmentSystem, world: WorldView) -> void:
	readout.gear=gear
	readout.scans=world.measurements
	readout.visible=state.mode=="operation" and not is_instance_valid(modal) and not is_instance_valid(map_panel)
	readout.queue_redraw()
	message_time=maxf(0,message_time-delta)
	var name="ОПЕРАТИВНАЯ БАЗА" if state.mode=="base" else ("ЗАЧИСТКА СЕКТОРА" if state.contract_id=="clearance" else "БЕЗОПАСНЫЙ КОРИДОР")
	var progress=""
	if state.mode=="operation":
		progress="ГОТОВО → ЭВАКУАЦИЯ [E]" if state.task_complete else ("Осталось: %d" % ContractManager.remaining(world.grid) if state.contract_id=="clearance" else "Маршрут A → B / сдача [E]")
	hud.text="S A P P E R  /  %s  /  %d кр.\nОЗ %03d   МОД %02d   %s" % [name,state.progress.credits,state.health,state.modules,progress]
	var parts: Array[String]=[]
	for i in range(5):
		var id: String=gear.ids[i]
		var names=["М-01","Д-02","К-03","МОДУЛЬ","МАРШРУТ"]
		var suffix=""
		if i<3: suffix=" %d" % gear.charge[id] if id in state.progress.loadout else " ×"
		parts.append(("▸" if i==gear.selected else " ")+str(i+1)+":"+names[i]+suffix)
	tools_label.text="  ".join(parts)
	status.text=message if message_time>0 else "ЛКМ прибор / ПКМ отметка   Q сетка   Tab карта   E действие\nWASD движение • 1–5 прибор • Esc пауза • F1 справка"
	if state.debug_enabled:
		status.text="DEV seed=%d rev=%d task=%s | F6 seed+1 F7 ресурс F8 сверка" % [state.seed_value,world.grid.revision,state.task_complete]
	if is_instance_valid(map_view):
		map_view.queue_redraw()
		update_journal(world)

func open_map(world: WorldView, gear: EquipmentSystem, callback: Callable) -> void:
	map_panel=PanelContainer.new()
	var map_style=theme.get_stylebox("panel","PanelContainer").duplicate()
	map_style.set_content_margin_all(6)
	map_panel.add_theme_stylebox_override("panel",map_style)
	map_panel.position=Vector2(12,43)
	map_panel.size=Vector2(616,250)
	root.add_child(map_panel)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	map_panel.add_child(row)
	map_view=TacticalMap.new()
	map_view.world=world
	map_view.equipment=gear
	map_view.cell_action.connect(callback)
	row.add_child(map_view)
	journal=RichTextLabel.new()
	journal.custom_minimum_size=Vector2(324,240)
	journal.add_theme_font_size_override("normal_font_size",10)
	journal.scroll_active=true
	row.add_child(journal)
	update_journal(world)

func update_journal(world: WorldView) -> void:
	var lines="АНАЛИТИКА / SEED %d\nA=(5,40)  B=(38,8)\nСектор: (19,18)…(24,23)\n5 + ЛКМ/drag: маршрут; ПКМ: стереть.\nПКМ с прибором: + / ! / ? / убрать.\nОтметки — ваши гипотезы.\nИзмерения обновлены: rev %d\nМ-01: сумма 3×3 | Д-02: расстояние\nК-03: опасные / безопасные\nTab: закрыть  •  E: сдать маршрут\n──────── ЖУРНАЛ / прокрутка ────────\n" % [world.state.seed_value,world.grid.revision]
	var records=world.measurements.records
	for i in range(records.size()-1,-1,-1):
		var r: Dictionary=records[i]
		lines+="(%02d,%02d) %-8s → %s\n" % [r.cell.x,r.cell.y,r.device,MeasurementSystem.reading(r)]
	if journal.text!=lines: journal.text=lines

func close_map() -> void:
	if is_instance_valid(map_panel): map_panel.queue_free()
	map_panel=null
	map_view=null
