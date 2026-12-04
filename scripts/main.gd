extends Node2D

var state: GameState
var gear: EquipmentSystem
var scans: MeasurementSystem
var notes: AnnotationSystem
var world: WorldView
var ui: UIManager
var audio: AudioManager
var map_open=false
var action_cooldown=0.0
var last_cell=Vector2i(-1,-1)
var contract_selected=false

func _ready() -> void:
	state=GameState.new()
	gear=EquipmentSystem.new(state)
	audio=AudioManager.new()
	add_child(audio)
	ui=UIManager.new()
	add_child(ui)
	load_world(true)
	state.mode="menu"
	main_menu()

func load_world(base: bool) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	scans=MeasurementSystem.new()
	notes=AnnotationSystem.new()
	world=load("res://scenes/base.tscn" if base else "res://scenes/operation.tscn").instantiate()
	add_child(world)
	world.setup(state,LevelManager.create(state,base),scans,notes,base)
	state.mode="base" if base else "operation"
	map_open=false
	last_cell=Vector2i(-1,-1)
	ui.close_map()
	ui.close()
	ui.notify("РАДИО / Периметр стабилен. Выберите контракт у командного пункта [E]." if base else "РАДИО / Вы на месте. Сначала измеряйте. Эвакуация — в точке A.")
	audio.tone(470,0.2)

func main_menu() -> void:
	ui.open("S A P P E R  /  ТИХИЙ СЕКТОР")
	ui.text("Тактическая пространственная головоломка\nПолевой протокол 01 • одиночная операция • MVP\n\nТерритория скрывает вымышленные аномалии.\nСопоставляйте показания, отмечайте гипотезы, возвращайтесь.")
	ui.button("ПРОДОЛЖИТЬ / НА БАЗУ",func(): state.mode="base"; ui.close())
	ui.button("НОВАЯ ИГРА",confirm_new)
	ui.button("ПОЛЕВОЕ РУКОВОДСТВО [F1]",help_screen)
	ui.button("ВЫХОД",func(): gear.persist(); get_tree().quit())

func confirm_new() -> void:
	ui.open("НОВАЯ ИГРА")
	ui.text("Баланс, покупки и статистика будут сброшены.")
	ui.button("НАЧАТЬ / 500 КРЕДИТОВ",func(): state.new_game(); gear=EquipmentSystem.new(state); contract_selected=false; load_world(true))
	ui.button("НАЗАД",main_menu)

func _process(delta: float) -> void:
	if world==null: return
	var frozen=is_instance_valid(ui.modal) or map_open
	world.player.frozen=frozen
	gear.tick(delta)
	action_cooldown=maxf(0,action_cooldown-delta)
	if not frozen:
		audio.step(delta,world.player.velocity.length()>1)
		if state.mode=="operation":
			var cell=Vector2i((world.player.position/32).floor())
			if cell!=last_cell:
				last_cell=cell
				if AnomalySystem.enter(world.grid,state,cell):
					scans.refresh(world.grid)
					world.shake=0.35
					world.explosion=world.player.position
					world.explosion_time=0.8
					audio.tone(65,0.5,0.3,true)
					ui.notify("Аномальный выброс / -%d ОЗ. Показания пересчитаны." % int(state.config.player.damage))
					if state.health<=0: finish(false)
			if state.contract_id=="clearance" and not state.task_complete and ContractManager.remaining(world.grid)==0:
				state.task_complete=true
				ui.notify("РАДИО / Сектор очищен. Возвращайтесь к A и нажмите E.")
				audio.tone(880,0.4)
	ui.prompt.text=""
	if state.mode=="base" and not frozen:
		var station=near_station()
		if station!="": ui.prompt.text="[E] Взаимодействовать с терминалом"
	elif state.mode=="operation" and world.player.position.distance_to(Vector2(world.grid.spawn)*32+Vector2(16,16))<58:
		ui.prompt.text="[E] Эвакуация / резерв / сдача маршрута"
	ui.update(delta,state,gear,world)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode
		if state.mode=="result": return
		if key==KEY_ESCAPE:
			if state.mode=="menu": main_menu()
			elif map_open: toggle_map()
			elif is_instance_valid(ui.modal) and state.mode!="menu": ui.close()
			else: pause_menu()
			return
		if key==KEY_F1: help_screen(); return
		if key==KEY_F3:
			state.debug_enabled=not state.debug_enabled
			ui.notify("Режим разработчика: "+str(state.debug_enabled))
			return
		if state.debug_enabled:
			if key==KEY_F6 and state.mode=="operation": deploy(state.seed_value+1); return
			if key==KEY_F7:
				state.health=int(state.config.player.health)
				state.modules=int(state.config.player.modules)
				gear.refill()
			if key==KEY_F8:
				var correct=true
				for r in scans.records: correct=correct and r.values==MeasurementSystem.evaluate(world.grid,r.cell,r.device)
				ui.notify("Сверка журнала с сеткой: "+str(correct))
		if is_instance_valid(ui.modal) or state.mode=="menu": return
		if key>=KEY_1 and key<=KEY_5: gear.selected=key-KEY_1
		if key==KEY_Q: world.analytical=not world.analytical
		if key==KEY_TAB and state.mode=="operation": toggle_map()
		if key==KEY_E: interact()
	if event is InputEventMouseButton and event.pressed and not is_instance_valid(ui.modal) and not map_open and state.mode=="operation":
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and event.position.y>40 and event.position.y<297:
			use_cell(world.cell_at_mouse(),event.button_index==MOUSE_BUTTON_RIGHT)

func toggle_map() -> void:
	map_open=not map_open
	if map_open: ui.open_map(world,gear,use_cell)
	else: ui.close_map()

func near_station() -> String:
	for id in WorldView.STATIONS:
		if world.player.position.distance_to(Vector2(WorldView.STATIONS[id])*32+Vector2(16,16))<62: return id
	return ""

func interact() -> void:
	if state.mode=="base":
		match near_station():
			"command": contracts()
			"store": store()
			"workshop": workshop()
			"deploy": departure()
	elif state.mode=="operation":
		if state.contract_id=="corridor" and not state.task_complete:
			state.task_complete=ContractManager.validate_route(world.grid,notes.route)
			ui.notify("РАДИО / Коридор принят. Возвращайтесь к A." if state.task_complete else "Маршрут не принят: проверьте связность A–B, препятствия и активные угрозы.")
		if world.player.position.distance_to(Vector2(world.grid.spawn)*32+Vector2(16,16))<58:
			if state.task_complete: finish(true)
			else:
				ui.open("ТОЧКА A / ПОЛЕВОЙ РЕЗЕРВ")
				ui.text("Контракт ещё не выполнен. М-01 и универсальные модули пополняются бесплатно. Можно продолжить или отказаться от задания.")
				ui.button("ПОЛУЧИТЬ РЕЗЕРВ / ПРОДОЛЖИТЬ",func(): gear.refill(true); state.modules=int(state.config.player.modules); ui.close())
				ui.button("ПРЕРВАТЬ ОПЕРАЦИЮ / ШТРАФ ДО 50 КР.",func(): finish(false))
				ui.button("ЗАКРЫТЬ",ui.close)

func use_cell(cell: Vector2i, alternate: bool) -> void:
	if not world.grid.inside(cell): return
	if gear.selected==4:
		if state.contract_id=="corridor": state.task_complete=false
		if alternate: notes.route.erase(cell)
		else: notes.route[cell]=true
		return
	if alternate:
		notes.cycle(cell)
		world.analytical=true
		return
	var distance=world.player.position.distance_to(Vector2(cell)*32+Vector2(16,16))
	if distance>(64 if gear.selected==3 else 160):
		ui.notify("Вне досягаемости: модуль 2 клетки, приборы 5 клеток.")
		return
	if gear.selected==3:
		if action_cooldown>0: return
		action_cooldown=0.3
		ui.notify(AnomalySystem.neutralize(world.grid,state,cell))
		scans.refresh(world.grid)
		audio.tone(330,0.12)
	else:
		var id: String=gear.ids[gear.selected]
		if not gear.use(id):
			ui.notify("Прибор не в комплекте, восстанавливается или разряжен. Склад / мастерская на базе.")
			return
		var record=scans.measure(world.grid,cell,id)
		world.analytical=true
		world.pulse_cell=cell
		world.pulse_time=0.55
		ui.notify("%s / (%d,%d) → %s  | %s" % [gear.definition(id).name,cell.x,cell.y,MeasurementSystem.reading(record),"опасные / безопасные" if id=="classify" else ("шагов до ближайшей" if id=="distance" else "активных в 3×3")])
		audio.tone([640,430,980][gear.selected],0.13)

func contracts() -> void:
	ui.open("КОМАНДНЫЙ ПУНКТ / КОНТРАКТЫ")
	ui.text("Принят: "+("Зачистка сектора" if state.contract_id=="clearance" else "Безопасный коридор")+"\nСтатистика: %d выполнено / %d провалено" % [state.progress.completed,state.progress.failed])
	ui.button("A / ЗАЧИСТКА / %d кр." % int(state.config.economy.clearance_reward),func(): state.contract_id="clearance"; contract_selected=true; ui.close(); ui.notify("Контракт A принят. Устраните все опасные аномалии в секторе 6×6."))
	ui.text("Сектор (19,18)…(24,23). Кольцо шириной 2 клетки вокруг него свободно от аномалий по данным разведки.")
	ui.button("B / БЕЗОПАСНЫЙ КОРИДОР / %d кр." % int(state.config.economy.corridor_reward),func(): state.contract_id="corridor"; contract_selected=true; ui.close(); ui.notify("Контракт B принят. Отметьте маршрут A–B [5] на карте [Tab], затем сдайте [E]."))
	ui.button("ЗАКРЫТЬ",ui.close)

func store() -> void:
	ui.open("СКЛАД / %d КРЕДИТОВ" % state.progress.credits)
	for device in state.config.equipment:
		var id: String=device.id
		var owned=id in state.progress.owned
		var equipped=id in state.progress.loadout
		ui.button(device.name+ (" / В КОМПЛЕКТЕ" if equipped else " / НА СКЛАДЕ") if owned else device.name+" / %d кр." % int(device.price),func():
			if owned: InventorySystem.toggle(state,id)
			else:
				if not InventorySystem.buy(state,id,int(device.price)): ui.notify("Недостаточно кредитов.")
			store())
		ui.text(device.description+"  Расход %d / заряд %d." % [int(device.cost),int(device.capacity)],10)
	ui.button("ЗАКРЫТЬ",ui.close)

func workshop() -> void:
	ui.open("МАСТЕРСКАЯ / ОБСЛУЖИВАНИЕ")
	ui.text("М-01: бесплатное восстановление.\nВсе приборы: %d кр. Заряд сохраняется между вылазками.\nВ MVP состояние прибора определяется зарядом." % int(state.config.economy.service_cost))
	ui.button("ВОССТАНОВИТЬ М-01 / БЕСПЛАТНО",func(): gear.refill(true); ui.notify("М-01 заряжен."); ui.close())
	ui.button("ОБСЛУЖИТЬ ВСЕ ПРИБОРЫ",func():
		var cost=int(state.config.economy.service_cost)
		if state.progress.credits>=cost:
			state.progress.credits-=cost
			gear.refill()
			ui.close()
		else: ui.notify("Недостаточно кредитов; М-01 доступен бесплатно."))
	ui.button("ЗАКРЫТЬ",ui.close)

func departure() -> void:
	ui.open("ОТПРАВЛЕНИЕ / ВЫЛАЗКА")
	if not contract_selected:
		ui.text("Сначала примите контракт в командном пункте. Терминал находится к востоку, у здания штаба.")
		ui.button("ЗАКРЫТЬ",ui.close)
		return
	ui.text("Контракт: "+state.contract_id+"\nВведите seed для повторяемого поля или оставьте пустым.")
	var seed_input=LineEdit.new()
	seed_input.placeholder_text="Seed (целое число, например 1701)"
	ui.box.add_child(seed_input)
	ui.button("НАЧАТЬ ОПЕРАЦИЮ",func(): deploy(int(seed_input.text) if seed_input.text.is_valid_int() else int(Time.get_unix_time_from_system())))
	ui.button("НАЗАД",ui.close)

func deploy(map_seed: int) -> void:
	gear.persist()
	state.start_operation(map_seed)
	load_world(false)

func finish(success: bool) -> void:
	if state.mode!="operation": return
	gear.persist()
	var result=EconomySystem.settle(state,success)
	state.mode="result"
	ui.open("ОПЕРАЦИЯ ЗАВЕРШЕНА" if success else "ОПЕРАЦИЯ ПРОВАЛЕНА")
	ui.text("Seed %d\nНейтрализовано: %d / безопасных найдено: %d\nКонтракт: +%d кр. / находки: +%d кр.\nШтраф: -%d кр. / баланс: %d кр." % [result.seed,result.neutralized,result.benign,result.reward,result.bonus,result.penalty,state.progress.credits])
	ui.button("ВЕРНУТЬСЯ НА БАЗУ",func(): contract_selected=false; state.health=int(state.config.player.health); load_world(true))
	audio.tone(720 if success else 140,0.45)

func pause_menu() -> void:
	ui.open("ПАУЗА / SAPPER")
	ui.text("Прогресс экономики сохраняется автоматически. Незавершённая вылазка не сохраняется.")
	ui.button("ПРОДОЛЖИТЬ",ui.close)
	ui.button("ПОЛЕВОЕ РУКОВОДСТВО",help_screen)
	if state.mode=="operation": ui.button("ПРЕРВАТЬ ОПЕРАЦИЮ",func(): finish(false))
	ui.button("СОХРАНИТЬ И ВЫЙТИ",func(): gear.persist(); get_tree().quit())

func help_screen() -> void:
	ui.open("ПОЛЕВОЕ РУКОВОДСТВО / 01")
	ui.text("WASD — движение. Мышь — прицел. ЛКМ — прибор.\n1 М-01: сумма в 3×3; 2 Д-02: ближайшая по Манхэттену;\n3 К-03: опасные/безопасные; 4 модуль: исследовать клетку.\nПКМ: гипотеза + / ! / ? / убрать. Q: сетка и показания.\nTab: карта и журнал. 5 + ЛКМ/drag: маршрут; ПКМ: стереть.\nE: терминалы, сдача маршрута, эвакуация в A. Esc: пауза.\n\nНачните у штаба → склад → отправление. В секторе A\nкольцо шириной 2 клетки гарантированно пусто. Сканы с\nграницы и их разности помогают определить объекты.\nПосле нейтрализации все показания обновляются.\nШаг на опасную клетку: -34 ОЗ. Резерв М-01 и модулей\nу эвакуации бесплатен. Объекты и процедуры вымышлены.",11)
	ui.button("ПОНЯТНО",func():
		if state.mode=="menu": main_menu()
		else: ui.close())
