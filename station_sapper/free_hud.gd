extends "res://station_sapper/core/hud.gd"

const GOLD := Color("#ebc275")
const TEAL := Color("#86d3bf")

func _draw() -> void:
	if not world or not world.ready_to_play:return
	if world.dialogue and world.dialogue.locked():return
	var view:=get_viewport_rect().size
	if world.map_open:
		scheme(view)
	elif world.briefing or world.paused or world.failed or world.completed:
		draw_modal(view)
	else:
		if world.tool==4 and not world.scan_on:
			draw_cat(view)
		else:
			draw_tools(view.y)
		for t in world.targets:
			if t.found and not t.get("spent",false) and not world.marked(t) and world.camera.is_position_in_frustum(t.pos):
				var center:Vector2=world.camera.unproject_position(t.pos)
				draw_arc(center,14,0,TAU,24,INK,4,true)
				draw_arc(center,14,0,TAU,24,GOLD,2,true)
		panel(Rect2(22,20,325,78))
		text_at("СТАРАЯ НАСОСНАЯ",Vector2(40,47),13,GOLD)
		text_at("Двор станции   ·   %.0f м   /   M — схема"%world.player.position.distance_to(world.objective_position),Vector2(40,78),16)
		if world.message_time>0:
			panel(Rect2(22,112,434,82))
			paragraph(world.message,Vector2(40,140),396,15,WHITE,20)
		draw_rect(Rect2(0,view.y-48,view.x,48),INK)
		text_at("WASD  ходьба	  SHIFT  бег	  1  детектор	  2  белый	  3  красный   4  кошка	  ЛКМ  действие	  X  убрать	  M  схема	  L  фонарь   V  свет   ESC  пауза",Vector2(24,view.y-18),14)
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
	text_at("СТАРАЯ НАСОСНАЯ",area.position-Vector2(0,40),22)
	draw_map(area,"ЦЕЛЬ")
	for path in world.paths:

		var line:=PackedVector2Array()
		for v in path.line:line.append(map_pos(v,area))
		draw_polyline(line,Color(.42,.64,.54,.75),3,true)
	for branch in world.config.branches:
		var anchor: Vector3=world.anchor(branch.to)
		var name: String={"MARKER_INTERACTION_A":"A","MARKER_INTERACTION_B":"B","MARKER_OPTIONAL_INTERACTION":"Руины"}[branch.to]
		text_at(name,map_pos(anchor,area)+Vector2(5,-6),14,GOLD)
	for t in world.targets:
		if world.debug_mode:draw_circle(map_pos(t.pos,area),3,RED)
		elif t.found:draw_arc(map_pos(t.pos,area),5,0,TAU,14,GOLD,2)
	for passage in world.cat.finds.passages:
		var center:=map_pos(passage.pos,area)
		draw_line(center-Vector2(7,0),center+Vector2(7,0),TEAL if world.cat.finds.is_open(passage) else RED,4)
	draw_circle(map_pos(world.player.position,area),4,WHITE)
	draw_arc(map_pos(world.objective_position,area),9,0,TAU,24,TEAL,2)
	text_at("Красный — закрыто   /   Зелёный — проход	 /	 Кольцо — сигнал	 /	 M — закрыть",Vector2(area.position.x,area.end.y+54),14)

func draw_modal(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO,view),Color(0,0,0,.65))
	var r:=Rect2((view-Vector2(690,420))/2,Vector2(690,420))
	var p:=r.position+Vector2(30,38)
	panel(r)
	var title:="Пауза"
	var desc:="Откройте один из двух входов во двор насосной. Прогресс сохраняется автоматически при прохождении контрольных точек."
	var action:="Продолжить	/	Esc"
	if world.failed:
		title="Сработала игровая мина"
		desc="Персонаж коснулся скрытой опасности. Красный флаг только отмечает её. После возврата сохранятся флаги и сигналы предыдущих участков."
		action="К контрольной точке	/	R или Enter"
	elif world.completed:
		title="Вы во дворе насосной"
		desc="Подъём завершён за %02d:%02d. Повторных попыток: %d. Белых флагов: %d. Красных: %d."%[int(world.session_time)/60,int(world.session_time)%60,world.retries,world.marker_count("route"),world.marker_count("danger")]
		action="Новый подъём	/	Enter          E   Поговорить с оператором"
		if world.dialogue and world.dialogue.finished.has("operator"): action="Новый подъём	/	Enter"
	text_at("ТИХАЯ ЗЕМЛЯ	 /	 ПОДЪЁМ",p,13,GOLD)
	text_at(title,p+Vector2(0,45),28)
	paragraph(desc,p+Vector2(0,82),625,16,WHITE,24)
	if not world.completed:
		text_at("1 + мышь   поиск	 /	 2, 3 + ЛКМ   флаги	 /	 X   убрать	 /	 M   схема",p+Vector2(0,183),15,MUTED)
		text_at("4 — кошка. Для наружных объектов поиск и флаги не нужны.",p+Vector2(0,211),15,MUTED)
	primary_rect=Rect2(p+Vector2(0,244),Vector2(630,48))
	draw_rect(primary_rect,TEAL)
	text_at(action,primary_rect.position+Vector2(19,31),17,INK)
	restart_rect=Rect2()
	if not world.briefing and not world.completed:
		restart_rect=Rect2(p+Vector2(0,304),Vector2(630,44))
		text_at("Начать заново",restart_rect.position+Vector2(18,28),15,MUTED)

func draw_cat(view:Vector2) -> void:
	var cat=world.cat
	var at:=Vector2(24,view.y-194)
	panel(Rect2(at,Vector2(405,128)))
	text_at("4   /   КОШКА",at+Vector2(16,26),15,GOLD)
	var label:String=["ГОТОВА","ДАЛЬНОСТЬ","ПОЛЁТ","СЕРИЯ","ВОЗВРАТ"][cat.phase]
	text_at(label,at+Vector2(280,26),14,GOLD)
	var info:String=cat.notice if cat.notice_time>0 and not cat.notice.is_empty() else cat.status
	text_at(info,at+Vector2(16,55),16)
	var bar:=at+Vector2(17,70)
	var w:=370.0
	draw_rect(Rect2(bar,Vector2(w,12)),DIM)
	if cat.phase==cat.Phase.CHARGE:
		draw_rect(Rect2(bar,Vector2(cat.charge*w,12)),GOLD)
		draw_rect(Rect2(bar+Vector2(cat.charge*w-2,-4),Vector2(4,20)),WHITE)
		var aim:Vector2=world.camera.unproject_position(cat.end)
		draw_arc(aim,10,0,TAU,24,INK,4,true)
		draw_arc(aim,10,0,TAU,24,GOLD,2,true)
	elif cat.phase==cat.Phase.PULL:
		draw_rect(Rect2(bar,Vector2(w*(1-cat.clock/cat.pulse_seconds),12)),GOLD)
	text_at("ПКМ — отмена    /    1–3 — сменить инструмент",at+Vector2(16,109),14,MUTED)
