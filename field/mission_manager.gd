class_name MissionManager
extends RefCounted
const START=Vector2(288,1190)
const STATION=Vector2(1140,240)

static func validate(state: WorldState, geometry: Node, objects: Array[Dictionary]) -> Dictionary:
	var flags=state.data.flags
	var edges=RouteMarkerSystem.build_edges(flags,geometry,float(state.config.marking.max_distance))
	var queue=[]
	var seen={}
	for i in range(flags.size()):
		if flags[i].type=="white" and WorldState.point(flags[i].position).distance_to(START)<48:
			queue.append(i)
			seen[i]=true
	var cursor=0
	var reached=false
	while cursor<queue.size():
		var i=int(queue[cursor])
		cursor+=1
		if WorldState.point(flags[i].position).distance_to(STATION)<48: reached=true
		for edge in edges:
			if not i in edge: continue
			var j=int(edge[1] if edge[0]==i else edge[0])
			var a=WorldState.point(flags[i].position)
			var b=WorldState.point(flags[j].position)
			var safe=true
			for step in range(int(a.distance_to(b)/4)+2):
				if FieldAnomalies.hazard_at(objects,a.lerp(b,clampf(step*4.0/maxf(1,a.distance_to(b)),0,1)),24): safe=false
			if safe and not seen.has(j):
				seen[j]=true
				queue.append(j)
	if not reached: return {"ok":false,"text":"Нет пригодного соединения между лесной кромкой и насосной."}
	if not state.data.document: return {"ok":false,"text":"Нужен журнал у насосной."}
	return {"ok":true,"text":"Север принял проход. Вернитесь и закрепите прогресс сном.","flags":flags.size(),"mistakes":0,"cord_used":0,"battery_used":1-state.data.battery}
