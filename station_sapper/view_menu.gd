extends Control

var settings_path := "user://station_view.cfg"
const GOLD := Color("dfbb7e")
const TEXT := Color("e6e5db")
const DIM := Color("adada0")
const FIELDS := {
	"fov":["Угол обзора (FOV)",45.,110.,1.,90.,"%.0f°"],
	"distance":["Расстояние",3.,14.,.1,5.,"%.1f м"],
	"zoom":["Масштаб",.65,2.5,.05,1.5,"×%.2f"],
	"pitch":["Наклон",30.,75.,1.,43.,"%.0f°"],
	"yaw":["Поворот",-180.,180.,1.,21.,"%.0f°"],
	"speed":["Скорость слежения",4.,30.,1.,14.,"%.0f"]
}
var game
var perspective := true
var values := {}
var saved := {}
var dragging := ""
var error := false
var font := ThemeDB.fallback_font

func pause_button() -> Rect2:
	return Rect2(size/2+Vector2(12,132),Vector2(303,44))

func _ready():
	hide()
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	load_view()

func load_view():
	var config=ConfigFile.new()
	if FileAccess.file_exists(settings_path): config.load(settings_path)
	var mode=config.get_value("view","perspective",true)
	perspective=mode if mode is bool else true
	for id in FIELDS:
		var f=FIELDS[id]
		var v=config.get_value("view",id,f[4])
		values[id]=clampf(v,f[1],f[2]) if typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(v) else f[4]
	apply_view()

func apply_view():
	var cam: Camera3D=game.camera
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE if perspective else Camera3D.PROJECTION_ORTHOGONAL
	cam.fov=values.fov
	cam.rotation_degrees=Vector3(-values.pitch,values.yaw,0)
	game.level.camera_zoom=values.zoom
	game.level.view_distance=values.distance
	game.level.follow_speed=values.speed
	game.level.follow(true)
	queue_redraw()

func preset(use_perspective:bool):
	perspective=use_perspective
	for id in FIELDS:values[id]=FIELDS[id][4]
	apply_view()

func close(save:bool):
	dragging=""
	if save:
		var config=ConfigFile.new()
		config.set_value("view","perspective",perspective)
		for id in values:config.set_value("view",id,values[id])
		if config.save(settings_path)!=OK:
			error=true
			queue_redraw()
			return
	else:
		perspective=saved.perspective
		values=saved.values
		apply_view()
	hide()

func corner() -> Vector2:
	return Vector2(size.x-416,roundf((size.y-568)/2))

func fields() -> Array:
	return (["fov","distance"] if perspective else ["zoom"])+["pitch","yaw","speed"]

func slider(id:String,x:float):
	var f=FIELDS[id]
	values[id]=snappedf(lerpf(f[1],f[2],clampf((x-26)/340.,0,1)),f[3])
	apply_view()

func _input(e):
	var key=e.physical_keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if not visible:
		var from_pause=game.paused and not game.failed and not game.completed
		var clicked=from_pause and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and pause_button().has_point(e.position)
		if not clicked and key!=KEY_K:return
		if not from_pause and (not game.active() or game.cat.phase!=game.cat.Phase.READY):return
		saved={"perspective":perspective,"values":values.duplicate()}
		error=false
		show()
		game.player.enabled=false
		game.player.velocity=Vector3.ZERO
		get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if key==KEY_ESCAPE:
		close(false)
	elif key in [KEY_K,KEY_ENTER,KEY_KP_ENTER]:
		close(true)
	elif e is InputEventMouseMotion:
		if dragging and e.button_mask&MOUSE_BUTTON_MASK_LEFT:slider(dragging,e.position.x-corner().x)
		queue_redraw()
	elif e is InputEventMouseButton:
		if not e.pressed:
			dragging=""
			return
		var p=e.position-corner()
		for id in fields():
			var y=174+fields().find(id)*62
			if not Rect2(16,y-36,360,54).has_point(p):continue
			var f=FIELDS[id]
			if e.button_index==MOUSE_BUTTON_LEFT and absf(p.y-y)<17:
				dragging=id
				slider(id,p.x)
			elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var step=1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1
				values[id]=clampf(values[id]+step*f[3],f[1],f[2])
				apply_view()
			return
		if e.button_index!=MOUSE_BUTTON_LEFT:return
		if Rect2(24,78,168,40).has_point(p):preset(true)
		elif Rect2(200,78,168,40).has_point(p):preset(false)
		elif Rect2(24,478,130,44).has_point(p):close(false)
		elif Rect2(164,478,204,44).has_point(p):close(true)

func label(x,y,t,n=16,c=TEXT,w=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),t,align,w,n,c)

func button(r:Rect2,title:String,selected:bool):
	var hot=r.has_point(get_local_mouse_position()-corner())
	draw_rect(r,GOLD if selected else Color("48483f") if hot else Color("2a2c28"))
	draw_rect(r,GOLD if hot else Color("726955"),false,1)
	label(r.position.x,r.get_center().y+6,title,16,Color("141511") if selected else TEXT,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _draw():
	draw_set_transform(corner())
	var panel=Rect2(0,0,392,568)
	draw_rect(panel,Color("141613f5"))
	draw_rect(panel,Color("656351"),false,1)
	label(24,40,"Камера",25,GOLD)
	label(24,64,"Выберите исходный вид",15,DIM)
	button(Rect2(24,78,168,40),"Перспектива",perspective)
	button(Rect2(200,78,168,40),"Орто  ×1,5",not perspective)
	var y=174
	for id in fields():
		var f=FIELDS[id]
		var x=26+340*inverse_lerp(f[1],f[2],values[id])
		label(24,y-18,f[0])
		label(220,y-18,f[5]%values[id],16,GOLD,148,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(26,y-2,340,4),Color("45473e"))
		draw_rect(Rect2(26,y-2,x-26,4),GOLD)
		draw_rect(Rect2(x-4,y-8,8,16),TEXT if dragging==id else GOLD)
		y+=62
	label(24,456,"Ошибка сохранения" if error else "Колесо мыши  ·  точная настройка",15,DIM)
	button(Rect2(24,478,130,44),"Отмена",false)
	button(Rect2(164,478,204,44),"Сохранить",true)
	label(24,548,"K  /  Enter   сохранить      Esc   отменить",15,DIM)
