extends "res://station_sapper/core/hud.gd"

const GOLD := Color("#ebc275")
const TEAL := Color("#86d3bf")

func _draw() -> void:
	if not world or not world.ready_to_play:return
	var view:=get_viewport_rect().size
	if world.map_open:
		scheme(view)
	elif world.briefing or world.paused or world.failed or world.completed:
		draw_modal(view)
	else:
		draw_tools(view.y)
		var part: Dictionary=world.stages[world.stage]
		var left: Vector2i=world.needs()
		var instruction: String="Дойдите до контрольной точки"
		if left.x>0:
			instruction="1 — ведите курсор по земле. Зона поиска — M"
			for t in world.targets:
				if t.stage==world.stage and t.found and not world.marked(t):
					instruction="3 и ЛКМ — красный флаг на найденном сигнале"
					if world.camera.is_position_in_frustum(t.pos):
						var at: Vector2=world.camera.unproject_position(t.pos)
						draw_arc(at,11,0,TAU,32,INK,5,true)
						draw_arc(at,11,0,TAU,32,GOLD,2,true)
		elif left.y>0:
			instruction="2 и ЛКМ — пара белых флагов с тросом" if world.stage==0 else "2 и ЛКМ — белый флаг у контрольной точки"
		panel(Rect2(22,20,434,112))
		text_at("СТАРАЯ НАСОСНАЯ	 /	 %02d   ИЗ   %02d"%[world.stage+1,world.stages.size()],Vector2(40,46),13,GOLD)
		text_at(part.name,Vector2(40,79),24)
		text_at(instruction,Vector2(40,112),15)
		var dist: float=world.player.position.distance_to(world.objective_position)
		var text: String="%.0f м   ·   М — схема"%dist
		panel(Rect2(view.x-218,20,196,74))
		text_at(text,Vector2(view.x-200,48),16)
		text_at("Красных  %d   Белых  %d" % [left.x,left.y],Vector2(view.x-200,76),14,MUTED)
		var point: Vector2=world.camera.unproject_position(world.objective_position)
		var offset:=point-view/2
		var limited:=offset.limit_length(view.y*.32)+view/2
		var side:=offset.normalized().orthogonal()
		if offset.length()>view.y*.32:
			draw_colored_polygon(PackedVector2Array([limited+offset.normalized()*14,limited+side*7,limited-side*7]),TEAL)
		else:
			draw_arc(point,18,0,TAU,32,INK,5,true)
			draw_arc(point,18,0,TAU,32,TEAL,3,true)
		if world.outside>0:
			panel(Rect2(22,142,434,92))
			text_at("Вне участка  ·  возврат через %.1f с"%(world.config.warning_seconds-world.outside),Vector2(40,175),17,GOLD)
			text_at("Вернитесь в выделенную область на схеме М",Vector2(40,205),14)
		elif world.message_time>0:
			panel(Rect2(22,142,434,82))
			paragraph(world.message,Vector2(40,170),396,15,WHITE,20)
		draw_rect(Rect2(0,view.y-48,view.x,48),INK)
		text_at("WASD  ходьба	  SHIFT  бег	  1  детектор	  2  белый	  3  красный	  ЛКМ  флаг	  X  убрать	  M  схема	  ESC  пауза",Vector2(24,view.y-18),14)
	if world.debug_mode:
		panel(Rect2(20,view.y-260,695,64))
		text_at("DEV   %.1f s   ·   F1 защита %s   ·   F2 коллизии   ·   F3 откат   ·   F4 заново"%[world.session_time,"+" if world.immune else "−"],Vector2(35,view.y-235),15,GOLD)
		text_at("Ctrl + 1…9  переход	 /	 F10  выход	 /	 %d сигналов"%world.targets.size(),Vector2(35,view.y-212),14)
	if world.flash>0:draw_rect(Rect2(Vector2.ZERO,view),Color(1,1,1,world.flash))

func scheme(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO,view),Color(0,0,0,.78))
	var s:=minf((view.x-110)/200,(view.y-176)/140)
	var area:=Rect2((view-Vector2(200,140)*s)/2,Vector2(200,140)*s)
	panel(area.grow(20))
	text_at("ПОДЪЁМ   /   "+world.stages[world.stage].name.to_upper(),area.position-Vector2(0,40),22)
	draw_map(area,"ЦЕЛЬ")
	for path in world.paths:

		var line:=PackedVector2Array()
		for v in path.line:line.append(map_pos(v,area))
		if path.unlock<=world.stage or world.debug_mode:
			draw_polyline(line,Color(.32,.68,.59,.23),world.config.width*s*2,true)
		else:
			draw_polyline(line,Color(.38,.38,.38,.65),2,true)
	for t in world.targets:
		if t.stage==world.stage and world.needs().x>0:
			var region:=Vector3(roundf(t.pos.x/8)*8,0,roundf(t.pos.z/8)*8)
			draw_circle(map_pos(region,area),5*s,Color(.98,.59,.17,.082))
	for branch in world.config.branches:
		var anchor: Vector3=world.anchor(branch.to)
		var name: String={"MARKER_INTERACTION_A":"A","MARKER_INTERACTION_B":"B","MARKER_OPTIONAL_INTERACTION":"Руины"}[branch.to]
		text_at(name,map_pos(anchor,area)+Vector2(5,-6),14,GOLD)
	for t in world.targets:
		if world.debug_mode:draw_circle(map_pos(t.pos,area),3,RED)
		elif t.found:draw_arc(map_pos(t.pos,area),5,0,TAU,14,GOLD,2)
	draw_circle(map_pos(world.player.position,area),4,WHITE)
	draw_arc(map_pos(world.objective_position,area),9,0,TAU,24,TEAL,2)
	text_at("Зелёный — участок	 /	 Янтарный — зона поиска	 /	 Кольцо — сигнал	 /	 M — закрыть",Vector2(area.position.x,area.end.y+54),14)

func draw_modal(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO,view),Color(0,0,0,.65))
	var r:=Rect2((view-Vector2(690,420))/2,Vector2(690,420))
	var p:=r.position+Vector2(30,38)
	panel(r)
	var title:="Пауза"
	var desc:="Пройдите до двора по отмеченным на схеме участкам. После каждого этапа прогресс сохраняется до конца этой попытки."
	var action:="Продолжить	/	Esc"
	if world.briefing:
		title="Старая насосная"
		desc="Доберитесь от УАЗа до двора. Первый сигнал учебный. На каждом участке найдите один сигнал, отметьте его красным и оставьте белую метку на пути к бирюзовому кругу."
		action="Начать подъём	/	Enter"
	elif world.failed:
		title="Сработала игровая мина"
		desc="Персонаж коснулся скрытой опасности. Красный флаг только отмечает её. После возврата сохранятся флаги и сигналы предыдущих участков."
		action="К контрольной точке	/	R или Enter"
	elif world.completed:
		title="Вы во дворе насосной"
		desc="Подъём завершён за %02d:%02d. Повторных попыток: %d. Белых флагов: %d. Красных: %d."%[int(world.session_time)/60,int(world.session_time)%60,world.retries,world.marker_count("route"),world.marker_count("danger")]
		action="Новый подъём	/	Enter"
	text_at("ТИХАЯ ЗЕМЛЯ	 /	 ПОДЪЁМ",p,13,GOLD)
	text_at(title,p+Vector2(0,45),28)
	paragraph(desc,p+Vector2(0,82),625,16,WHITE,24)
	if not world.completed:
		text_at("1 + мышь   поиск	 /	 2, 3 + ЛКМ   флаги	 /	 X   убрать	 /	 M   схема",p+Vector2(0,183),15,MUTED)
		text_at("Обучение: два белых флага у цели, до 8 м между ними. Далее — один.",p+Vector2(0,211),15,MUTED)
	primary_rect=Rect2(p+Vector2(0,244),Vector2(630,48))
	draw_rect(primary_rect,TEAL)
	text_at(action,primary_rect.position+Vector2(19,31),17,INK)
	restart_rect=Rect2()
	if not world.briefing and not world.completed:
		restart_rect=Rect2(p+Vector2(0,304),Vector2(630,44))
		text_at("Начать заново",restart_rect.position+Vector2(18,28),15,MUTED)


