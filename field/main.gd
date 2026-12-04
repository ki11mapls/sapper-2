extends Node2D

var state: WorldState
var gear=EquipmentController.new()
var detector: MetalDetector
var detector_audio: DetectorAudioController
var radio: RadioController
var ambient: AmbientAudioController
var world: FieldWorld
var ui: FieldUI
var paused=false
var autosave=0.0
var hazard_latched=false
var hit_timer=0.0
var last_hint=""
var dying=false
var flag_type="white"

func _ready() -> void:
	state=WorldState.new()
	detector=MetalDetector.new()
	detector.state=state
	add_child(detector)
	detector_audio=DetectorAudioController.new()
	detector_audio.detector=detector
	add_child(detector_audio)
	radio=RadioController.new()
	radio.state=state
	radio.volume=float(state.data.radio_volume)
	radio.message_received.connect(_message_received)
	add_child(radio)
	ambient=AmbientAudioController.new()
	ambient.state=state
	ambient.radio=radio
	add_child(ambient)
	ui=FieldUI.new()
	add_child(ui)
	change_level(state.data.location=="dugout",true)
	ui.toast("E — взаимодействие. Радиостанция стоит на столе.",8)
	get_tree().auto_accept_quit=false

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		persist()
		get_tree().quit()

func persist() -> void:
	if state==null or world==null: return
	state.data.position=WorldState.pack(world.player.position)
	state.save()

func change_level(inside: bool, resume: bool = false) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	ui.close()
	gear.expanded=false
	paused=false
	world=load("res://scenes/dugout.tscn" if inside else "res://scenes/swamp_operation.tscn").instantiate()
	add_child(world)
	world.setup(state,inside,detector)
	if resume and state.data.position.size()==2:
		var saved_position=WorldState.point(state.data.position)
		if world.traversable(saved_position): world.player.position=saved_position
	state.data.location="dugout" if inside else "swamp"
	state.data.position=[]
	ambient.inside=inside
	hazard_latched=false
	state.save()

func _process(delta: float) -> void:
	if world==null: return
	var blocked=paused or dying or is_instance_valid(ui.modal)
	world.player.frozen=blocked
	detector.paused=dying or paused or (is_instance_valid(ui.modal) and not ui.modal is RadioFace)
	ambient.paused=paused
	radio.set_process(not paused)
	world.player.held_item=gear.selected if state.data.prepared else -1
	world.player.tool_power=detector.powered
	world.player.speed=float(state.config.movement.walking)
	if world.surface(world.player.position)=="water": world.player.speed=minf(world.player.speed,float(state.config.movement.water))
	ui.tick(delta)
	ui.device(detector,(gear.expanded or state.data.visual_signal) and gear.selected==0 and not is_instance_valid(ui.modal))
	ui.update_status(state,detector,flag_type)
	ui.prompt.text=""
	if not blocked:
		ExpeditionSystem.tick(state,delta)
		ambient.footstep(delta,world.player.velocity.length()>1,world.surface(world.player.position))
		var id=InteractionSystem.nearest(world.player.position,world.interactables)
		var names={"radio":"Радиостанция","map":"Бумажная карта","cabinet":"Снаряжение","bed":"Койка","bench":"Верстак","exit":"Выход","test":"Испытательный образец","entry":"Южная кромка / возврат и отчёт","document":"Насосная / журнал","relay":"Полевая связь / отчёт","cache_west":"Припасы","cache_east":"Припасы"}
		if id!="": ui.prompt.text="E / "+names[id]
		if not world.dugout:
			process_hazard(delta)
		elif detector.powered and detector.strength>0.18 and not state.data.detector_tested:
			state.data.detector_tested=true
			state.save()
			ui.toast("Стрелка повторяет ритм сигнала. Сам мотив не определяет опасность.")
	autosave+=delta
	if autosave>5:
		autosave=0
		persist()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode
		if dying: return
		if key==KEY_F3: get_tree().debug_collisions_hint=not get_tree().debug_collisions_hint
		if key==KEY_ESCAPE:
			if is_instance_valid(ui.modal): ui.close(); paused=false
			elif gear.expanded: gear.expanded=false
			else: pause_menu()
			return
		if is_instance_valid(ui.modal):
			if key==KEY_4 and ui.modal is PaperMap: ui.close()
			return
		if key>=KEY_1 and key<=KEY_5 and state.data.prepared:
			gear.select(key-KEY_1)
			if gear.selected in [1,2]: flag_type="white" if gear.selected==1 else "red"
			ui.toast(EquipmentController.NAMES[gear.selected],2)
			if gear.selected==3: show_map()
		if key==KEY_E: interact()
		if key==KEY_F: ui.toast("Паёк съеден." if ExpeditionSystem.eat(state) else "Нет еды. На базе доступен аварийный запас.")
		if key==KEY_F1: short_help()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if is_instance_valid(ui.modal): ui.close(); paused=false
			elif state.data.prepared:
				if gear.selected==3: show_map()
				elif gear.selected==0: gear.expanded=not gear.expanded
				else: inspect_item()
		elif event.button_index==MOUSE_BUTTON_LEFT and not is_instance_valid(ui.modal) and not paused: use_item()

func _message_received(id: String) -> void:
	if id=="first": ui.toast("Операция «Насосная» записана. Снаряжение — в шкафу.",8)
	else: ui.toast("Север отключился. За стеной всё ещё идёт дождь.",8)

func interact() -> void:
	var id=InteractionSystem.nearest(world.player.position,world.interactables)
	match id:
		"radio": ui.radio_view(radio)
		"map": show_map()
		"cabinet":
			if state.data.mission=="unassigned": ui.toast("Сначала послушайте эфир."); return
			state.data.food=maxi(1,int(state.data.food))
			state.data.stock_white=maxi(12,int(state.data.stock_white))
			state.data.stock_red=maxi(6,int(state.data.stock_red))
			state.data.prepared=true
			gear.select(0)
			gear.expanded=true
			state.save()
			ui.toast("МД-01, флажки, шнур, карта, фонарь. Образец для проверки — на полу у верстака.",9)
		"bed":
			ExpeditionSystem.sleep(state)
			ui.toast("Сон. Прогресс закреплён.")
			ui.toast("Вы немного отдохнули. Доски скрипят под плащом.")
		"bench":
			state.data.battery=1.0
			if state.data.components>0 and not "visual" in state.data.equipment_modules:
				state.data.components-=1
				state.data.equipment_modules.append("visual")
				state.data.visual_signal=true
			state.save()
			ui.toast("Аккумулятор заменён. Корпус сухой, контакты закреплены.")
		"test":
			ui.toast("Безопасный учебный образец. Включите МД-01 [1 / ЛКМ] и поводите мышью рядом.",8)
		"exit": depart()
		"document":
			if not state.data.document:
				state.data.document=true
				state.save()
				ui.toast("Журнал: «Вода поднялась ночью. Люди ушли западной насыпью. Ключ оставлен Северу».",10)
			else: report()
		"cache_west", "cache_east":
			state.data.loot.append(id)
			state.data.food+=2
			state.data.components+=1
			state.data.stock_white+=6
			world.interactables.erase(id)
			ui.toast("Найдены пайки, флажки и компонент прибора.")
		"relay": report()
		"entry": entry_menu()

func depart() -> void:
	if state.data.mission=="unassigned": ui.toast("Нужен ответ Севера. Радиостанция на столе."); return
	if not state.data.prepared: ui.toast("Заберите комплект из шкафа."); return
	if not state.data.detector_tested: ui.toast("Проверьте МД-01 на образце у верстака. ПКМ — крупный прибор."); return
	if not state.data.map_seen: ui.toast("Перед выходом рассмотрите бумажную карту [4]."); return
	if state.data.mission=="assigned": state.data.mission="active"
	change_level(false)
	ui.toast("Южная кромка. 2 — белые маршруты; 3 — красные угрозы. Сохраняйтесь сном на базе.",10)

func show_map() -> void:
	state.data.map_seen=true
	state.save()
	ui.map_view(state)

func use_item() -> void:
	if not state.data.prepared: return
	match gear.selected:
		0:
			state.data.detector_power=not state.data.detector_power
			state.save()
			if not state.data.tutorial.has("detector"):
				state.data.tutorial.detector=true
				gear.expanded=true
				ui.toast("Ведите прибор мышью. Прислушивайтесь к ритму; стрелка показывает те же изменения.",8)
		1,2:
			if world.dugout: return
			world.flags.selected="white" if gear.selected==1 else "red"
			var pos=world.get_global_mouse_position()
			if pos.distance_to(world.player.position)>55: pos=world.player.position+world.player.heading*24
			if not world.flags.toggle(pos): ui.toast("Недопустимое место или закончились флажки.")
		3: show_map()
		4:
			state.data.lamp=not state.data.lamp
			state.save()

func inspect_item() -> void:
	ui.open(EquipmentController.NAMES[gear.selected])
	ui.text("2 — белые маршруты; 3 — красные угрозы. ЛКМ поставить / подобрать. F — съесть паёк. Прогресс закрепляется только сном.")
	ui.button("УБРАТЬ",ui.close)

func report() -> bool:
	if state.data.mission=="completed":
		ui.toast("Север уже принял работу. Разметка остаётся для повторного осмотра.",7)
		return true
	var result=MissionManager.validate(state,world,world.objects)
	ui.toast(result.text,9)
	if result.ok:
		state.data.report=result
		state.data.mission="reported"
		state.save()
	return result.ok

func entry_menu() -> void:
	ui.open("У ЮЖНОГО СТОЛБИКА")
	ui.text("За кромкой леса — дорога к землянке. Флажки и шнур останутся на месте.")
	if state.data.mission!="reported" and state.data.mission!="completed": ui.button("ПЕРЕДАТЬ ОТЧЁТ",func(): ui.close(); report())
	ui.button("ВЕРНУТЬСЯ В ЗЕМЛЯНКУ",return_home)
	ui.button("ОСТАТЬСЯ",ui.close)

func return_home() -> void:
	if state.data.mission=="reported":
		state.data.report.mistakes=int(state.data.mistakes)
		state.data.report.flags=state.data.flags.size()
		state.data.report.battery_used=1.0-float(state.data.battery)
		state.data.mission="completed"
		state.data.completed=int(state.data.completed)+1
	change_level(true)
	if state.data.mission=="completed":
		radio.powered=true
		radio.channel=1
		radio.listen("ending")
		ui.radio_view(radio)
	else: ui.toast("Работу можно продолжить. Разметка осталась в лесу.",7)

func process_hazard(_delta: float) -> void:
	if not dying and FieldAnomalies.hazard_at(world.objects,world.player.position): nightmare()

func nightmare() -> void:
	dying=true
	ui.close()
	world.player.frozen=true
	detector.paused=true
	var curtain=ColorRect.new()
	curtain.color=Color(0,0,0,0)
	curtain.size=Vector2(640,360)
	ui.root.add_child(curtain)
	await create_tween().tween_property(curtain,"color:a",1.0,0.4).finished
	state.rollback()
	if state.data.regen_enabled:
		state.data.hazard_seed=int(state.data.hazard_seed)+1
		change_level(false)
		world.objects=HazardGeneration.generate(state,world,true)
		state.data.location="dugout"
		state.data.position=[170,225]
		state.checkpoint=state.data.duplicate(true)
		SaveManager.write(state.checkpoint)
	change_level(true)
	world.player.position=Vector2(170,225)
	detector.strength=0
	detector.needle=0
	radio.receiving=false
	curtain.queue_free()
	dying=false
	ui.toast("Кошмар. Вы проснулись. Незакреплённая экспедиция потеряна.",8)

func pause_menu() -> void:
	paused=true
	ui.open("ЭКСПЕДИЦИЯ / ПАУЗА")
	ui.button("ПРОДОЛЖИТЬ",func(): paused=false; ui.close())
	ui.button("УПРАВЛЕНИЕ",short_help)
	ui.button("ЗВУК ОКРУЖЕНИЯ",settings)
	ui.button("НОВОЕ ПРОХОЖДЕНИЕ",func():
		ui.open("НАЧАТЬ ЗАНОВО?")
		ui.text("Текущая разметка и задание будут сброшены. Сохранение версии 0.1 не затрагивается.")
		ui.button("НАЧАТЬ",func(): state.reset(); radio.powered=false; radio.receiving=false; radio.visible_text=""; gear.select(0); change_level(true))
		ui.button("НАЗАД",pause_menu))
	ui.button("ВЫЙТИ / ЗАГРУЗКА С ПОСЛЕДНЕГО СНА",func(): persist(); get_tree().quit())

func settings() -> void:
	ui.open("ОКРУЖЕНИЕ / ДОСТУПНОСТЬ")
	ui.text("Прибор и радио регулируются независимо. Дополнительная индикация не раскрывает тип объекта.")
	var regeneration=CheckButton.new()
	regeneration.text="Перегенерация после кошмара"
	regeneration.button_pressed=state.data.regen_enabled
	regeneration.toggled.connect(func(value): state.data.regen_enabled=value; state.checkpoint.regen_enabled=value; SaveManager.write(state.checkpoint))
	ui.body.add_child(regeneration)
	var accessibility=CheckButton.new()
	accessibility.text="Визуальный сигнал (доступность)"
	accessibility.button_pressed=state.data.visual_signal
	accessibility.toggled.connect(func(value): state.data.visual_signal=value)
	ui.body.add_child(accessibility)
	var slider=HSlider.new()
	slider.max_value=1
	slider.step=0.01
	slider.value=float(state.data.ambient_volume)
	slider.value_changed.connect(func(value): state.data.ambient_volume=value)
	ui.body.add_child(slider)
	ui.button("ГОТОВО",func(): state.save(); paused=false; ui.close())

func short_help() -> void:
	ui.open("ПАМЯТКА НА КРЫШКЕ ЯЩИКА")
	ui.text("WASD — движение; E — предмет. 1 прибор; 2 белые; 3 красные; 4 карта; 5 фонарь. ЛКМ — действие/подбор. ПКМ — рассмотреть. F — еда. F3 — коллизии. Белые флажки соединяются автоматически. Сон фиксирует прогресс. Смерть возвращает к последнему сну.",10)
	ui.button("УБРАТЬ",func(): paused=false; ui.close())
