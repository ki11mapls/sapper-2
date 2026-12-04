class_name RouteMarkerSystem
extends Node2D

var state: WorldState
var geometry: Node
var edges: Array=[]
var laying=false # retained for old scene consumers; no manual spool interaction

func _ready() -> void:
	restore()

func restore() -> void:
	edges=build_edges(state.data.flags,geometry,float(state.config.marking.max_distance))
	state.data.connections=edges.duplicate(true)
	queue_redraw()

static func build_edges(flags: Array, world: Node, maximum: float) -> Array:
	var candidates=[]
	for i in range(flags.size()):
		if flags[i].type!="white": continue
		for j in range(i+1,flags.size()):
			if flags[j].type!="white": continue
			var a=WorldState.point(flags[i].position)
			var b=WorldState.point(flags[j].position)
			if a.distance_to(b)<=maximum and world.segment_clear(a,b): candidates.append([a.distance_squared_to(b),i,j])
	candidates.sort_custom(func(a,b): return a[0]<b[0])
	var edges=[]
	var parent=[]
	var degree=[]
	for i in range(flags.size()): parent.append(i); degree.append(0)
	for candidate in candidates:
		var i=int(candidate[1])
		var j=int(candidate[2])
		var root_i=i
		var root_j=j
		while parent[root_i]!=root_i: root_i=parent[root_i]
		while parent[root_j]!=root_j: root_j=parent[root_j]
		if root_i==root_j or degree[i]>=3 or degree[j]>=3: continue
		var a=WorldState.point(flags[i].position)
		var b=WorldState.point(flags[j].position)
		var crossing=false
		for edge in edges:
			if i in edge or j in edge: continue
			if Geometry2D.segment_intersects_segment(a,b,WorldState.point(flags[edge[0]].position),WorldState.point(flags[edge[1]].position))!=null: crossing=true
		if crossing: continue
		parent[root_i]=root_j
		degree[i]+=1
		degree[j]+=1
		edges.append([i,j])
	return edges

func _draw() -> void:
	for edge in edges:
		if edge[0]>=state.data.flags.size() or edge[1]>=state.data.flags.size(): continue
		draw_line(WorldState.point(state.data.flags[edge[0]].position),WorldState.point(state.data.flags[edge[1]].position),Color("a34b42"),1)
