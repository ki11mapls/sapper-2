extends "manager.gd"

const Trigger = preload("trigger.gd")
@onready var game = get_parent()
var call_trigger
var use_trigger

func _ready():
	super._ready()
	player=game.player
	camera=game.camera
	read_data("res://station_sapper/dialogue/station.json")
	actors.hero=player
	spawn("krest",[25.85,16.9],"ffe6c1",-1.4)
	spawn("bato",[28.5,16.3],"a8bcad",1.35)
	spawn("operator",[142.25,94.9],"aa9783",-0.6)
	make_trigger("van",actors.krest.position,6)
	call_trigger=make_trigger("call",player.position,0,"manual")
	make_trigger("tea",game.surface([45,42]),8)
	var greeting=make_trigger("hello",actors.operator.position,6)
	greeting.priority=2
	use_trigger=make_trigger("operator",actors.operator.position,3.8,"use")

func spawn(id,point,tint,yaw):
	var dummy=preload("../sapper/player.gd").new()
	dummy.model=Node3D.new()
	dummy.build_model()
	var model=dummy.model
	dummy.free()
	model.name=id
	add_child(model)
	model.position=game.surface(point)
	model.rotation.y=yaw
	model.get_child(0).get_node("Skeleton3D/material").material_override.albedo_color=Color(tint)
	if id=="operator":
		var skeleton=model.get_child(0).get_node("Skeleton3D")
		var head=BoneAttachment3D.new()
		skeleton.add_child(head)
		head.bone_name="mixamorig_Head"
		var beard=MeshInstance3D.new()
		beard.mesh=SphereMesh.new()
		head.add_child(beard)
		beard.scale=Vector3(.158,.088,.107)/100
		beard.position=Vector3(0,.026,.097)/100
		beard.material_override=StandardMaterial3D.new()
		beard.material_override.albedo_color=Color("beb5a0")
	actors[id]=model

func make_trigger(id,pos,radius,kind="enter"):
	var t=Trigger.new()
	t.manager=self
	t.dialogue_id=id
	t.position=pos
	t.distance=radius
	t.activation=kind
	add_child(t)
	return t

func _process(delta):
	available=not (game.failed or game.paused or game.map_open or game.briefing or game.editing_view())
	can_open=game.cat.phase==game.cat.Phase.READY
	view.show_prompt=not game.completed
	use_trigger.distance=9 if game.completed else 3.8
	if game.failed:
		opened=false
		if current.get("mode")=="talk": finish(false)
	if available and player.position.distance_to(call_trigger.position)>4.5: call_trigger.trigger()
	super._process(delta)
	var talking=current.get("mode")=="talk"
	game.level.dialogue_zoom=1.6 if talking else 0.0
	if locked():
		player.enabled=false
		player.velocity=Vector3.ZERO
	if talking:
		var dir=actors.operator.position-player.position
		player.model.rotation.y=atan2(-dir.x,-dir.z)
		actors.operator.rotation.y=atan2(dir.x,dir.z)
