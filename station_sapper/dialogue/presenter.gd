extends Control

const GOLD=Color("dfb778")
const TEXT=Color("e5e3dc")
const DIM=Color("b1af9e")
const INK=Color("101110eb")
const BORDER=Color("625e50")
const LCD=Color("adc88d")
const GREEN=Color("b1df82")
const DARK=Color("151b16")
var m
var font=ThemeDB.fallback_font
var hits=[]
var fade:=0.0
var origin:=Vector2.ZERO
var zoom:=1.0
var metal
var area:Vector2
var show_prompt=true

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	metal=preload("case.gd").new().texture()

func _process(dt):
	fade=move_toward(fade,1 if m.opened else 0,dt*6.5)
	modulate.a=fade if fade>0 else 1.0
	queue_redraw()

func label(x,y,t,n=18,c=TEXT,w=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),str(t),align,w,n,c)

func panel(r,c=INK,b=BORDER):
	draw_rect(r,c)
	draw_rect(r,b,false,1)

func button(r,t,fn,physical=false,n=17):
	var hot=r.has_point((get_local_mouse_position()-origin)/zoom)
	var fill=Color("42463c") if hot else Color("242922")
	if physical:
		draw_rect(r.grow(3),Color("0c0e0b"))
		draw_rect(r.grow(1),Color("777562"))
	panel(r,fill,Color("85836b") if hot else Color("464b3e"))
	label(r.position.x,r.get_center().y+n*.34,t,n,TEXT,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	hits.append([r,fn])

func click(e):
	if m.opened and fade==0:return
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
	if fade>0:
		draw_rect(Rect2(Vector2.ZERO,area),Color(0,0,0,.37*fade))
		zoom=minf(area.x/1080,area.y/700)*(.94+.06*fade)
		origin=(area-Vector2(1000,590)*zoom)/2+Vector2(0,90*(1-fade))
		draw_set_transform(origin,0,Vector2.ONE*zoom)
		device()
		draw_set_transform(Vector2.ZERO)
	elif s and s.mode=="talk": talk(s)
	else:
		if s and s.mode=="bark": bark(s)
		if s and s.mode=="hud": notice(s)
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
	var w=area.x*.73
	var rows=wrap_text(s.line.text,w-56,22)
	var h=91+rows.size()*28+s.options.size()*42
	var x=(area.x-w)/2
	var y=area.y-h-34
	panel(Rect2(x,y,w,h))
	label(x+26,y+31,m.names[s.line.who].to_upper(),20,GOLD)
	for row in rows:
		y+=28
		label(x+26,y+34,row,22)
	y+=52
	draw_line(Vector2(x+26,y),Vector2(x+w-26,y),BORDER)
	if not s.options:label(x+26,y+26,"Пробел   /   Далее" if s.time>=s.delay else "…",16,DIM)
	for i in s.options.size():
		var r=Rect2(x+25,y+10+i*42,w-50,38)
		if r.has_point(get_local_mouse_position()):draw_rect(r,Color("ffffff24"))
		label(r.position.x+14,r.position.y+26,str(i+1,".   ",s.options[i].text),20)
		hits.append([r,m.advance.bind(i)])

func notice(s):
	var rows=wrap_text(s.line.text,336,19)
	var y=area.y-284-24*rows.size()-(45 if s.data.get("reply",false) else 0)
	panel(Rect2(24,y,422,area.y-208-y))
	draw_rect(Rect2(52,y+15,4,22),GOLD)
	draw_rect(Rect2(46,y+32,28,44),GOLD)
	draw_rect(Rect2(50,y+37,20,12),INK)
	for i in 9:draw_circle(Vector2(53+i%3*7,y+55+floori(i/3.0)*7),2,INK)
	label(96,y+30,m.names[s.line.who].to_upper(),18,GOLD)
	for i in 11:
		var h=3+abs(sin(i*2.3+s.time*7))*8
		draw_line(Vector2(350+i*6,y+23-h),Vector2(350+i*6,y+23+h),GOLD,2)
	for row in rows:
		y+=24
		label(96,y+35,row,19)
	if s.data.get("reply",false):
		draw_line(Vector2(96,y+52),Vector2(426,y+52),BORDER)
		label(96,y+82,"[ R ]   Открыть рацию",18,GOLD)

func device():
	draw_texture(metal,Vector2.ZERO)
	for i in 3:
		var center=Vector2(936,192+i*134)
		var direction=Vector2.UP.rotated((m.page-i)*.65)
		draw_line(center+direction*8,center+direction*(22 if i==2 else 29),GOLD,4,true)
		hits.append([Rect2(center-Vector2(42,42),Vector2(84,84)),select.bind(i)])
		for j in 11:
			var tick=Vector2.UP.rotated((j-5)*.37)
			draw_line(center+tick*47,center+tick*51,DIM,1,true)
	var light=GOLD if m.interference else GREEN
	for i in range(6,0,-1):draw_circle(Vector2(942,97),i*4,Color(light,.055))
	draw_circle(Vector2(942,97),10,light)
	label(190,79,"РС-04  «ГОРИЗОНТ»",21,GOLD)
	label(540,78,"ПОМЕХИ" if m.interference else ("ПРИЁМ" if m.current.get("mode")=="radio" else "ОЖИДАНИЕ"),16,LCD)
	button(Rect2(746,53,98,32),"R   ВЫХОД",m.toggle,false,14)
	for i in 3:
		var r=Rect2(184+i*222,101,216,42)
		button(r,["СВЯЗЬ","СИГНАЛ","ЖУРНАЛ"][i],select.bind(i),true)
		if m.page==i:
			draw_rect(r,LCD)
			label(r.position.x,129,["СВЯЗЬ","СИГНАЛ","ЖУРНАЛ"][i],18,DARK,216,HORIZONTAL_ALIGNMENT_CENTER)
	var split=m.page==1
	var width=315 if split else 660
	panel(Rect2(184,162,width,356),Color("151c1599"),Color("434b38"))
	var bottom=500
	if m.page==2:
		label(200,190,"АРХИВ   /   %02d    •    Колесо мыши для прокрутки"%m.journal.size(),16,LCD)
		button(Rect2(736,168,42,30),"↑",scroll_by.bind(1))
		button(Rect2(790,168,42,30),"↓",scroll_by.bind(-1))
	elif m.interference:
		button(Rect2(196,461,width-24,43),"К настройке сигнала" if not split else "Сигнал потерян",select.bind(1))
		bottom=448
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
		if bottom<(198 if m.page==2 else 159):break
		label(202,bottom+24,m.names.get(entry.who,entry.who).to_upper(),16,GREEN)
		if m.page==2:label(542,bottom+24,"№ %03d    %s   %s"%[entry.order,entry.id,"★" if entry.important else ""],15,LCD)
		for j in rows.size():label(202,bottom+47+j*23,rows[j],18,TEXT)
	if split:scope()

func scroll_by(step):
	m.scroll=clampi(m.scroll+step,0,maxi(0,m.journal.size()-1))

func select(i):
	m.page=i

func graph(points,r,c,dashed=false):
	var path=PackedVector2Array()
	for i in points.size():
		path.append(Vector2(r.position.x+r.size.x*i/(points.size()-1),r.get_center().y-points[i]*r.size.y*.48))
	if dashed:
		for i in range(0,path.size()-5,10):draw_polyline(path.slice(i,i+6),c,2,true)
	else:draw_polyline(path,c,2,true)

func scope():
	var p=m.puzzle
	var third=p.waves.size()==3
	var r=Rect2(512,162,332,96 if third else 134)
	panel(r,DARK,Color("424f38"))
	for i in 13:draw_line(Vector2(522+i*26,193),Vector2(522+i*26,r.end.y-8),Color("273226"))
	label(524,185,"– –  ЦЕЛЬ",14,TEXT)
	label(672,185,"━━  РЕЗУЛЬТАТ",14,GREEN)
	var plot=Rect2(522,194,312,r.size.y-40)
	graph(p.result,plot,GREEN)
	if not m.interference:
		label(536,367,"Связь устойчива",20,LCD)
		return
	graph(p.target,plot,TEXT,true)
	for i in p.waves.size():
		var y=266+i*48 if third else 307+i*49
		var w=p.waves[i]
		graph(p.sample([w]),Rect2(516,y,53,36),LCD)
		button(Rect2(578,y,36,36),"‹",p.shift_frequency.bind(i,-1),false,24)
		label(614,y+24,"Частота "+str(w[1]),16,LCD,96,HORIZONTAL_ALIGNMENT_CENTER)
		button(Rect2(710,y,36,36),"›",p.shift_frequency.bind(i,1),false,24)
		button(Rect2(758,y,84,36),"Знак  +" if w[2]>0 else "Знак  −",p.invert.bind(i),true)
	var base=416
	label(518,base+15,"СОВПАДЕНИЕ   %d%%   /   %d%%"%[floori(p.score),p.threshold],16,LCD)
	draw_rect(Rect2(518,base+24,321,7),Color("343f2d"))
	draw_rect(Rect2(518,base+24,p.score*3.21,7),LCD)
	button(Rect2(516,base+45,325,38),"Восстановить" if p.score>=p.threshold else "Настройте волну",m.confirm,true)

