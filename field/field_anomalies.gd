class_name FieldAnomalies
extends RefCounted

# Authored fictional game signals; profiles deliberately cross category boundaries.
static func authored() -> Array[Dictionary]:
	var rows=[
		[530,1050,"steady","scrap",0.8,0.9],[710,1010,"broken","danger",1.0,0.8],
		[880,870,"unstable","unknown",0.9,0.5],[800,725,"mixed","danger",1.0,0.7],
		[470,700,"broken","scrap",0.8,0.8],[490,510,"steady","danger",1.0,0.9],
		[835,490,"mixed","scrap",0.9,0.7],[1050,390,"unstable","danger",1.0,0.6],
		[1140,240,"steady","story",0.6,0.85],[330,950,"unstable","scrap",0.7,0.5],
		[1000,620,"broken","unknown",0.85,0.8],[620,330,"mixed","danger",0.9,0.7]]
	var result: Array[Dictionary]=[]
	for row in rows:
		result.append({"position":Vector2(row[0],row[1]),"SignalProfile":row[2],"AnomalyCategory":row[3],"SignalStrength":row[4],"SignalStability":row[5]})
	return result

static func signal_at(objects: Array[Dictionary], coil: Vector2, clock: float, reach: float) -> Dictionary:
	var strength=0.0
	var dominant="steady"
	var stability=1.0
	var weights={"steady":0.0,"broken":0.0,"unstable":0.0,"mixed":0.0}
	for object in objects:
		var distance=coil.distance_to(object.position)
		var response=pow(maxf(0,1.0-distance/reach),1.5)*float(object.SignalStrength)
		weights[object.SignalProfile]+=response
		if response>strength:
			strength=response
			dominant=object.SignalProfile
			stability=float(object.SignalStability)
	var envelope=1.0
	if dominant=="broken": envelope=0.25+0.75*smoothstep(-0.2,0.35,sin(clock*7.0))
	if dominant=="unstable": envelope=0.5+0.3*sin(clock*13)+0.2*sin(clock*5.7)
	if dominant=="mixed": envelope=0.65+0.35*sin(clock*9)*sin(clock*3)
	return {"strength":clampf(strength,0,1),"profile":dominant,"stability":stability,"envelope":envelope}

static func hazard_at(objects: Array[Dictionary], position: Vector2, clearance: float = 19) -> bool:
	for object in objects:
		if object.AnomalyCategory=="danger" and position.distance_to(object.position)<clearance: return true
	return false
