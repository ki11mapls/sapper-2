extends RefCounted

# North is -Z. Points are traced in metres from the plan, with the station
# compound squared up and the southern gate aligned with the approach.
const SIZE := Vector2(180, 160)
const DATUM := 0.6
const WATER := -0.55
const WEST := [Vector2(-65, 81), Vector2(-64, 69), Vector2(-58, 54),
	Vector2(-53, 39), Vector2(-56, 29), Vector2(-67, 17), Vector2(-77, 5),
	Vector2(-83, -10), Vector2(-84, -23), Vector2(-78, -36), Vector2(-67, -47),
	Vector2(-52, -53), Vector2(-33, -54), Vector2(-20, -58), Vector2(-14, -67), Vector2(-13, -81)]
const NORTH := [Vector2(-66, -47), Vector2(-72, -58), Vector2(-75, -69), Vector2(-74, -81)]
const ACCESS := [Vector2(-58, 54), Vector2(-47, 48), Vector2(-32, 46), Vector2(-19, 38),
	Vector2(-9, 34), Vector2(6, 31), Vector2(14, 27), Vector2(17, 20), Vector2(17, 14)]
const TRACK := [Vector2(-12, 35), Vector2(-16, 23), Vector2(-18, 12), Vector2(-16, 0), Vector2(-20, -15)]
const SHORE := [Vector2(62,-81), Vector2(60,-72), Vector2(71,-65), Vector2(72,-56),
	Vector2(82,-47), Vector2(81,-37), Vector2(87,-30), Vector2(84,-19), Vector2(78,-12),
	Vector2(79,-2), Vector2(69,8), Vector2(72,20), Vector2(66,31), Vector2(54,36),
	Vector2(47,44), Vector2(36,43), Vector2(29,50), Vector2(18,51), Vector2(10,58),
	Vector2(-2,56), Vector2(-10,64), Vector2(-19,67), Vector2(-23,75), Vector2(-18,81)]
const YARD := Rect2(-4, -46, 68, 65)
const FIELD_N := [Vector2(-70,-80), Vector2(-16,-80), Vector2(-19,-66), Vector2(-26,-61),
	Vector2(-42,-59), Vector2(-57,-62), Vector2(-68,-69)]
const FIELD_C := [Vector2(-33,46), Vector2(-28,16), Vector2(-24,-8), Vector2(-18,-31),
	Vector2(-10,-50), Vector2(4,-63), Vector2(32,-71), Vector2(55,-74), Vector2(78,-59),
	Vector2(89,-20), Vector2(78,42), Vector2(23,60), Vector2(-14,63)]
const ISLANDS := [Vector3(-10,74,4), Vector3(6,66,4), Vector3(34,62,7), Vector3(47,55,3),
	Vector3(68,64,5), Vector3(79,35,3.8), Vector3(84,13,3.5), Vector3(78,-65,4.0)]
const POOLS := [Vector3(26,53,4.2), Vector3(55,43,5.1), Vector3(61,30,2.7),
	Vector3(73,-53,3.5), Vector3(20,46,3.2)]
const SECTORS := [
	{"id":"01","title":"Южный вход","center":Vector2(-65,69),"rect":Rect2(-90,57,73,25)},
	{"id":"02","title":"Западные руины","center":Vector2(-60,1),"rect":Rect2(-90,-50,60,107)},
	{"id":"03","title":"Северное поле","center":Vector2(-47,-70),"rect":Rect2(-90,-80,80,30)},
	{"id":"04","title":"Поля и подъезд","center":Vector2(-7,32),"rect":Rect2(-30,19,80,38)},
	{"id":"05","title":"Насосная","center":Vector2(30,-29),"rect":YARD},
	{"id":"06","title":"Низина","center":Vector2(62,60),"rect":Rect2(34,43,56,39)}]

var roads: Array[PackedVector2Array] = []
var shore := smooth(SHORE, 4)
var north_field := PackedVector2Array(FIELD_N)
var central_field := PackedVector2Array(FIELD_C)

func _init() -> void:
	for route in [WEST, NORTH, ACCESS, TRACK]:
		roads.append(smooth(route, 5))

func smooth(points: Array, steps: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in points.size() - 1:
		for j in steps:
			result.append(points[i].cubic_interpolate(points[i+1], points[maxi(i-1,0)],
				points[mini(i+2,points.size()-1)], float(j)/steps))
	result.append(points.back())
	return result

func road_data(p: Vector2) -> Vector2:
	var best := Vector2(20, 20)
	for i in roads.size():
		var line := roads[i]
		for j in line.size() - 1:
			var a := line[j]
			var b := line[j+1]
			if absf(p.x-a.x)>23 or absf(p.y-a.y)>23: continue
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
			var width := [2.4, 2.0, 2.15, 0.85][i] as float
			var edge := d - width
			if edge < best.x: best = Vector2(edge,d/width)
	return best

func banks(p: Vector2) -> float:
	var line_z := 97.0
	for i in shore.size() - 1:
		# Recover the sign from the local direction of the traced bank.
		var a := shore[i]
		var b := shore[i+1]
		var q := Geometry2D.get_closest_point_to_segment(p, a,b)
		var d := p.distance_to(q)
		if d < absf(line_z):
			line_z = d * (1 if (b-a).cross(p-q) > 0 else -1)
	var bank := line_z + sin(p.x*0.62+p.y*0.31)*0.85 + sin(p.x*0.31-p.y*0.44)*0.6
	for i in ISLANDS.size():
		var item: Vector3 = ISLANDS[i]
		var delta := (p-Vector2(item.x,item.y)).rotated(i*0.81-0.55)/Vector2(1.33,0.73)
		var outline := item.z - delta.length()
		if absf(outline)<5:
			outline += 0.72*sin(delta.x*1.1+delta.y*0.70)+0.43*cos(delta.y*1.44-delta.x*0.53)
		bank = maxf(bank,outline)
	for item in POOLS:
		bank = minf(bank, p.distance_to(Vector2(item.x,item.y)) - item.z)
	return bank

func height(p: Vector2, edge: float, bank: float) -> float:
	var hill := 0.86 + sin(p.x*0.058+p.y*0.019)*0.39 + cos(p.y*0.095-p.x*0.023)*0.34
	hill += 0.23*sin(p.x*0.19)*cos(p.y*0.17) + 0.82*exp(-p.distance_squared_to(Vector2(-44,-54))/780.0)
	hill = lerpf(hill, 0.69 + sin(p.y*0.09)*0.24, (1.0-smoothstep(-1.0,2.4,edge))*0.85)
	if edge > 1.0 and bank > 1.0 and (Geometry2D.is_point_in_polygon(p,north_field)
		or Geometry2D.is_point_in_polygon(p,central_field)):
		hill += 0.035*cos(p.dot(Vector2(0.84,-0.61))*TAU/1.53 + sin(p.y*0.07)*0.46)
	hill = lerpf(maxf(-1.55, WATER + bank*0.24),hill,smoothstep(1.0,10.0,bank))
	var outside := p.distance_to(p.clamp(YARD.position,YARD.end))
	return lerpf(DATUM, hill, smoothstep(0.0,5.0,outside))

func at(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x,height(p,road_data(p).x,banks(p))+lift,p.y)
