extends Control

const GOLD=Color("dfb778")
const TEXT=Color("e5e3dc")
const DIM=Color("b1af9e")
const INK=Color("101110eb")
const BORDER=Color("625e50")
const LCD=Color("a7ddf6")
const GREEN=Color("79f6dc")
const DARK=Color("102a43")
var m
var font=ThemeDB.fallback_font
var hits=[]
var fade:=0.0
var origin:=Vector2.ZERO
var zoom:=1.0
var radio_model
var area:Vector2
var show_prompt=true
var panel_alpha := 0.0
var outgoing := {}
var shown_line := {}
var drag := -1
var grab_offset := 0.
const TRACK_X=572.
const TRACK_WIDTH=212.

func slider_input(e):
	if not m.interference or m.page!=1 or fade==0:
		drag=-1
		return false
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if not e.pressed:
			drag=-1
			return true
		var pos=(e.position-origin)/zoom
		for i in m.puzzle.waves.size():
			if Rect2(TRACK_X-11,303+i*38,TRACK_WIDTH+22,36).has_point(pos):
				drag=i
				var thumb=TRACK_X+TRACK_WIDTH*.5*(1.+m.puzzle.waves[i][0]/m.puzzle.max_amp)
				grab_offset=pos.x-thumb if absf(pos.x-thumb)<=7. else 0.
				break
	elif e is InputEventMouseMotion:
		if not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):drag=-1
	else:return false
	if drag<0:return false
	m.puzzle.tune(drag,((e.position.x-origin.x)/zoom-TRACK_X-grab_offset)/TRACK_WIDTH)
	return true

func on_button(pos):
	return shown_line == m.current.get("line",{}) and hits.any(func(h):return h[0].has_point((pos-origin)/zoom))


func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	radio_model=preload("case.gd").new()
	add_child(radio_model)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

func _process(dt):
	fade=move_toward(fade,1 if m.opened else 0,dt*6.5)
	radio_model.pose(fade)
	if m.current.get("mode")=="talk":
		outgoing=m.current.duplicate()
		panel_alpha=move_toward(panel_alpha,1.,dt*6)
	else:
		panel_alpha=move_toward(panel_alpha,0.,dt*7)
	modulate.a=fade if fade>0 else (panel_alpha if panel_alpha>0 else 1.0)
	queue_redraw()

func label(x,y,t,n=18,c=TEXT,w=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),str(t),align,w,n,c)

func panel(r,c=INK,b=BORDER):
	draw_rect(r,c)
	draw_rect(r,b,false,1)

func button(r,t,fn,physical=false,n=17):
	var hot=r.has_point((get_local_mouse_position()-origin)/zoom)
	var fill=Color("42463c") if hot else Color("242922")
	if m.opened:fill=Color("315773") if hot else Color("172e42")
	if physical and m.opened:fill=Color("527e99") if hot else Color("44708b")
	panel(r,fill,(LCD if hot else Color("39617a")) if m.opened else (Color("85836b") if hot else Color("464b3e")))
	label(r.position.x,r.get_center().y+n*.34,t,n,TEXT,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	hits.append([r,fn])

func click(e):
	if m.opened and fade==0:return
	if not m.opened and fade>0:return
	if shown_line != m.current.get("line",{}):return
	if m.opened and m.page==2:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: m.scroll=mini(m.scroll+1,maxi(0,m.journal.size()-1))
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: m.scroll=maxi(0,m.scroll-1)
	if e.button_index!=MOUSE_BUTTON_LEFT: return
	for h in hits:
		if h[0].has_point((e.position-origin)/zoom):
			h[1].call()
			return
	if not m.opened: m.advance()

func _draw():
	hits.clear()
	area=get_viewport_rect().size
	origin=Vector2.ZERO
	zoom=1
	var s=m.current
	shown_line=s.get("line",{})
	if fade>0:
		draw_rect(Rect2(Vector2.ZERO,area),Color(0,0,0,.37*fade))
		zoom=minf(area.x/1450,area.y/780)*(.94+.06*fade)
		origin=area*.5-radio_model.CENTER*zoom+Vector2(0,90*(1-fade))
		draw_set_transform(origin,0,Vector2.ONE*zoom)
		device()
		draw_set_transform(Vector2.ZERO)
	elif panel_alpha>0 and outgoing: talk(outgoing)
	else:
		if s and s.mode=="bark": bark(s)
		if s and s.mode in ["hud","radio"]: notice(s)
		if show_prompt and is_instance_valid(m.prompt) and (not m.prompt.once or not m.finished.has(m.prompt.dialogue_id)):
			var p=area*.5+Vector2(-94,80)
			panel(Rect2(p,Vector2(188,38)))
			label(p.x+14,p.y+25,"[ E ]   "+m.prompt.prompt_text,18,GOLD)
	if m.debug_info and OS.is_debug_build():
		label(390,40,str(s.get("id","—")," / ",s.get("mode","—"),"  ",s.get("index",0),"   ",m.queue.map(func(q):return q.id),"   ",m.events),16,GOLD)

func wrap_text(body,width,n):
	var rows=[]
	var row=""
	for word in body.split(" "):
		if row and font.get_string_size(row+" "+word,0,-1,n).x>width:
			rows.append(row)
			row=""
		row+=(" " if row else "")+word
	rows.append(row)
	return rows

func bark(s):
	var actor=m.actors.get(s.line.who)
	if not is_instance_valid(actor) or actor.global_position.distance_to(m.player.global_position)>m.max_distance:return
	var top=actor.global_position+Vector3.UP*2.15
	if not m.camera.is_position_in_frustum(top):return
	var p=m.camera.unproject_position(top)
	var rows=wrap_text(s.line.text,360,19)
	var w=110.0
	for row in rows:w=maxf(w,font.get_string_size(row,0,-1,19).x+26)
	var h=42+rows.size()*24
	var x=clampf(p.x-w/2,8,area.x-w-8)
	var y=p.y-h-11
	if y<8:return
	var a=clampf(minf(s.time,s.duration+s.pause_after-s.time)*6,0,1)
	panel(Rect2(x,y,w,h),Color(INK,a*.89),Color(BORDER,a))
	draw_colored_polygon(PackedVector2Array([p,p+Vector2(-10,-12),p+Vector2(10,-12)]),Color(INK,a*.89))
	label(x+13,y+25,m.names[s.line.who].to_upper(),17,Color(GOLD,a))
	for i in rows.size():label(x+13,y+50+i*24,rows[i],19,Color(TEXT,a))

func talk(s):
	var w=minf(area.x*.86,1020)
	var rows=wrap_text(s.line.text,w-56,22)
	var h=104+rows.size()*28+s.options.size()*42
	var x=(area.x-w)/2
	var y=area.y-h-34
	panel(Rect2(x,y,w,h))
	label(x+26,y+31,m.names[s.line.who].to_upper(),20,GOLD)
	for row in rows:
		y+=28
		label(x+26,y+34,row,22)
	y+=52
	draw_line(Vector2(x+26,y),Vector2(x+w-26,y),BORDER)
	if not s.options:label(x+26,y+20,"Пробел   /   Далее" if s.time>=s.delay else "…",16,DIM)
	for i in s.options.size():
		var r=Rect2(x+25,y+10+i*42,w-50,38)
		if r.has_point(get_local_mouse_position()):draw_rect(r,Color("ffffff24"))
		label(r.position.x+14,r.position.y+26,str(i+1,".   ",s.options[i].text),20)
		hits.append([r,m.advance.bind(i)])

func notice(s):
	var incoming=s.data.get("reply",false)
	var w=minf(area.x*.47,560)
	var rows=wrap_text(s.line.text,w-40,18)
	var h=53+24*rows.size()+(39 if incoming else 43*s.options.size())
	var x=area.x-w-24
	var y=24
	panel(Rect2(x,y,w,h))
	draw_rect(Rect2(x,y,4,h),GOLD)
	label(x+20,y+28,m.names[s.line.who].to_upper(),16,GOLD)
	label(x+w-95,y+28,"РС-04",14,DIM)
	y+=34
	for row in rows:
		y+=24
		label(x+20,y,row,18)
	if incoming:
		label(x+20,y+36,"R   Продолжить сеанс" if s.mode=="radio" else "R   Ответить",17,GOLD)
	else:
		for i in s.options.size():
			button(Rect2(x+14,y+13+43*i,w-28,38),["U","I","O"][i]+"    "+s.options[i].text,m.advance.bind(i),false,16)

func instrument():
	var frame=radio_model.frame()
	var model=radio_model.get_texture()
	draw_texture_rect(model,Rect2(frame.position+Vector2(6,13),frame.size),false,Color(0,0,0,.4))
	draw_texture_rect(model,frame,false)
	# Map the raised key caps to the same plane as the text display.
	for i in 3:
		var key=Rect2(13,218+i*65,110,49)
		hits.append([key,select.bind(i)])
		if i==m.page:draw_circle(key.position+Vector2(10,25),3,Color("89e4ff"))
	for i in 2:
		hits.append([Rect2(1022,155+i*67,56,54),select.bind(posmod(m.page+2+i*2,3))])

func device():
	instrument()
	for j in 5:
		draw_rect(Rect2(192+j*6,80-[8,15,23,15,8][j],3,[8,15,23,15,8][j]),DARK)
	label(236,79,"ОРИОН   /   РС-04",21,DARK)
	var status="ПРИЁМ" if m.current.get("mode")=="radio" else "ОЖИДАНИЕ"
	if m.interference:status="СИГНАЛ НАЙДЕН" if m.puzzle.matched() else "ПОМЕХИ"
	label(496,78,status,16,DARK,220,HORIZONTAL_ALIGNMENT_RIGHT)
	button(Rect2(746,53,98,32),"R   ВЫХОД",m.toggle,false,14)
	for i in 3:
		var r=Rect2(184+i*222,101,216,42)
		button(r,["СВЯЗЬ","СИГНАЛ","ЖУРНАЛ"][i],select.bind(i),true)
		if m.page==i:
			draw_rect(r,DARK)
			label(r.position.x,129,["СВЯЗЬ","СИГНАЛ","ЖУРНАЛ"][i],18,LCD,216,HORIZONTAL_ALIGNMENT_CENTER)
	var split=m.page==1
	var width=315 if split else 660
	panel(Rect2(184,162,width,356),Color("122f49"),Color("4e859f"))
	var bottom=500
	if m.page==2:
		label(200,190,"АРХИВ   /   %02d    •    Колесо мыши для прокрутки"%m.journal.size(),16,LCD)
		button(Rect2(736,168,42,30),"↑",scroll_by.bind(1))
		button(Rect2(790,168,42,30),"↓",scroll_by.bind(-1))
	elif m.interference:
		if split:
			label(201,193,"НАСТРОЙКА ПРИЁМА",16,GOLD)
			draw_line(Vector2(201,206),Vector2(480,206),BORDER)
			label(201,236,"Совместите зелёную волну",18,TEXT)
			label(201,260,"с пунктирным эталоном.",18,TEXT)
			label(201,292,"Перетаскивайте ползунки",17,LCD)
			label(201,315,"левой кнопкой мыши.",17,LCD)
			draw_line(Vector2(201,338),Vector2(480,338),BORDER)
			label(201,493,"Канал готов" if m.puzzle.matched() else "Идёт настройка…",17,GREEN if m.puzzle.matched() else GOLD)
			bottom=469
		else:button(Rect2(196,461,width-24,43),"К настройке сигнала",select.bind(1))
		if not split:bottom=448
	elif m.current.get("mode")=="radio":
		var s=m.current
		if s.options:
			for i in s.options.size():
				bottom-=42
				var j=s.options.size()-i-1
				button(Rect2(196,bottom,width-24,38),str(j+1,". ",s.options[j].text),m.advance.bind(j))
		else:
			button(Rect2(196,461,width-24,43),"Завершить сеанс   [Пробел]" if s.index==s.data.lines.size()-1 else "Далее   [Пробел]",m.advance)
			bottom=448
	var end=m.journal.size()-(m.scroll if m.page==2 else 0)
	if end==0:label(203,257,"Нет сообщений",18,LCD)
	for i in range(end-1,-1,-1):
		var entry=m.journal[i]
		var rows=wrap_text(entry.text,width-36,18)
		bottom-=rows.size()*23+38
		if bottom<(342 if split and m.interference else (198 if m.page==2 else 159)):break
		label(202,bottom+24,m.names.get(entry.who,entry.who).to_upper(),16,GREEN)
		if m.page==2:label(542,bottom+24,"№ %03d    %s   %s"%[entry.order,entry.id,"★" if entry.important else ""],15,LCD)
		for j in rows.size():label(202,bottom+47+j*23,rows[j],18,TEXT)
	if split:scope()

func scroll_by(step):
	m.scroll=clampi(m.scroll+step,0,maxi(0,m.journal.size()-1))

func select(i):
	m.page=i

func graph(points,r,c,dashed=false,gain=1.,stroke=2.):
	var path=PackedVector2Array()
	for i in points.size():
		path.append(Vector2(r.position.x+r.size.x*i/(points.size()-1),r.get_center().y-points[i]*r.size.y*.48*gain))
	if dashed:
		for i in range(0,path.size()-5,10):draw_polyline(path.slice(i,i+6),c,2,true)
	else:draw_polyline(path,c,stroke,true)

func scope():
	var p=m.puzzle
	var r=Rect2(512,162,332,134)
	panel(r,Color("081f35"),Color("557e94"))
	for i in 13:draw_line(Vector2(522+i*26,193),Vector2(522+i*26,r.end.y-8),Color("18384d"))
	label(524,185,"– –  ЭТАЛОН",14,TEXT)
	label(672,185,"━━  РЕЗУЛЬТАТ",14,GREEN)
	var plot=Rect2(522,194,312,r.size.y-40)
	var gain=1./p.peak
	for i in 5:
		var y=plot.position.y+plot.size.y*i/4.
		draw_line(Vector2(522,y),Vector2(834,y),Color("426581") if i==2 else Color("16374c"))
	graph(p.result,plot,Color("76ffff38"),false,gain,6)
	graph(p.result,plot,GREEN,false,gain)
	if not m.interference:
		label(536,367,"Связь устойчива",20,DARK)
		return
	graph(p.target,plot,TEXT,true,gain)
	for i in p.waves.size():
		var y=321+i*38
		var w=p.waves[i]
		var center=TRACK_X+TRACK_WIDTH*.5
		var x=center+w[0]/p.max_amp*TRACK_WIDTH*.5
		var ink=GOLD if drag==i else DARK
		graph(p.sample([[p.max_amp,w[1],1]]),Rect2(518,y-11,40,22),DARK,false,3.)
		draw_rect(Rect2(TRACK_X,y-3,TRACK_WIDTH,6),Color("264659"))
		for j in 9:
			var tick=TRACK_X+j*TRACK_WIDTH/8.
			draw_line(Vector2(tick,y-8),Vector2(tick,y+8),DARK if j==4 else Color("5587a1"))
		draw_line(Vector2(center,y),Vector2(x,y),ink,3)
		panel(Rect2(x-7,y-12,14,24),ink,DARK)
		draw_line(Vector2(x,y-7),Vector2(x,y+7),LCD,2)
		label(796,y+6,"%+.1f"%w[0],16,ink)
	var ink=DARK
	label(518,432,"Совпадение  %d%%    /    Нужно  %d%%"%[floori(p.score),p.threshold],16,ink)
	draw_rect(Rect2(518,440,321,7),Color("335e79"))
	draw_rect(Rect2(518,440,p.score*3.21,7),ink)
	draw_rect(Rect2(518+p.threshold*3.21,437,2,13),GOLD)
	if p.matched():
		var r_confirm=Rect2(516,461,325,38)
		panel(r_confirm,GREEN if r_confirm.has_point((get_local_mouse_position()-origin)/zoom) else LCD,DARK)
		label(516,486,"Восстановить связь",17,DARK,325,HORIZONTAL_ALIGNMENT_CENTER)
		hits.append([r_confirm,m.confirm])
	else:
		panel(Rect2(516,461,325,38),Color("477892"),Color("46718b"))
		label(516,486,"Восстановить связь",17,Color("ceebff"),325,HORIZONTAL_ALIGNMENT_CENTER)
