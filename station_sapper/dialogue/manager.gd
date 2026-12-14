extends CanvasLayer

signal story(id: String)
signal line_started(who: String, animation: String)
const MODES = ["bark","talk","hud","radio"]
const Puzzle = preload("signal_puzzle.gd")
var puzzle = Puzzle.new()
var view
var player
var camera
var actors := {}
var names := {}
var library := {}
var queue := []
var current := {}
var started := {}
var finished := {}
var events := {}
var journal := []
var available := true
var can_open := true
var prompt
var opened := false
var interference := false
var page := 0
var scroll := 0
var voice
var voice_db := 0.0
var radio_bus := "Master"
var max_distance := 12.0
var debug_info := false

func _ready():
	layer = 12
	add_to_group("dialogue_manager")
	view = preload("presenter.gd").new()
	view.m = self
	add_child(view)
	puzzle.reset()

func read_data(path: String):
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("characters") is Dictionary or not data.get("dialogues") is Dictionary:
		push_warning("Invalid dialogue file: "+path)
		return
	for id in data.characters:
		if id.is_valid_identifier() and data.characters[id] is String: names[id]=data.characters[id]
	for id in data.dialogues:
		var d = data.dialogues[id]
		if id.is_valid_identifier() and not library.has(id) and valid(d):
			library[id]=d
		else: push_warning("Invalid or duplicate dialogue: "+id)

func link_ok(n,count):
	return (n is float or n is int) and n==int(n) and n>=-1 and n<count

func valid(d):
	if not d is Dictionary or d.get("mode") not in MODES or not d.get("lines") is Array or d.lines.is_empty(): return false
	var priority=d.get("priority",1)
	if not link_ok(priority,3) or priority<0 or not d.get("event","") is String: return false
	var mode = d.mode
	for l in d.lines:
		if not l is Dictionary or not names.has(l.get("who")) or not l.get("text") is String: return false
		if typeof(l.get("delay",0)) not in [TYPE_INT,TYPE_FLOAT] or l.get("delay",0)<0: return false
		for field in ["voice","animation","event"]:
			if not l.get(field,"") is String:return false
		if l.has("solution"):
			if not l.solution is Array or l.solution.size() not in [2,3]:return false
			for wave in l.solution:
				if not wave is Array or wave.size()!=3:return false
				for value in wave:
					if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return false
		mode = l.get("mode",mode)
		if mode not in MODES or not link_ok(l.get("next",-1),d.lines.size()): return false
		var choices = l.get("choices",[])
		if not choices is Array or choices.size()>4: return false
		if choices and mode not in ["talk","radio","hud"]: return false
		for c in choices:
			if not c is Dictionary or not c.get("text") is String or not link_ok(c.get("next"),d.lines.size()): return false
			if not c.get("requires","") is String or not c.get("event","") is String:return false
	return true

func emit_once(id):
	if id and not events.has(id):
		events[id]=true
		story.emit(id)

func request(id: String, options := {}) -> bool:
	if not library.has(id): return false
	var d = library[id].duplicate(true)
	d.merge(options,true)
	if not valid(d):return false
	if finished.has(id) and d.get("once",true): return false
	if current.get("id")==id or queue.any(func(s):return s.id==id): return false
	var session = {"id":id,"data":d,"priority":d.get("priority",1),"index":-1,"mode":d.mode,"steps":0}
	if current and not locked() and (d.mode=="talk" or session.priority>current.priority or (d.mode=="bark" and current.mode=="radio")) and (current.data.get("interruptible",true) or current.mode=="radio"):
		if current.mode=="radio" or current.data.get("reply",false) or (current.priority==2 and current.mode!="bark"):
			queue.append(current)
		stop_voice()
		current = {}
	queue.append(session)
	queue.sort_custom(func(a,b):
		if (a.mode=="talk")!=(b.mode=="talk"): return a.mode=="talk"
		if a.priority==b.priority and (a.mode=="bark")!=(b.mode=="bark"):return a.mode=="bark"
		return a.priority>b.priority)
	pump()
	return true

func pump():
	if current or not queue or opened or not available: return
	if queue.front().mode=="talk" and not can_open: return
	current = queue.pop_front()
	if current.index==-1:
		started[current.id]=true
		enter(0)
	else: play_voice()

func locked():
	return opened or current.get("mode")=="talk"

func record(who,body):
	journal.append({"who":who,"text":body,"id":current.id,"order":journal.size()+1,"important":current.priority==2 or current.line.get("important",false)})
	scroll=0

func enter(index):
	stop_voice()
	var s = current
	s.steps+=1
	if index<0 or index>=s.data.lines.size() or s.steps>512:
		finish(index<0 or index==s.data.lines.size())
		return
	s.index=int(index)
	s.line=s.data.lines[s.index]
	s.mode=s.line.get("mode",s.mode)
	s.time=0.0
	s.delay=0.0
	s.pause_after=s.line.get("delay",0.0)
	s.duration=maxf(2.35,.55+s.line.text.length()/14.0)
	s.options=s.line.get("choices",[]).filter(func(c):return not c.has("requires") or events.has(c.requires))
	if s.mode in ["radio","hud"]: record(s.line.who,s.line.text)
	if s.mode!="radio" and opened: opened=false
	if s.mode=="radio" and s.line.get("puzzle",false):
		interference=true
		puzzle.reset(s.line.get("solution",[[3,2,1],[2,3,-1]]))
		page=1
	emit_once(s.line.get("event",""))
	line_started.emit(s.line.who,s.line.get("animation",""))
	play_voice()

func play_voice():
	if current.mode=="radio" and not opened: return
	var path = current.line.get("voice","")
	if not path or not ResourceLoader.exists(path): return
	var clip = load(path)
	if not clip is AudioStream: return
	var actor = actors.get(current.line.who)
	if current.mode in ["bark","talk"] and is_instance_valid(actor):
		voice=AudioStreamPlayer3D.new()
		actor.add_child(voice)
	else:
		voice=AudioStreamPlayer.new()
		voice.bus=radio_bus
		add_child(voice)
	voice.stream=clip
	voice.volume_db=voice_db
	voice.play()
	if clip.get_length()>0: current.duration=clip.get_length()

func stop_voice():
	if is_instance_valid(voice):
		voice.stop()
		voice.queue_free()
	voice=null

func finish(success):
	stop_voice()
	var old=current
	current={}
	if old.get("mode")=="radio": interference=false
	if success:
		finished[old.id]=true
		emit_once(old.data.get("event",""))

func advance(choice := -1):
	if not current or current.time<current.delay or (interference and current.get("mode")=="radio"): return
	var s=current
	if s.pause_after>0 and s.mode in ["talk","radio"] and not s.options:
		s.delay=s.time+s.pause_after
		s.pause_after=0
		s.auto=true
		return
	var next=s.line.get("next",s.index+1)
	if s.options:
		if choice<0 or choice>=s.options.size(): return
		var c=s.options[choice]
		if s.mode in ["radio","hud"]: record("hero",c.text)
		emit_once(c.get("event",""))
		next=c.next
	elif choice>=0: return
	enter(next)

func toggle():
	view.drag=-1
	opened=not opened
	if not opened:
		if current.get("mode")=="radio": stop_voice()
		return
	page=1 if interference else 0
	if current and (current.get("waiting",false) or (current.mode=="hud" and current.data.get("reply",false))):
		current.waiting=false
		current.mode="radio"
		if current.index+1<current.data.lines.size() or current.line.has("next"): advance()
	elif current.get("mode")=="radio": play_voice()

func confirm():
	if interference and puzzle.matched():
		interference=false
		page=0
		if current and current.line.get("puzzle",false): advance()
		emit_once("signal_restored")

func _process(delta):
	visible=available
	if is_instance_valid(voice): voice.stream_paused=not available or (opened and current.mode!="radio")
	if not available: return
	pump()
	if not current or (opened and current.mode!="radio"): return
	current.time+=delta
	if current.get("auto",false) and current.time>=current.delay:
		current.erase("auto")
		advance()
	elif current.mode in ["bark","hud"] and current.time>=current.duration+current.pause_after:
		if current.options: return
		if current.data.get("reply",false):
			current.mode="radio"
			current.waiting=true
		else: advance()

func _input(e):
	if not available: return
	if opened and view.slider_input(e):
		get_viewport().set_input_as_handled()
		return
	var key = e.physical_keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if OS.is_debug_build() and key and e.alt_pressed and debug_key(key):
		get_viewport().set_input_as_handled()
		return
	if locked():
		get_viewport().set_input_as_handled()
		if opened and key in [KEY_ESCAPE,KEY_R]: toggle()
		elif not opened and key==KEY_ESCAPE and current.data.get("interruptible",true): finish(false)
		elif e is InputEventMouseButton and e.pressed: view.click(e)
		elif not opened or (page==0 and not interference and current.get("mode")=="radio"):
			if key==KEY_SPACE: advance()
			if key>=KEY_1 and key<=KEY_4: advance(key-KEY_1)
	elif can_open:
		if current.get("mode")=="hud" and current.options and not opened:
			var option = [KEY_U,KEY_I,KEY_O].find(key)
			if option >= 0:
				get_viewport().set_input_as_handled()
				advance(option)
				return
			if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and view.on_button(e.position):
				get_viewport().set_input_as_handled()
				view.click(e)
				return
		if key==KEY_R:
			toggle()
			get_viewport().set_input_as_handled()
		elif key==KEY_E and is_instance_valid(prompt):
			prompt.trigger()
			get_viewport().set_input_as_handled()

func debug_key(key):
	if key>=KEY_1 and key<=KEY_9 and key-KEY_1<library.size():
		queue.clear()
		if current: finish(false)
		opened=false
		interference=false
		request(library.keys()[key-KEY_1],{"once":false})
	elif key==KEY_I:
		puzzle.reset()
		opened=true
		interference=true
		page=1
	elif key==KEY_D: debug_info=not debug_info
	elif key==KEY_C:
		queue.clear()
		if current: finish(false)
		opened=false
		interference=false
	elif key==KEY_B:
		finished.clear()
		events.clear()
		for t in get_tree().get_nodes_in_group("dialogue_triggers"): t.fired=false
	else: return false
	return true
