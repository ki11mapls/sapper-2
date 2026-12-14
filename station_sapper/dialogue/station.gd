extends "manager.gd"

const Trigger = preload("trigger.gd")
const SIGNS = [Vector3(32,0,-24),Vector3(37,0,-28.6),Vector3(31,0,-32)]
@onready var game = get_parent()
var staging
var use_trigger
var idles := {}
var entry := ""
var original_operator: Dictionary
var seen_tools := {}
var skipped := {}
var east_delay := -1.0
var ending := -1.0
var quiet := 0.0
var travel := 0.0


func _ready():
	super._ready()
	player=game.player
	camera=game.camera
	read_data("res://station_sapper/dialogue/station.json")
	original_operator=library.operator.duplicate(true)
	actors.hero=player
	spawn("krest",[25.64,16.9],"ffe6c1",-1.4)
	spawn("bato",[27.43,16.46],"a8bcad",1.35)
	staging=preload("staging.gd").new()
	game.add_child(staging)
	staging.build(game,SIGNS)
	actors.operator=staging.man
	use_trigger=Trigger.new()
	use_trigger.manager=self
	use_trigger.dialogue_id="operator"
	use_trigger.position=actors.operator.position
	use_trigger.distance=-1
	use_trigger.activation="use"
	use_trigger.interruptible=false
	add_child(use_trigger)
	story.connect(on_story)
	line_started.connect(on_line)

func spawn(id,point,tint,yaw):
	var dummy=preload("../sapper/player.gd").new()
	dummy.model=Node3D.new()
	dummy.build_model()
	var model=dummy.model
	idles[id]=dummy.animator
	dummy.free()
	actors[id]=model
	model.name=id
	add_child(model)
	model.position=game.surface(point)
	model.rotation.y=yaw
	model.get_child(0).get_node("Skeleton3D/material").material_override.albedo_color=Color(tint)
	idles[id].advance(1.3 if id=="bato" else .1)

func on_line(who,action):
	if action=="metal": game.kit.emit_at("metal",actors.krest.position)
	if action=="cloth": game.kit.emit_at("gear",actors[who].position)
	if action in ["laugh","chuckle"]: game.kit.emit_at("laughter")
	if action=="cough": game.kit.emit_at("cough")
	if action=="click" or (current.index==0 and current.mode=="hud"): game.kit.emit_at("click")
	if action in ["laugh","chuckle","cough","surprise"]: staging.react(action)

func finish(success):
	var old=current.get("mode")
	if old in ["radio","hud"]: game.kit.emit_at("click")
	if old=="radio": opened=false
	quiet=.55
	super.finish(success)

func on_story(id):
	match id:
		"mission_received":
			game.notify("Добраться до насосной\nНайти оператора и выяснить, что произошло.",5)
		"operator_dialogue_completed":
			if events.has("door_learned"): request("report")
		"station_incident_reported":
			if events.has_all(["mission_received","yard_reached","operator_dialogue_completed","door_learned"]):
				ending=0.
				player.velocity=Vector3.ZERO
				game.cat.reset()

func locked():
	return super.locked() or current.get("id")=="report" or ending>=0

func _input(e):
	if ending>=0 or current.get("id")=="report": return
	super._input(e)

func reach_yard():
	if not events.has("mission_received") or events.has("yard_reached"):return
	var p=player.position
	if p.x<131 or p.x>171 or -p.z<88.65 or -p.z>123.35:return
	var near=INF
	for group in game.cat.finds.passages:
		if group.entrance and game.cat.finds.is_open(group) and group.pos.distance_to(p)<near:
			near=group.pos.distance_to(p)
			entry=group.id
	if entry:
		east_delay=-1.
		library.operator=original_operator.duplicate(true)
		if entry=="ServiceGate":
			for line in library.operator.lines:
				if line.get("animation")=="road" and line.who=="operator":
					line.text="Так ты же у дороги был! Я сюда на велосипеде езжу!"
				elif line.get("animation")=="road" and line.who=="hero":
					line.text="Тут, оказывается, дорога до самых ворот. А я через холм."
		emit_once("yard_reached")
		game.notify("Поговорить с оператором насосной",3)
		if current and current.id!="call": finish(false)
		queue.clear()

func east_success():
	if events.has("mission_received") and not events.has("yard_reached") and not started.has("east_clear"):
		east_delay=1.1

func remember():
	return {"entry":entry,"east":east_delay,"yard":events.has("yard_reached")}

func rollback(data):
	# The initial assignment and conversations are memories. Restore only
	# geography and pending effects that depend on the saved world.
	entry=data.get("entry","")
	east_delay=data.get("east",-1.)
	if not data.get("yard",false):
		events.erase("yard_reached")
		events.erase("greeted")
		finished.erase("hello")
	if current and current.id not in ["call","van"]:
		if current.id=="east_clear":started.erase("east_clear")
		finish(false)
	queue.clear()
	prompt=null
	opened=false
	quiet=.5

func near_passage():
	for group in game.cat.finds.passages:
		if player.position.distance_to(group.pos)<11 and not game.cat.finds.is_open(group):
			return true
	return false

func hint():
	if not events.has("mission_received"): return ""
	if events.has("yard_reached"):return ""
	if near_passage() and not seen_tools.has(KEY_4) and game.tool!=4:
		return "4   Кошка"
	if (events.has("warning_completed") or skipped.has("mine_warning")) and game.stage<3:
		if not seen_tools.has(KEY_1):return "1   Выбрать детектор"
		if not seen_tools.has(KEY_2) or not seen_tools.has(KEY_3):
			var parts=[]
			if not seen_tools.has(KEY_2):parts.append("2   Белый флажок")
			if not seen_tools.has(KEY_3):parts.append("3   Красный флажок")
			return "       ".join(parts)
	if travel>8 and not seen_tools.has(KEY_M):return "M / Tab   Схема"
	return ""

func context(delta):
	if not events.has("intro_completed") or game.completed or opened:return
	if not events.has("mission_received"):
		if not current and quiet<=0:request("call")
		return
	travel+=delta
	reach_yard()
	var p=player.position
	var east=game.cat.finds.passages[0]
	var near_east=p.distance_to(east.pos)
	var at_gate=false
	for passage in game.cat.finds.passages:
		if passage.entrance and p.distance_to(passage.pos)<12:at_gate=true
	var candidates=[]
	if events.has("yard_reached"):
		if p.distance_to(actors.operator.position)<6:candidates.append("hello")
	elif at_gate:candidates.append("yard_approach")
	elif game.stage<6 and p.distance_to(game.stages[4].goal)<13:candidates.append("station_visible")
	elif game.stage<5 and p.distance_to(game.stages[3].goal)<11:candidates.append("middle_ascent_dialogue")
	elif game.stage<4 and near_east<12:
		if not game.cat.finds.is_open(east):candidates.append("east_bend_dialogue")
	elif game.stage<3 and p.distance_to(game.stages[1].goal)<8:candidates.append("tea")
	elif game.stage<2:
		for sign_pos in staging.signs:
			if p.distance_to(sign_pos)<4.2:
				emit_once("warning_seen")
				candidates.append("mine_warning")
				break
	if east_delay>=0:
		east_delay-=delta
		if east_delay<=0:
			east_delay=-1.
			if near_east<15 and not events.has("yard_reached"):
				if current.get("id")=="east_bend_dialogue":finish(false)
				request("east_clear")
	if current and current.mode=="hud" and current.id!="report":
		var stale={"mine_warning":2,"tea":3,"east_bend_dialogue":4,"east_clear":4,"middle_ascent_dialogue":5,"station_visible":6}
		var next_zone=not candidates.is_empty() and stale.get(candidates.front(),99)>stale.get(current.id,99)
		if game.stage>=stale.get(current.id,99) or next_zone or (current.id=="yard_approach" and not at_gate):
			skipped[current.id]=true
			finish(false)
	if current or quiet>0:return
	for id in candidates:
		if not skipped.has(id) and not finished.has(id):
			request(id)
			break

func _process(delta):
	available=not (game.failed or game.paused or game.map_open or game.briefing or game.editing_view() or game.completed)
	can_open=game.cat.phase==game.cat.Phase.READY
	if game.failed:opened=false
	if available and can_open and not locked():
		quiet=maxf(0,quiet-delta)
		context(delta)
	use_trigger.distance=3.8 if events.has("yard_reached") and events.has("greeted") and not current else -1
	view.show_prompt=use_trigger.distance>0
	if can_open or locked():super._process(delta)
	else:visible=false
	if ending>=0 and not game.completed:
		ending+=delta
		if ending>=4.65:
			emit_once("mission_completed")
			game.completed=true

	if locked():
		player.enabled=false
		player.velocity=Vector3.ZERO
	for id in idles:idles[id].advance(delta)
	var scene_id=current.get("id","")
	var action=current.get("line",{}).get("animation","")
	if scene_id=="van":
		var speaker=current.line.who
		for id in ["hero","krest","bato"]:
			var other=speaker if speaker!=id else ("bato" if id=="krest" and current.index<5 else ("hero" if id=="krest" else "krest"))
			face(player.model if id=="hero" else actors[id],actors[other].position,delta)
	elif scene_id=="operator":face(player.model,actors.operator.position,delta)
	staging.direct(delta,scene_id,action,entry,ending)

func face(body,target,dt):
	var dir=target-body.global_position
	body.rotation.y=lerp_angle(body.rotation.y,atan2(-dir.x,-dir.z),1-exp(-6*dt))
