extends Node3D

@export var dialogue_id := ""
@export var prompt_text := "Поговорить"
@export_enum("enter","use","event","manual") var activation := "enter"
@export var story_event := ""
@export_enum("inherit","bark","talk","hud","radio") var mode := "inherit"
@export_range(-1,2) var priority := -1
@export var once := true
@export var delay := 0.0
@export var distance := 3.0
@export var reply := false
@export var interruptible := true
@export var manager_path: NodePath
var manager
var fired := false
var inside := false
var remaining := -1.0

func _ready():
	add_to_group("dialogue_triggers")
	_bind_manager()

func _bind_manager():
	if manager == null and not manager_path.is_empty():
		manager = get_node_or_null(manager_path)
	if manager == null:
		manager = get_tree().get_first_node_in_group("dialogue_manager")
	if manager and activation=="event":
		manager.story.connect(_story)

func _story(id):
	if id==story_event: trigger()

func trigger():
	if manager and not (once and fired) and remaining<0:
		remaining = maxf(delay,0)
		if remaining==0: _launch()

func _launch():
	remaining = -1
	var options = {"once":once,"interruptible":interruptible}
	if reply: options.reply = true
	if priority>=0: options.priority = priority
	if mode!="inherit": options.mode = mode
	fired = manager.request(dialogue_id,options)

func _process(delta):
	if not is_instance_valid(manager):
		manager=null
		_bind_manager()
	if not manager or not manager.available: return
	if remaining>=0:
		remaining -= delta
		if remaining<=0: _launch()
	if activation not in ["enter","use"]: return
	var near = global_position.distance_to(manager.player.global_position)<=distance
	if activation=="enter" and near and not inside: trigger()
	if activation=="use":
		if near and not (once and manager.finished.has(dialogue_id)):
			if manager.current.get("id")!=dialogue_id: fired=false
			manager.prompt = self
		elif manager.prompt==self:
			manager.prompt = null
	inside = near
