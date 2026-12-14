extends Node3D
signal cue(event: String, point: Vector3)
enum Phase { READY, CHARGE, FLIGHT, PULL, RECOVER }
@export_group("Throw")
@export_range(1.0,12.0,0.1) var reach := 5.5
@export_range(.1,1.5,.05) var landing_radius := .72
@export_range(0.4,4.0,0.05) var sweep_seconds := 1.35
@export_group("Puzzle")
@export_range(1,12) var pulses := 3
@export_range(0.5,10,0.1) var pulse_seconds := 3.2
@export_group("Animation")
@export_range(0.15,2,0.05) var flight_seconds := 0.55
@export_range(0.15,2,0.05) var return_seconds := 0.55
@export_range(0,2,0.05) var arc_height := 0.9
@export_range(0.01,0.08,0.005) var cable_width := 0.032
@export_range(0.5,2,0.05) var model_scale := 1.0
@export_range(0.4,5,0.1) var notice_seconds := 1.8
@export_range(0.01,0.4,0.01) var hand_offset := 0.105

@onready var game = get_parent()
var phase := Phase.READY
var locked: Dictionary = {}
var clock := 0.0
var charge := 0.0
var count := 0
var status := ""
var notice := ""
var notice_time := 0.0
var head := Node3D.new()
@onready var finds = $Finds
var kick:=0.0
var segments: Array[MeshInstance3D] = []
var origin: Vector3
var end: Vector3
var facing := Vector3.FORWARD
var win := false
var hold := Vector3.ZERO

func piece(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var node: MeshInstance3D=game.cube(parent,at,size,0.5)
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func paint(color: Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=0.56
	return m

func setup() -> void:
	game.player.pose.cat = self
	head.name="Cat"
	add_child(head)
	head.add_child(preload("res://station_sapper/kit.gd").make("Grapple"))
	var line:=paint(Color("#b59a68"))
	head.scale=Vector3.ONE*model_scale
	for i in 10:
		segments.append(piece(self,Vector3.ZERO,Vector3(cable_width,cable_width,1),line))
	reset()

func relax() -> void:
	kick=0
	if not locked.is_empty():locked.node.position=Vector3.ZERO
	game.player.model.rotation.x=0

func reset() -> void:
	relax()
	phase=Phase.READY
	locked={}
	count=0
	charge=0
	clock=0
	notice_time=0
	win=false
	head.hide()
	for part in segments:part.hide()

func feedback(text:String) -> void:
	notice=text
	notice_time=notice_seconds
	cue.emit("gear",game.player.position)

func cancel() -> void:
	reset()
	feedback("Действие отменено")

func aim_throw(point:Vector3) -> void:
	pose(point)
	origin=hold
	head.position=origin
	var base:Vector3=game.player.position
	var distance:=lerpf(.65,reach,charge)
	var goal:=base+facing*distance
	var ground:Dictionary=game.ground_at(goal)
	end=goal+Vector3.UP*.18 if ground.is_empty() else ground.position+Vector3.UP*.18
	status="Дальность   %.1f м   /   %.1f м" % [distance,reach]

func launch(mouse:Vector2) -> void:
	aim_throw(game.cursor_ground(mouse))
	var closest:=landing_radius
	for t in finds.objects:
		if t.open:continue
		var d:=end.distance_to(t.pos+Vector3.UP*.18)
		if d<closest:
			closest=d
			locked=t
	if not locked.is_empty():end=finds.point(locked)
	if not clear_path(origin,end):
		reset()
		feedback("Путь перекрыт")
		return
	phase=Phase.FLIGHT
	clock=0
	cue.emit("throw",origin)

func arc(a:Vector3,b:Vector3,t:float) -> Vector3:
	return a.lerp(b,t)+Vector3.UP*sin(t*PI)*arc_height

func clear_path(a:Vector3,b:Vector3) -> bool:
	if not game.visible_between(a,b):return false
	var prev:=a
	for i in range(1,11):
		var next:=arc(a,b,i/10.0)
		if not game.visible_between(prev,next) or not game.visible_between(a,next):return false
		prev=next
	return true

func input_event(event:InputEvent) -> void:
	if not event is InputEventMouseButton:return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		cancel()
		return
	if phase==Phase.PULL and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_LEFT]:
		count+=1
		kick=finds.recoil_seconds
		finds.burst(locked.pos,false)
		if count>=pulses:
			win=true
			phase=Phase.RECOVER
			clock=0
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:return
	if phase==Phase.READY and event.pressed:
		if game.scan_on:return
		phase=Phase.CHARGE
		head.show()
		aim_throw(game.cursor_ground(event.position))
		clock=0
		notice_time=0
		cue.emit("swing",hold)
	elif phase==Phase.CHARGE and not event.pressed:
		launch(event.position)

func pose(point:Vector3) -> void:
	var pos:Vector3=game.player.position
	var offset:=point-pos
	offset.y=0
	if offset.length()>.08:facing=offset.normalized()
	var right:=facing.cross(Vector3.UP)
	hold=game.player.hand_position(true)+facing*hand_offset-Vector3.UP*.045
	if not game.visible_between(pos+Vector3.UP*1.1,hold):
		hold=pos+Vector3.UP*1.1+right*.16

func tick(delta:float,_mouse:Vector2) -> void:
	if game.tool!=4 or not game.active() or game.scan_on:
		if head.visible or phase!=Phase.READY:reset()
		return
	notice_time=maxf(0,notice_time-delta)
	clock+=delta
	var pos: Vector3=game.player.position
	if phase==Phase.READY:
		pose(game.pointer_pos)
		status="Удерживайте ЛКМ для броска"
		head.position=hold
	else:
		if locked.get("open",false) or pos.distance_to(origin)>2.0:
			cancel()
			return
		match phase:
			Phase.CHARGE:
				charge=minf(clock/sweep_seconds,1)
				aim_throw(game.pointer_pos)
			Phase.FLIGHT:
				status="Кошка в полёте"
				var t:=minf(clock/flight_seconds,1)
				head.position=arc(origin,end,t)
				if t>=1:
					phase=Phase.RECOVER if locked.is_empty() else Phase.PULL
					clock=0
					cue.emit("land",end)
			Phase.PULL:
				status="ЛКМ или колесо вниз   %d / %d"%[count,pulses]
				if clock>=pulse_seconds:
					phase=Phase.RECOVER
					clock=0
			Phase.RECOVER:
				if clock <= delta:cue.emit("rope",head.position)
				status="Возврат"
				var t:=smoothstep(0,return_seconds,clock)
				pose_return(t)
				if t>=1:
					var success:=win
					var timed_out:=not locked.is_empty()
					if success:finds.complete(locked)
					reset()
					if not success and timed_out:feedback("Время вышло")
					return
	head.visible=true
	head.rotation.y=atan2(-facing.x,-facing.z)
	kick=maxf(0,kick-delta)
	var strength:=sin(PI*kick/finds.recoil_seconds)
	if phase!=Phase.READY:
		game.player.model.rotation.x=strength*.035
		game.player.model.rotation.y=lerp_angle(game.player.model.rotation.y,atan2(-facing.x,-facing.z),1-exp(-18*delta))
	if not locked.is_empty():
		locked.node.position=Vector3(.028*sin(48*kick),.045,0)*strength
		if phase==Phase.PULL:head.position=end-facing*.07*strength
	var start: Vector3=game.player.hand_position(true)
	if phase!=Phase.READY and not game.visible_between(start,head.position):
		reset()
		feedback("Путь перекрыт")
		return
	# Keep collision checks on the gameplay arc. Only the rendered mesh and
	# the free end of the rope follow the wrist through the release.
	var tip := head.position
	if phase==Phase.FLIGHT:
		var hand := start+facing*hand_offset-Vector3.UP*.045
		tip=hand.lerp(tip,smoothstep(.13,.25,clock))
	head.get_child(0).global_position=tip
	for i in segments.size():
		var piece_node:=segments[i]
		var sag:=minf(.24,start.distance_to(tip)*.085)
		if phase==Phase.PULL:sag=.11*(1-strength)
		var a:=start.lerp(tip,i/10.0)+Vector3.DOWN*sag*sin(i*PI/10)
		var b:=start.lerp(tip,(i+1)/10.0)+Vector3.DOWN*sag*sin((i+1)*PI/10)
		piece_node.visible=a.distance_squared_to(b)>.000001
		if not piece_node.visible:continue
		piece_node.position=(a+b)*.5
		piece_node.look_at(b,Vector3.RIGHT if absf((a-b).normalized().y)>.99 else Vector3.UP)
		piece_node.scale.z=a.distance_to(b)*1.01

func pose_return(t:float) -> void:
	var catch_point:Vector3=game.player.hand_position(true)+facing*hand_offset-Vector3.UP*.045
	head.position=arc(end,origin.lerp(catch_point,t),t)
