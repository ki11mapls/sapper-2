class_name HazardGeneration
extends RefCounted

static func region(p: Vector2) -> String:
	return "%d:%d" % [floori(p.x/128),floori(p.y/128)]

static func encode(objects: Array[Dictionary]) -> Array:
	var result=[]
	for object in objects:
		var value=object.duplicate(true)
		value.position=WorldState.pack(object.position)
		result.append(value)
	return result

static func decode(values: Array) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for value in values:
		var object=value.duplicate(true)
		object.position=WorldState.point(value.position)
		result.append(object)
	return result

static func generate(state: WorldState, geometry: Node, regenerate: bool = false) -> Array[Dictionary]:
	if not regenerate and not state.data.hazards.is_empty(): return decode(state.data.hazards)
	var objects: Array[Dictionary]=[]
	if regenerate:
		for old in decode(state.data.hazards):
			if region(old.position) in state.data.locked: objects.append(old)
	var rng=RandomNumberGenerator.new()
	rng.seed=int(state.data.hazard_seed)
	var profiles=["steady","broken","unstable","mixed"]
	var spacing=int(state.config.generation.spacing)
	var jitter=float(state.config.generation.jitter)
	for y in range(90,1270,spacing):
		for x in range(90,1270,spacing):
			var p=Vector2(x+rng.randf_range(-jitter,jitter),y+rng.randf_range(-jitter,jitter))
			if regenerate and region(p) in state.data.locked: continue
			if not geometry.traversable(p) or p.distance_to(MissionManager.START)<115 or p.distance_to(MissionManager.STATION)<90: continue
			# An authored walkable bypass keeps mandatory objectives reachable in every seed.
			if absf(p.x-420)<48 or absf(p.y-270)<48 or (p.y>1140 and p.x<450): continue
			objects.append({"position":p,"SignalProfile":profiles[rng.randi_range(0,3)],"AnomalyCategory":"danger" if rng.randf()<float(state.config.generation.danger_fraction) else "scrap","SignalStrength":1.0,"SignalStability":0.8})
	state.data.hazards=encode(objects)
	return objects
